import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ring_planner.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

const me = 'player';
const rival = 'ai_player';

Building city(int x, int y, {String owner = me, int level = 1}) {
  final c = Building.create(BuildingType.cityCenter, pos(x, y), ownerID: owner);
  return level == 1 ? c : c.copyWith(level: level);
}

GameState world(Tile Function(int, int) tileAt, List<Building> buildings, {int half = 40}) {
  final tiles = [
    for (var x = -half; x <= half; x++)
      for (var y = -half; y <= half; y++) tileAt(x, y),
  ];
  final byTile = {for (final b in buildings) b.position};
  return GameState.empty().withEveryoneAtWar().copyWith(
        map: TileMap(seed: 1).withTiles([
          for (final t in tiles) byTile.contains(t.position) ? t.copyWith(hasBuilding: true) : t,
        ]),
        buildings: buildings,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: me,
        turn: 60,
      );
}

Tile grass(int x, int y) => Tile(position: pos(x, y), type: TileType.grass);

/// A strip of land one tile wide along y = 0 in the water.
Tile strip(int x, int y, {Tile Function(int, int)? on}) =>
    y == 0 ? (on?.call(x, y) ?? grass(x, y)) : Tile(position: pos(x, y), type: TileType.water);

GameState withBuildings(GameState s, Iterable<Building> add) => s.copyWith(
      buildings: [...s.buildings, ...add],
      map: s.map.withTiles([for (final b in add) s.map.getTile(b.position).copyWith(hasBuilding: true)]),
    );

Iterable<Building> walls(Iterable<Position> at, {String owner = me}) =>
    [for (final p in at) Building.create(BuildingType.wall, p, ownerID: owner)];

