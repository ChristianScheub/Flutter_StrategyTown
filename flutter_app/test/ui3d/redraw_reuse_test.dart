import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/hud/faction_view.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart' show ResourceChipFormat;
import 'package:flutter_city_frontend/ui3d/render/ambient_clock.dart';
import 'package:flutter_city_frontend/ui3d/render/list_match.dart';
import 'package:flutter_city_frontend/ui3d/render/models.dart';
import 'package:flutter_city_frontend/ui3d/render/motion.dart';
import 'package:flutter_city_frontend/ui3d/render/scene.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart' show OwnerColors, SceneOverlay, ScenePainter;
import 'package:flutter_city_frontend/ui3d/render/terrain_field.dart';
import 'package:flutter_city_frontend/ui3d/render/territory_view.dart';
import 'package:flutter_city_frontend/ui3d/render/world_picture.dart';
import 'package:flutter_city_frontend/widgets/explored_area.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

import '../auto_harvest/test_world.dart';

/// What the map keeps from one state to the next so that a round is drawn faster: each must give the same as working it out anew.

Position pos(int x, int y) => Position(x: x, y: y);

/// A world of grass with lakes and random buildings of two players.
GameState randomWorld(int seed) {
  final random = math.Random(seed);
  final lakes = [
    for (var i = 0; i < 120; i++) water(random.nextInt(60), random.nextInt(60)),
  ];
  const types = [BuildingType.cityCenter, BuildingType.defensiveTower, BuildingType.farm, BuildingType.wall, BuildingType.wall];
  return world(testMap(size: 60, tiles: lakes), const [], buildings: [
    for (var i = 0; i < 50; i++)
      Building.create(types[random.nextInt(types.length)], pos(random.nextInt(60), random.nextInt(60)),
          ownerID: random.nextBool() ? 'player' : 'ai_player'),
  ]);
}

GameState europe() {
  GameRng.seed(5);
  final c = ProviderContainer();
  addTearDown(c.dispose);
  c.read(gameStarterProvider).startNow(europe2020, const GameSetup(levels: ['easy']), faction: 'DEU');
  return c.read(gameStateProvider);
}

/// The borders, the tinted tiles and the pieces of land, worked out the plain way with hashed sets (what [TerritoryView] did
/// before it kept the tiles in arrays): the same lines in the same order.
List<String> plainView(GameState state) {
  final land = Territory.of(state);
  final out = <String>[];
  final onBand = <Position>{};
  final band = <String>[];
  final tiles = <(Position, String)>[];
  bool wet(int x, int y) => state.map.getTileAt(x, y).type == TileType.water;
  const around = [(0, -1), (1, 0), (0, 1), (-1, 0)];
  land.forEachClaimed((x, y, owner) {
    tiles.add((pos(x, y), owner));
    for (final (dx, dy) in around) {
      final nx = x + dx, ny = y + dy;
      final next = land.ownerIdAt(nx, ny);
      if (next == owner) continue;
      if (next == null) {
        if (wet(nx, ny) || wet(x, y)) continue;
      } else {
        if (owner.compareTo(next) > 0 || wet(x, y) != wet(nx, ny)) continue;
      }
      out.add('edge $x,$y,$dx,$dy,$owner,$next');
      if (onBand.add(pos(x, y))) band.add('band $x,$y,$owner');
      if (next != null && onBand.add(pos(nx, ny))) band.add('band $nx,$ny,$next');
    }
  });
  out.addAll(band);
  out.addAll([for (final (p, o) in tiles) 'land ${p.x},${p.y},$o']);
  final owners = {for (final (p, o) in tiles) p: o};
  final seen = <Position>{};
  for (final (start, owner) in tiles) {
    if (!seen.add(start)) continue;
    final piece = [start];
    for (var i = 0; i < piece.length; i++) {
      for (final (dx, dy) in around) {
        final next = pos(piece[i].x + dx, piece[i].y + dy);
        if (owners[next] == owner && seen.add(next)) piece.add(next);
      }
    }
    if (piece.length < TerritoryView.minPiece) continue;
    var cx = 0.0, cy = 0.0;
    for (final p in piece) {
      cx += p.x;
      cy += p.y;
    }
    cx /= piece.length;
    cy /= piece.length;
    Position? best;
    var bestD = double.infinity;
    for (final p in piece) {
      if (wet(p.x, p.y)) continue;
      final d = (p.x - cx) * (p.x - cx) + (p.y - cy) * (p.y - cy);
      if (d < bestD) {
        bestD = d;
        best = p;
      }
    }
    if (best != null) out.add('piece ${best.x},${best.y},$owner,${piece.length}');
  }
  return out;
}

