import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_city_frontend/ui3d/hud/faction_view.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart' show OwnerColors;
import 'package:flutter_city_frontend/ui3d/render/territory_view.dart';
import 'package:flutter_city_frontend/ui3d/render/world_picture.dart';
import 'package:flutter_city_frontend/widgets/explored_area.dart' show ExploredArea;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

import '../auto_harvest/test_world.dart';

/// The picture of the shown world that the overview (and the far view of the map) draw.
void main() {
  final map = testMap(size: 60);

  /// A started Europe 2020 (the human plays [nation]) and the land of its countries as the map shows it (the live territory, in the
  /// colours of the factions).
  (GameState, WorldLand) europe(WidgetTester tester, {String nation = 'DEU'}) {
    GameRng.seed(5);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStarterProvider).startNow(europe2020, const GameSetup(levels: ['easy']), faction: nation);
    final s = c.read(gameStateProvider);
    final factions = FactionView.of(s, FactionTables.of(europe2020, s.regionLayer!))!;
    final view = TerritoryView.of(s, s.currentPlayerId)!;
    return (s, WorldLand.of(view, factions: factions, colors: OwnerColors.of(const [])));
  }

  /// The colour (ARGB) of the pixel for tile ([x], [y]) in [w].
  Future<int> pixel(WidgetTester tester, WorldPicture w, int x, int y) async {
    final bytes = await tester.runAsync(() => w.image!.toByteData(format: ui.ImageByteFormat.rawRgba));
    final i = ((y - w.originY) * w.image!.width + (x - w.originX)) * 4;
    final b = bytes!.buffer.asUint8List();
    return (b[i + 3] << 24) | (b[i] << 16) | (b[i + 1] << 8) | b[i + 2];
  }

  ExploredArea whole(GameState s) => ExploredArea()..showWorld(s);

  testWidgets('has a pixel for each tile of the shown world, in the colour of its terrain', (tester) async {
    final s = world(map, const [], buildings: [Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: 'player')]);
    final e = whole(s);
    final w = WorldPicture();
    addTearDown(w.dispose);
    expect(w.image, isNull);
    expect(w.ensure(s.map, e), isTrue);
    expect(w.image!.width, e.frameMaxX - e.frameMinX + 1);
    expect(w.image!.height, e.frameMaxY - e.frameMinY + 1);
    expect(w.tiles.left, e.frameMinX);
    expect(w.tiles.top, e.frameMinY);
    var checked = 0;
    for (var y = e.frameMinY; y <= e.frameMaxY && checked < 40; y += 3) {
      for (var x = e.frameMinX; x <= e.frameMaxX && checked < 40; x += 3) {
        final type = s.map.getTile(Position(x: x, y: y)).type;
        expect(await pixel(tester, w, x, y), WorldPicture.colors[type]!.toARGB32(), reason: '($x, $y) $type');
        checked++;
      }
    }
  });

  testWidgets('is made once and again only when the shown world changes', (tester) async {
    final s = world(map, const [], buildings: [Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: 'player')]);
    final w = WorldPicture();
    addTearDown(w.dispose);
    final e = whole(s);
    w.ensure(s.map, e);
    final first = w.image;
    w.ensure(s.map, e);
    expect(w.image, same(first), reason: 'the same world, the same picture');
    // A building far away makes the box (and so the world) larger.
    final more = s.copyWith(buildings: [...s.buildings, Building.create(BuildingType.cityCenter, const Position(x: 40, y: 40), ownerID: 'player')]);
    w.ensure(more.map, whole(more));
    expect(w.image, isNot(same(first)));
    expect(w.image!.width, greaterThan(first!.width));
  });

  testWidgets('has nothing for a world that is not known yet, and samples a generated one that is very wide', (tester) async {
    final s = world(map, const [], buildings: const []);
    final w = WorldPicture();
    addTearDown(w.dispose);
    expect(w.ensure(s.map, ExploredArea()), isFalse, reason: 'nothing explored');
    expect(w.image, isNull);
    final wide = ExploredArea()
      ..showAll = true
      ..box = (minX: 0, minY: 0, maxX: WorldPicture.maxSide + 10, maxY: 10);
    expect(w.ensure(s.map, wide), isTrue);
    expect(w.image!.width, lessThanOrEqualTo(WorldPicture.sampledSide));
    expect(w.tilesPerPixel, greaterThan(1));
  });

  testWidgets('makes the picture of a world wider than the picture from its map alone, several tiles to a pixel, asking no tile (stage 6)',
      (tester) async {
    // 4,100 tiles across: two tiles to a pixel. Bands of sea and land, and a block of mountains.
    const frame = WorldFrame(originX: -2050, originY: -2050, width: 4100, height: 4100);
    final kinds = Uint8List(frame.width * frame.height), mountains = Uint8List(frame.width * frame.height);
    for (var y = 0; y < frame.height; y++) {
      for (var x = 0; x < frame.width; x++) {
        kinds[y * frame.width + x] = ((x ~/ 500) % 2 == 0) ? WorldKind.sea : WorldKind.land;
        if (x >= 1500 && x < 1700 && y >= 1000 && y < 1200) mountains[y * frame.width + x] = 1;
      }
    }
    final bytes = MapCodec.encodeTerrain(id: 'bigtest', frame: frame, kinds: kinds, mountains: mountains);
    await tester.runAsync(() => WorldCatalog.ensureLoaded('bigtest', loader: (_) async => bytes));
    addTearDown(WorldCatalog.reset);
    final map = TileMap.fixed('bigtest', seed: 1);
    final explored = ExploredArea()
      ..showAll = true
      ..box = (minX: frame.minX, minY: frame.minY, maxX: frame.maxX, maxY: frame.maxY);
    final w = WorldPicture();
    addTearDown(w.dispose);
    expect(w.ensure(map, explored), isTrue, reason: 'a world wider than the picture is made too (the 4,096 cap is gone)');
    expect(w.tilesPerPixel, 2);
    expect(w.image!.width, 2050);
    expect(w.image!.height, 2050);
    expect(w.tiles, const ui.Rect.fromLTWH(-2050, -2050, 4100, 4100), reason: 'the picture still covers the whole world');
    expect(map.madeTileCount, 0, reason: 'no tile of the map was made: the picture is read from the map of the world');

    Future<int> at(int x, int y) async {
      final bytes = await tester.runAsync(() => w.image!.toByteData(format: ui.ImageByteFormat.rawRgba));
      final i = (((y - w.originY) ~/ 2) * w.image!.width + ((x - w.originX) ~/ 2)) * 4;
      final b = bytes!.buffer.asUint8List();
      return (b[i + 3] << 24) | (b[i] << 16) | (b[i + 1] << 8) | b[i + 2];
    }

    // x0 = -2050: tiles -2050..-1551 are the sea (band 0), -1550..-1051 land (band 1), and so on.
    expect(await at(-1800, 0), WorldPicture.colors[TileType.water]!.toARGB32());
    expect(await at(-1300, 0), WorldPicture.colors[TileType.grass]!.toARGB32());
    // The mountain block: tiles 1500..1699 of the frame (x from -550), 1000..1199 (y from -1050).
    expect(await at(-450, -950), WorldPicture.colors[TileType.mountain]!.toARGB32());
    // Asking again for the same picture makes nothing new.
    final first = w.image;
    expect(w.ensure(map, explored), isTrue);
    expect(w.image, same(first));
    expect(map.madeTileCount, 0);
  });

  testWidgets('shows the land of an owner in its colour, the own land in gold, and a darker pixel on a border between two owners', (tester) async {
    final (s, land) = europe(tester);
    final frame = s.map.frame!;
    final view = land.view;
    final w = WorldPicture();
    addTearDown(w.dispose);
    expect(w.ensure(s.map, whole(s), land: land), isTrue);
    expect(w.image!.width, frame.width);

    // Walk the frame: a tile of the own land and of another owner's whose four neighbours are of the same owner (no border near), and a
    // tile on a border between two owners.
    final me = view.me;
    Position? own, other, edge;
    String? otherOwner;
    for (var y = frame.minY + 1; y < frame.maxY && (own == null || other == null || edge == null); y++) {
      for (var x = frame.minX + 1; x < frame.maxX; x++) {
        final o = view.ownerAt(x, y);
        if (o == null) continue;
        final near = [view.ownerAt(x + 1, y), view.ownerAt(x - 1, y), view.ownerAt(x, y + 1), view.ownerAt(x, y - 1)];
        if (near.every((n) => n == o)) {
          if (o == me) {
            own ??= Position(x: x, y: y);
          } else if (other == null) {
            other = Position(x: x, y: y);
            otherOwner = o;
          }
        } else if (edge == null && near.any((n) => n != null && n != o) && o == me) {
          edge = Position(x: x, y: y);
        }
      }
    }
    expect(own, isNotNull);
    expect(other, isNotNull);
    expect(edge, isNotNull, reason: 'Germany has a border with another country');

    ui.Color terrain(Position p) => WorldPicture.colors[s.map.getTile(p).type]!;
    expect(await pixel(tester, w, other!.x, other.y), FactionView.tint(terrain(other), land.colorOf(otherOwner!)).toARGB32(), reason: 'the colour of the owner');
    expect(await pixel(tester, w, own!.x, own.y), FactionView.tint(terrain(own), land.colorOf(me), own: true).toARGB32(), reason: 'the own land is gold');
    expect(await pixel(tester, w, edge!.x, edge.y), FactionView.border(FactionView.tint(terrain(edge), land.colorOf(me), own: true), own: true).toARGB32(),
        reason: 'the border between two owners');
    // The sea has the colour of the water.
    final sea = await pixel(tester, w, frame.minX + 2, frame.minY + 2);
    expect(sea, WorldPicture.sea.toARGB32());
  });

  testWidgets('shows what the buildings claim now: the picture is made again when the land changes, and not for the same land', (tester) async {
    final (s, land) = europe(tester);
    final w = WorldPicture();
    addTearDown(w.dispose);
    expect(w.ensure(s.map, whole(s), land: land), isTrue);
    final first = w.image;
    // The same land again (a new object of the same view and colours): the same picture.
    expect(w.ensure(s.map, whole(s), land: WorldLand(land.view, land.colorOf, land.colorsKey)), isTrue);
    expect(w.image, same(first));
    // Another land (a building more, so another view of the territory): another picture.
    final more = s.copyWith(buildings: [
      ...s.buildings,
      Building.create(BuildingType.cityCenter, Position(x: s.map.frame!.minX + 3, y: s.map.frame!.minY + 3), ownerID: s.currentPlayerId),
    ]);
    final view = TerritoryView.of(more, s.currentPlayerId)!;
    expect(identical(view, land.view), isFalse);
    expect(w.ensure(s.map, whole(s), land: WorldLand(view, land.colorOf, land.colorsKey)), isTrue);
    expect(w.image, isNot(same(first)));
    // No land at all is the terrain alone, another picture again.
    expect(w.ensure(s.map, whole(s)), isTrue);
    expect(await pixel(tester, w, s.map.frame!.minX + 40, s.map.frame!.minY + 40), isIn([for (final c in WorldPicture.colors.values) c.toARGB32()]));
  });

  testWidgets('can leave out the borders and the gold of the own land (the mini map)', (tester) async {
    final (s, land) = europe(tester);
    final view = land.view;
    final frame = s.map.frame!;
    Position? p;
    for (var y = frame.minY + 1; y < frame.maxY && p == null; y++) {
      for (var x = frame.minX + 1; x < frame.maxX; x++) {
        if (view.ownerAt(x, y) == view.me && view.ownerAt(x + 1, y) == view.me && view.ownerAt(x - 1, y) == view.me && view.ownerAt(x, y + 1) == view.me && view.ownerAt(x, y - 1) == view.me) {
          p = Position(x: x, y: y);
          break;
        }
      }
    }
    final t = s.map.getTile(p!).type;
    final w = WorldPicture();
    addTearDown(w.dispose);
    expect(w.ensure(s.map, whole(s), land: land, borders: false, markOwn: false), isTrue);
    expect(await pixel(tester, w, p.x, p.y), FactionView.tint(WorldPicture.colors[t]!, land.colorOf(view.me)).toARGB32(),
        reason: 'the colour of the owner, not gold');
    // The other options are another picture (the key tells them apart).
    final plain = w.image;
    w.ensure(s.map, whole(s), land: land);
    expect(w.image, isNot(same(plain)));
  });

  testWidgets('drops a background job for another picture when the first one is wanted again', (tester) async {
    final (s, nv) = europe(tester);
    final w = WorldPicture();
    addTearDown(w.dispose);
    expect(w.ensure(s.map, whole(s), land: nv), isTrue);
    final first = w.image;
    await tester.runAsync(() async {
      // Another picture is started in the background (no borders) ...
      w.ensure(s.map, whole(s), land: nv, borders: false, background: true);
      expect(w.busy, isTrue);
      // ... and the first one is wanted again: the job is dropped and the picture stays.
      expect(w.ensure(s.map, whole(s), land: nv), isTrue);
      expect(w.busy, isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    expect(w.image, same(first));
  });

  testWidgets('can be made in the background, in slices, and tells its listeners', (tester) async {
    final (s, nv) = europe(tester);
    final w = WorldPicture();
    addTearDown(w.dispose);
    var told = 0;
    w.addListener(() => told++);
    // The timers of the slices are real ones: started in the real zone.
    await tester.runAsync(() async {
      expect(w.ensure(s.map, whole(s), land: nv, background: true), isFalse, reason: 'not there yet');
      expect(w.busy, isTrue);
      expect(w.image, isNull);
      // Asking again for the same does not start anew.
      expect(w.ensure(s.map, whole(s), land: nv, background: true), isFalse);
      for (var i = 0; i < 400 && w.busy; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    });
    expect(w.busy, isFalse);
    expect(told, 1);
    expect(w.image!.width, s.map.frame!.width);

    // The same picture as the one made at once.
    Future<Uint8List> bytesOf(WorldPicture x) async =>
        (await tester.runAsync(() => x.image!.toByteData(format: ui.ImageByteFormat.rawRgba)))!.buffer.asUint8List();
    final now = WorldPicture();
    addTearDown(now.dispose);
    now.ensure(s.map, whole(s), land: nv);
    expect(await bytesOf(w), await bytesOf(now));

    // A job that is not finished is dropped with the object (no timer is left, no one is told).
    await tester.runAsync(() async {
      final dropped = WorldPicture();
      dropped.addListener(() => told++);
      dropped.ensure(s.map, whole(s), land: nv, background: true);
      dropped.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    expect(told, 1);
  });

  testWidgets('is the same picture for the same inputs', (tester) async {
    final (s, nv) = europe(tester, nation: 'FRA');
    Future<Uint8List> bytes() async {
      final w = WorldPicture();
      w.ensure(s.map, whole(s), land: nv);
      final b = await tester.runAsync(() => w.image!.toByteData(format: ui.ImageByteFormat.rawRgba));
      w.dispose();
      return b!.buffer.asUint8List();
    }

    expect(await bytes(), await bytes());
  });
}