void main() {
  setUp(() => GameRng.seed(1));

  group('on open land', () {
    test('a ring round a city closes it, and only then', () {
      final c = city(0, 0);
      final s = world(grass, [c]);
      expect(RingPlanner.isClosed(s, me, [c]), isFalse);
      final plan = RingPlanner.plan(s, me, [c])!;
      // The core of a village reaches 2 tiles, plus the margin kept inside.
      final inner = RingPlanner.interiorRadius(s, c);
      expect(plan.tiles, isNotEmpty);
      expect(plan.tiles.length, inInclusiveRange(4 * (inner + 1) - 4, 4 * (inner + 1) + 4));
      for (final p in plan.tiles) {
        expect(p.manhattanDistance(c.position), greaterThan(inner), reason: 'nothing inside the margin');
      }
      final closed = withBuildings(s, walls(plan.tiles));
      expect(RingPlanner.isClosed(closed, me, [c]), isTrue);
      // One wall less and a walker gets out.
      final gap = withBuildings(s, walls(plan.tiles.skip(1)));
      expect(RingPlanner.isClosed(gap, me, [c]), isFalse);
    });

    test('what stands is not planned again, and finishing the rest closes the ring', () {
      final c = city(0, 0);
      final s = world(grass, [c]);
      final full = RingPlanner.plan(s, me, [c])!;
      final half = full.tiles.take(full.tiles.length ~/ 2).toList();
      final partial = withBuildings(s, walls(half));
      final rest = RingPlanner.plan(partial, me, [c])!;
      expect(rest.tiles.length, lessThanOrEqualTo(full.tiles.length - half.length));
      expect(rest.tiles.toSet().intersection(half.toSet()), isEmpty);
      expect(RingPlanner.isClosed(withBuildings(partial, walls(rest.tiles)), me, [c]), isTrue);
    });

    test('towers count like walls for the ring', () {
      final c = city(0, 0);
      final s = world(grass, [c]);
      final plan = RingPlanner.plan(s, me, [c])!;
      final towers = [for (final p in plan.tiles) Building.create(BuildingType.defensiveTower, p, ownerID: me)];
      expect(RingPlanner.isClosed(withBuildings(s, towers), me, [c]), isTrue);
    });

    test('a ring takes more than a limit of tiles only on request', () {
      final c = city(0, 0);
      final s = world(grass, [c]);
      expect(RingPlanner.plan(s, me, [c], limit: 5), isNull);
      expect(RingPlanner.plan(s, me, [c], limit: 80), isNotNull);
    });

    test('two cities get one ring round both', () {
      final a = city(0, 0), b = city(7, 0);
      final s = world(grass, [a, b]);
      final plan = RingPlanner.plan(s, me, [a, b])!;
      expect(RingPlanner.isClosed(withBuildings(s, walls(plan.tiles)), me, [a, b]), isTrue);
      final alone = RingPlanner.plan(s, me, [a])!;
      expect(plan.tiles.length, lessThan(2 * alone.tiles.length), reason: 'one ring is cheaper than two');
    });

    test('a city that has grown has outgrown a ring planned for its village', () {
      final c = city(0, 0);
      final s = world(grass, [c]);
      final plan = RingPlanner.plan(s, me, [c])!;
      expect(RingPlanner.outgrown(s, [c], plan.interiors), isFalse);
      final big = city(0, 0, level: 6);
      final grown = world(grass, [big]);
      expect(RingPlanner.outgrown(grown, [big], plan.interiors), isTrue);
    });
  });

  group('by the shape of the land', () {
    test('water is a barrier: an island needs no wall', () {
      final c = city(0, 0);
      final s = world((x, y) => x.abs() + y.abs() <= 6 ? grass(x, y) : Tile(position: pos(x, y), type: TileType.water), [c]);
      final plan = RingPlanner.plan(s, me, [c])!;
      expect(plan.tiles, isEmpty);
      expect(RingPlanner.isClosed(s, me, [c]), isTrue);
    });

    test('on a strip of land one wall is enough, on the cheapest tile', () {
      final c = city(0, 0);
      final s = world((x, y) => strip(x, y, on: (x, y) {
            if (x == 5) return Tile(position: pos(x, y), type: TileType.forest, resourceType: ResourceType.wood, resourceAmount: 30);
            if (x == 6) return Tile(position: pos(x, y), type: TileType.grass, resourceType: ResourceType.stone, resourceAmount: 20);
            if (x == 7) return Tile(position: pos(x, y), type: TileType.grass, resourceType: ResourceType.food, resourceAmount: 20);
            return grass(x, y);
          }), [c]);
      final plan = RingPlanner.plan(s, me, [c])!;
      // The east and the west of the strip are open: two walls.
      expect(plan.tiles.length, 2);
      for (final p in plan.tiles) {
        expect(s.map.getTile(p).resourceType, isNull, reason: 'open grass is preferred: $p');
        expect(s.map.getTile(p).type, TileType.grass);
      }
    });

    test('a wall goes through a forest when the forest is all there is', () {
      final c = city(0, 0);
      final s = world((x, y) => strip(x, y, on: (x, y) {
            if (x.abs() >= 5) return Tile(position: pos(x, y), type: TileType.forest, resourceType: ResourceType.wood, resourceAmount: 30);
            return grass(x, y);
          }), [c]);
      final plan = RingPlanner.plan(s, me, [c])!;
      expect(plan.tiles.length, 2);
      expect(RingPlanner.isClosed(withBuildings(s, walls(plan.tiles)), me, [c]), isTrue);
    });

    test('farms and houses are no barrier: the ring runs round them', () {
      final c = city(0, 0);
      final base = world(strip, [c]);
      // A row of farms across the strip east of the city, where the ring would be cheapest.
      final farms = [for (var x = 5; x <= 9; x++) Building.create(BuildingType.farm, pos(x, 0), ownerID: me)];
      final s = withBuildings(base, farms);
      final plan = RingPlanner.plan(s, me, [c])!;
      for (final p in plan.tiles) {
        expect(farms.any((f) => f.position == p), isFalse, reason: 'no wall on a farm');
      }
      expect(RingPlanner.isClosed(s, me, [c]), isFalse, reason: 'farms do not close the strip');
      expect(RingPlanner.isClosed(withBuildings(s, walls(plan.tiles)), me, [c]), isTrue);
    });

    test('another player\'s land is never walled over', () {
      final c = city(0, 0);
      final theirs = city(8, 0, owner: rival);
      final s = world(strip, [c, theirs]);
      final plan = RingPlanner.plan(s, me, [c]);
      expect(plan, isNotNull);
      final area = CityArea.of(s);
      for (final p in plan!.tiles) {
        expect(area.ownerAt(p), isNot(rival), reason: 'tile $p lies on the rival land');
      }
    });

    test('with no tile left to build on there is no ring (not a useless stub)', () {
      final c = city(0, 0);
      final s = world(strip, [c]);
      final everything = {for (var x = -30; x <= 30; x++) pos(x, 0)};
      expect(RingPlanner.plan(s, me, [c], avoid: everything), isNull);
    });

    test('a tile to avoid is left out', () {
      final c = city(0, 0);
      final s = world(strip, [c]);
      final first = RingPlanner.plan(s, me, [c])!;
      final second = RingPlanner.plan(s, me, [c], avoid: first.tiles.toSet())!;
      expect(second.tiles.toSet().intersection(first.tiles.toSet()), isEmpty);
      expect(second.tiles, isNotEmpty);
    });
  });

  group('towers behind the ring', () {
    test('cover every wall within reach, inside the ring, on open land', () {
      final c = city(0, 0);
      final s = world(grass, [c]);
      final ring = RingPlanner.plan(s, me, [c])!;
      var closed = withBuildings(s, walls(ring.tiles));
      expect(RingPlanner.isClosed(closed, me, [c]), isTrue);
      final sites = RingPlanner.towerSites(closed, me, [c]);
      expect(sites, isNotEmpty);
      expect(sites.length, lessThanOrEqualTo(RingPlanner.maxTowers));
      for (final p in sites) {
        expect(p.manhattanDistance(c.position), lessThan(ring.tiles.map((t) => t.manhattanDistance(c.position)).reduce((a, b) => a < b ? a : b)),
            reason: 'a tower stands inside the wall, not on it: $p');
      }
      closed = withBuildings(closed, [for (final p in sites) Building.create(BuildingType.defensiveTower, p, ownerID: me)]);
      for (final w in ring.tiles) {
        expect(sites.any((t) => t.manhattanDistance(w) <= RingPlanner.cover), isTrue, reason: 'wall $w is covered');
      }
      expect(RingPlanner.towerSites(closed, me, [c]), isEmpty, reason: 'nothing more is needed');
    });

    test('no sites while the ring is open', () {
      final c = city(0, 0);
      final s = world(grass, [c]);
      expect(RingPlanner.towerSites(s, me, [c]), isEmpty);
    });
  });
}
