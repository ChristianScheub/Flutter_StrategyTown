import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_city_frontend/ui3d/hud/faction_view.dart';
import 'package:flutter_city_frontend/ui3d/render/world_picture.dart';
import 'package:flutter_city_frontend/widgets/mini_map.dart' show ExploredArea;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

import '../auto_harvest/test_world.dart';

/// The picture of the shown world that the overview (and the far view of the map) draw.
void main() {
  final map = testMap(size: 60);

  /// A started Europe 2020 (the human plays [nation]) and the view of its factions.
  (GameState, FactionView) europe(WidgetTester tester, {String nation = 'DEU'}) {
    GameRng.seed(5);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStarterProvider).startNow(europe2020, GameSetup(scenario: 'europe', nation: nation, levels: const ['easy']));
    final s = c.read(gameStateProvider);
    return (s, FactionView.of(s, FactionTables.of(europe2020, s.regionLayer!))!);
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

  testWidgets('has nothing for a world that is not known yet, and none for one that is too wide', (tester) async {
    final s = world(map, const [], buildings: const []);
    final w = WorldPicture();
    addTearDown(w.dispose);
    expect(w.ensure(s.map, ExploredArea()), isFalse, reason: 'nothing explored');
    expect(w.image, isNull);
    final wide = ExploredArea()
      ..showAll = true
      ..box = (minX: 0, minY: 0, maxX: WorldPicture.maxSide + 10, maxY: 10);
    expect(w.ensure(s.map, wide), isFalse);
    expect(w.image, isNull);
  });

  testWidgets('shows a country in its colour, the own one in gold, and a darker pixel on a border', (tester) async {
    final (s, nv) = europe(tester);
    final frame = s.map.frame!;
    final w = WorldPicture();
    addTearDown(w.dispose);
    expect(w.ensure(s.map, whole(s), factions: nv), isTrue);
    expect(w.image!.width, frame.width);

    // A land tile inside France (no border near) and one inside Germany.
    final tables = nv.tables;
    final fra = tables.indexOf('FRA');
    final deu = tables.indexOf('DEU');
    final pf = tables.centers[fra], pd = tables.centers[deu];
    final tf = s.map.getTile(pf).type, td = s.map.getTile(pd).type;
    expect(await pixel(tester, w, pf.x, pf.y), FactionView.tint(WorldPicture.colors[tf]!, tables.colorOf(fra)).toARGB32());
    expect(await pixel(tester, w, pd.x, pd.y), FactionView.tint(WorldPicture.colors[td]!, tables.colorOf(deu), own: true).toARGB32(),
        reason: 'the own country is gold');

    // On the border of France and Germany some tile is darkened (or gold, for the own country).
    var borders = 0;
    for (var y = frame.minY; y <= frame.maxY; y += 2) {
      final x = pd.x;
      final i = tables.indexAt(x, y);
      final j = tables.indexAt(x + 1, y);
      if (i >= 0 && j >= 0 && i != j) {
        borders++;
        final t = s.map.getTile(Position(x: x, y: y)).type;
        final plain = FactionView.tint(WorldPicture.colors[t]!, tables.colorOf(i), own: i == deu).toARGB32();
        expect(await pixel(tester, w, x, y), isNot(plain), reason: 'the border at ($x, $y)');
      }
    }
    expect(borders, greaterThan(0));
    // The sea has the colour of the water.
    final sea = await pixel(tester, w, frame.minX + 2, frame.minY + 2);
    expect(sea, WorldPicture.sea.toARGB32());
  });

  testWidgets('can leave out the borders and the gold of the own faction (the mini map)', (tester) async {
    final (s, nv) = europe(tester);
    final tables = nv.tables;
    final deu = tables.indexOf('DEU');
    final p = tables.centers[deu];
    final t = s.map.getTile(p).type;
    final w = WorldPicture();
    addTearDown(w.dispose);
    expect(w.ensure(s.map, whole(s), factions: nv, borders: false, markOwn: false), isTrue);
    expect(await pixel(tester, w, p.x, p.y), FactionView.tint(WorldPicture.colors[t]!, tables.colorOf(deu)).toARGB32(),
        reason: 'the colour of the faction, not gold');
    // The other options are another picture (the key tells them apart).
    final plain = w.image;
    w.ensure(s.map, whole(s), factions: nv);
    expect(w.image, isNot(same(plain)));
  });

  testWidgets('drops a background job for another picture when the first one is wanted again', (tester) async {
    final (s, nv) = europe(tester);
    final w = WorldPicture();
    addTearDown(w.dispose);
    expect(w.ensure(s.map, whole(s), factions: nv), isTrue);
    final first = w.image;
    await tester.runAsync(() async {
      // Another picture is started in the background (no borders) ...
      w.ensure(s.map, whole(s), factions: nv, borders: false, background: true);
      expect(w.busy, isTrue);
      // ... and the first one is wanted again: the job is dropped and the picture stays.
      expect(w.ensure(s.map, whole(s), factions: nv), isTrue);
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
      expect(w.ensure(s.map, whole(s), factions: nv, background: true), isFalse, reason: 'not there yet');
      expect(w.busy, isTrue);
      expect(w.image, isNull);
      // Asking again for the same does not start anew.
      expect(w.ensure(s.map, whole(s), factions: nv, background: true), isFalse);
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
    now.ensure(s.map, whole(s), factions: nv);
    expect(await bytesOf(w), await bytesOf(now));

    // A job that is not finished is dropped with the object (no timer is left, no one is told).
    await tester.runAsync(() async {
      final dropped = WorldPicture();
      dropped.addListener(() => told++);
      dropped.ensure(s.map, whole(s), factions: nv, background: true);
      dropped.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    expect(told, 1);
  });

  testWidgets('is the same picture for the same inputs', (tester) async {
    final (s, nv) = europe(tester, nation: 'FRA');
    Future<Uint8List> bytes() async {
      final w = WorldPicture();
      w.ensure(s.map, whole(s), factions: nv);
      final b = await tester.runAsync(() => w.image!.toByteData(format: ui.ImageByteFormat.rawRgba));
      w.dispose();
      return b!.buffer.asUint8List();
    }

    expect(await bytes(), await bytes());
  });
}
