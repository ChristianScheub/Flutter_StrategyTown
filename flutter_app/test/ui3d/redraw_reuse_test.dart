import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_city_frontend/ui3d/hud/faction_view.dart';
import 'package:flutter_city_frontend/ui3d/render/scene.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart' show OwnerColors;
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

  testWidgets('the picture of the world is kept while nothing on it changes and patched where little does', (tester) async {
    final start = europe();
    final explored = ExploredArea()..showWorld(start);
    WorldLand landOf(GameState s) {
      final factions = FactionView.of(s, FactionTables.of(europe2020, s.regionLayer!))!;
      return WorldLand.of(TerritoryView.of(s, s.currentPlayerId)!, factions: factions, colors: OwnerColors.of(const []));
    }

    Future<List<int>> bytes(WorldPicture w) async =>
        (await tester.runAsync(() => w.image!.toByteData(format: ui.ImageByteFormat.rawRgba)))!.buffer.asUint8List();

    final kept = WorldPicture();
    addTearDown(kept.dispose);
    kept.ensure(start.map, explored, land: landOf(start));
    final first = kept.image;

    // A new view of the same land (the list of buildings is another, the sources the same) makes no new image.
    final again = start.copyWith(map: start.map.withTiles([start.map.getTileAt(0, 0)]));
    kept.ensure(again.map, explored, land: landOf(again));
    expect(kept.image, same(first));
    expect(kept.wholePaints, 1);

    // Outposts lost and won: the picture is patched, step by step, and is what a new one shows.
    var state = start;
    for (var step = 1; step <= 3; step++) {
      final gone = state.buildings.where((b) => b.type != BuildingType.cityCenter && b.type != BuildingType.wall).take(4).toSet();
      expect(gone, isNotEmpty);
      state = state.copyWith(buildings: [for (final b in state.buildings) if (!gone.contains(b)) b]);
      final land = landOf(state);
      kept.ensure(state.map, explored, land: land);
      final fresh = WorldPicture()..ensure(state.map, explored, land: land);
      addTearDown(fresh.dispose);
      expect(await bytes(kept), await bytes(fresh), reason: 'step $step');
    }
    expect(kept.patchPaints, greaterThan(0));

    // All the land gone: more differs than a patch takes, the picture is painted as a whole.
    final wholes = kept.wholePaints;
    final empty = state.copyWith(buildings: const []);
    kept.ensure(empty.map, explored);
    final fresh = WorldPicture()..ensure(empty.map, explored);
    addTearDown(fresh.dispose);
    expect(kept.wholePaints, wholes + 1);
    expect(await bytes(kept), await bytes(fresh));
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
      switch (random.nextInt(5)) {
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