List<String> told(TerritoryView v) => [
      for (final e in v.edges) 'edge ${e.x},${e.y},${e.dx},${e.dy},${e.owner},${e.other}',
      for (final (p, o) in v.band) 'band ${p.x},${p.y},$o',
      for (final (p, o) in v.land) 'land ${p.x},${p.y},$o',
      for (final g in v.pieces) 'piece ${g.at.x},${g.at.y},${g.owner},${g.tiles}',
    ];

List<String> scene(List<SceneObject> objects) => [
      for (final o in objects)
        '${o.kind} ${o.id} ${o.position} ${o.own} ${o.ground} ${o.lift} ${o.hitBox} ${o.order} ${o.stackCount} ${o.stackReady} '
            '${identityHashCode(o.building)} ${[for (final l in o.links) '${l.dx}:${l.dy}:${l.reach}:${l.rise}']}',
    ];

void main() {
  setUp(() => GameRng.seed(1));

  test('the borders and pieces of land are those of the plain way, on random worlds', () {
    for (var seed = 1; seed <= 12; seed++) {
      final s = randomWorld(seed);
      expect(told(TerritoryView.of(s, 'player')!), plainView(s), reason: 'seed $seed');
    }
  });

  test('the borders and pieces of land are those of the plain way, on Europe', () {
    final s = europe();
    expect(told(TerritoryView.of(s, s.currentPlayerId)!), plainView(s));
  });

  test('a change of the map that moves no water keeps the view; new water makes it anew', () {
    var s = randomWorld(3);
    var x = 0;
    while (s.map.getTileAt(x, 7).type == TileType.water) {
      x++;
    }
    s = s.copyWith(map: s.map.withTile(forest(x, 7, 9)));
    final first = TerritoryView.of(s, 'player');
    final harvested = s.copyWith(map: s.map.withTile(forest(x, 7, 5)));
    expect(identical(Territory.of(harvested), Territory.of(s)), isTrue, reason: 'the same land');
    expect(TerritoryView.of(harvested, 'player'), same(first));
    final flooded = harvested.copyWith(map: harvested.map.withTile(water(s.buildings.first.position.x + 1, s.buildings.first.position.y)));
    expect(TerritoryView.of(flooded, 'player'), isNot(same(first)));
    expect(told(TerritoryView.of(flooded, 'player')!), plainView(flooded));
  });

  testWidgets('the picture of the world is kept while nothing on it changes, and made in the background it is the one painted', (tester) async {
    final start = europe();
    final explored = ExploredArea()..showWorld(start);
    WorldLand landOf(GameState s, {bool masked = false}) {
      final factions = FactionView.of(s, FactionTables.of(europe2020, s.regionLayer!))!;
      final view = TerritoryView.of(s, s.currentPlayerId, seen: masked ? (x, y) => true : null, seenStamp: masked ? 1 : null)!;
      return WorldLand.of(view, factions: factions, colors: OwnerColors.of(const []));
    }

    Future<List<int>> bytes(WorldPicture w) async =>
        (await tester.runAsync(() => w.image!.toByteData(format: ui.ImageByteFormat.rawRgba)))!.buffer.asUint8List();

    /// Lets a job in the background run to its end (its slices are timers, the image comes from outside the fake time).
    Future<void> finish(WorldPicture w) async {
      for (var i = 0; i < 500 && w.busy; i++) {
        await tester.pump(const Duration(milliseconds: 1));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      }
      expect(w.busy, isFalse);
    }

    final kept = WorldPicture();
    addTearDown(kept.dispose);
    kept.ensure(start.map, explored, land: landOf(start));
    final first = kept.image;

    // A new view of the same land (the list of buildings is another, the sources the same) makes no new image.
    final again = start.copyWith(map: start.map.withTiles([start.map.getTileAt(0, 0)]));
    kept.ensure(again.map, explored, land: landOf(again));
    expect(kept.image, same(first));
    expect(kept.made, 1);

    // Outposts lost: made in the background, the image is what painting it shows; asking about every tile (a view that
    // hides nothing but has a mask) gives the same as going through the list of the land.
    final cities = CityArea.of(start);
    final gone = start.buildings.where((b) => b.type != BuildingType.wall && cities.cityAt(b.position) == null).take(8).toSet();
    final state = start.copyWith(buildings: [for (final b in start.buildings) if (!gone.contains(b)) b]);
    kept.ensure(state.map, explored, land: landOf(state), background: true);
    await finish(kept);
    expect(kept.made, 2);
    for (final masked in [false, true]) {
      final fresh = WorldPicture()..ensure(state.map, explored, land: landOf(state, masked: masked));
      addTearDown(fresh.dispose);
      expect(await bytes(kept), await bytes(fresh), reason: 'masked $masked');
    }

    // No land at all: transparent nowhere, the terrain alone.
    kept.ensure(state.map, explored, background: true);
    await finish(kept);
    final bare = WorldPicture()..ensure(state.map, explored);
    addTearDown(bare.dispose);
    expect(await bytes(kept), await bytes(bare));
  });

  test('items are found again where they stand, also after many are gone, and a new one is not', () {
    final before = [for (var i = 0; i < 100; i++) Object()];
    final now = [...before.sublist(0, 10), Object(), ...before.sublist(40), before[20], for (var i = 0; i < 20; i++) Object(), before[11]];
    final match = ListMatch(before);
    for (final item in now) {
      final at = match.find(item);
      if (at >= 0) expect(before[at], same(item));
    }
    final again = ListMatch(before);
    final found = [for (final item in now) if (again.find(item) >= 0) item];
    // (the first of a run that moved may be missed, never more than the run that makes the table)
    expect(found.length, greaterThanOrEqualTo(70 - ListMatch.near));
  });

  test('a building that appears grows, one that is hit shakes, and neither one that is kept', () {
    final kept = Building.create(BuildingType.farm, pos(2, 2), ownerID: 'player');
    final other = Building.create(BuildingType.wall, pos(3, 3), ownerID: 'player');
    final motion = SceneMotion()..update(units: const [], buildings: [kept, other], now: 0);
    expect(motion.busy(0), isFalse);
    final late_ = Building.create(BuildingType.farm, pos(4, 4), ownerID: 'player');
    motion.update(units: const [], buildings: [kept, other, late_], now: 1);
    expect(motion.grow(late_.id, 1.1), isNot(1));
    expect(motion.grow(kept.id, 1.1), 1);
    // The wall is hit (a new object for the same building): it does not grow again.
    motion.update(units: const [], buildings: [kept, other.copyWith(currentHealth: other.currentHealth - 5), late_], now: 5);
    expect(motion.busy(5.1), isTrue);
    expect(motion.grow(other.id, 5.1), 1);
    // Gone and back again: it appears anew.
    motion.update(units: const [], buildings: [kept, late_], now: 9);
    motion.update(units: const [], buildings: [kept, late_, other], now: 10);
    expect(motion.grow(other.id, 10.1), isNot(1));
  });

  testWidgets('the tint of the land taken over from the view before is the tint made anew', (tester) async {
    final s = randomWorld(6);
    final models = ModelPainter();
    final clock = AmbientClock();
    addTearDown(clock.dispose);
    Future<List<int>> paint(GameState state, Object? terrain, {double centre = 30}) async {
      final camera = IsoCamera(centerX: centre, centerY: 30, zoom: 0.4)..viewport = const ui.Size(800, 600);
      final recorder = ui.PictureRecorder();
      ScenePainter(
        camera: camera,
        scene: const [],
        field: TerrainField(state.map.getTileAt),
        terrain: terrain,
        overlay: SceneOverlay(territory: TerritoryView.of(state, 'player'), landTint: true),
        colors: OwnerColors.of(const ['ai_player']),
        models: models,
        clock: clock,
        onError: (e, _) => fail('$e'),
      ).paint(ui.Canvas(recorder), const ui.Size(800, 600));
      final image = recorder.endRecording().toImageSync(800, 600);
      return (await tester.runAsync(() => image.toByteData()))!.buffer.asUint8List();
    }

    final changed = s.copyWith(buildings: s.buildings.sublist(6));
    final first = await paint(s, 'ground');
    final taken = await paint(changed, 'ground');
    expect(taken, isNot(first));
    await paint(randomWorld(7), null);
    expect(await paint(changed, null), taken);

    // The outlines of the borders are kept while land and camera stay, and made again when either moves: each time the
    // picture is the one a painter that keeps nothing (no ground named) makes.
    expect(await paint(changed, 'ground'), taken);
    expect(await paint(changed, 'ground'), taken, reason: 'painted from the kept outlines');
    final moved = await paint(changed, 'ground', centre: 36);
    expect(moved, isNot(taken));
    expect(await paint(changed, null, centre: 36), moved);
    expect(await paint(changed, 'ground'), taken);
    final other = await paint(s, 'ground');
    expect(other, first);
  });

  test('what the bar shows is what the rules count, also when it is asked again', () {
    final s = europe();
    final me = s.currentPlayerId;
    expect(ResourceChipFormat.perRound(s, me), IncomeRules.netPerRound(s, me));
    expect(ResourceChipFormat.perRound(s, me), same(ResourceChipFormat.perRound(s, me)));
    // Counting all countries in one pass first gives the ranking of counting them one by one.
    StatsService.ofEach(s, [for (final p in s.playerManager.allPlayers) p.id]);
    final together = ScoreService.getPlayerRanking(s);
    final alone = ScoreService.getPlayerRanking(s.copyWith());
    expect([for (final e in together) '${e.key} ${e.value}'], [for (final e in alone) '${e.key} ${e.value}']);
  });

  test('the scene laid out with a cache is the scene laid out anew', () {
    final random = math.Random(9);
    var s = randomWorld(4).copyWith(units: [unitAt(UnitType.settler, 3, 3), unitAt(UnitType.settler, 3, 3)]);
    final cache = SceneCache();
    var terrain = 0;
    var reused = 0;
    List<SceneObject> last = const [];
    for (var step = 0; step < 60; step++) {
      final buildings = [...s.buildings];
      switch (random.nextInt(8)) {
        case 0:
          buildings.removeAt(random.nextInt(buildings.length));
        case 1:
          final at = buildings[random.nextInt(buildings.length)].position;
          buildings.add(Building.create(BuildingType.wall, pos(at.x + 1, at.y + random.nextInt(2)),
              ownerID: random.nextBool() ? 'player' : 'ai_player'));
        case 2:
          final i = random.nextInt(buildings.length);
          buildings[i] = buildings[i].copyWith(ownerID: buildings[i].ownerID == 'player' ? 'ai_player' : 'player');
        case 3:
          final at = buildings[random.nextInt(buildings.length)].position;
          s = s.copyWith(map: s.map.withTile(Tile(position: pos(at.x + 1, at.y), type: TileType.mountain)));
          terrain++;
        case 4:
          // Many gone in a row, others come back at the end and in another order.
          final gone = buildings.sublist(5, 20);
          buildings.removeRange(5, 20);
          buildings.addAll(gone.reversed);
        case 5:
          for (var k = 0; k < 12; k++) {
            buildings.insert(k, Building.create(BuildingType.farm, pos(random.nextInt(60), random.nextInt(60)), ownerID: 'player'));
          }
          buildings.removeRange(30, 42);
        case 6:
          final i = random.nextInt(buildings.length);
          buildings[i] = buildings[i].copyWith(currentHealth: 1 + random.nextInt(40));
        default:
          break;
      }
      s = s.copyWith(buildings: buildings);
      List<SceneObject> layout(SceneCache? cache) => SceneLayout.layout(
            field: TerrainField(s.map.getTileAt),
            units: s.units,
            buildings: [for (final b in s.buildings) if (b.ownerID == 'player') b],
            enemyBuildings: [for (final b in s.buildings) if (b.ownerID != 'player') b],
            cache: cache,
            terrain: terrain,
          );
      final kept = layout(cache);
      expect(scene(kept), scene(layout(null)), reason: 'step $step');
      final before = Set<SceneObject>.identity()..addAll(last);
      reused += kept.where(before.contains).length;
      last = kept;
    }
    expect(reused, greaterThan(500), reason: 'the objects of what stays as it is are kept');
  });
}
