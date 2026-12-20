import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/list_changes.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// Grass everywhere from -30 to 30 (only the tiles of [water] are water).
GameState land({List<Building> buildings = const [], Set<Position> water = const {}}) {
  var map = TileMap(seed: 1);
  for (var x = -30; x <= 30; x++) {
    for (var y = -30; y <= 30; y++) {
      final p = pos(x, y);
      map = map.withTile(Tile(
        position: p,
        type: water.contains(p) ? TileType.water : TileType.grass,
        hasBuilding: buildings.any((b) => b.position == p),
      ));
    }
  }
  return GameState.empty().copyWith(
    map: map,
    buildings: buildings,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'player',
  );
}

Building bld(BuildingType t, int x, int y, {String owner = 'player', int level = 1}) =>
    Building.create(t, pos(x, y), ownerID: owner).copyWith(level: level);

Building city(int x, int y, {String owner = 'player', int level = 1}) => bld(BuildingType.cityCenter, x, y, owner: owner, level: level);

/// How many tiles from -30 to 30 [t] gives to [player].
int tilesOf(Territory t, String player) {
  var n = 0;
  for (var x = -30; x <= 30; x++) {
    for (var y = -30; y <= 30; y++) {
      if (t.isOwn(player, pos(x, y))) n++;
    }
  }
  return n;
}

Territory territoryOf(List<Building> buildings, {Set<Position> water = const {}}) =>
    Territory.of(land(buildings: buildings, water: water));

void main() {
  setUp(() {
    GameRng.seed(1);
    Territory.clearCache();
  });

  group('what a building claims', () {
    int radius(BuildingType type, {int level = 1}) => TerritorySource.claimOf(bld(type, 0, 0, level: level)).$2;

    test('a city: its core radius plus the countryside', () {
      for (final (level, r) in [(1, 5), (2, 5), (3, 6), (5, 7), (7, 8), (9, 9), (11, 10)]) {
        expect(radius(BuildingType.cityCenter, level: level), r, reason: 'level $level');
        expect(radius(BuildingType.cityCenter, level: level), CityArea.claimRadiusFor(level));
      }
    });

    test('a fortress 4, a harbour 2, a tower 2 growing to 4', () {
      expect(radius(BuildingType.fortress), 4);
      expect(radius(BuildingType.harbour), 2);
      expect([for (final l in [1, 4, 5, 9, 10, 20]) radius(BuildingType.defensiveTower, level: l)], [2, 2, 3, 3, 4, 4]);
    });

    test('a mine, a lumber camp and a farm: 1, 2 from level 5, 3 from level 10', () {
      for (final t in [BuildingType.mine, BuildingType.lumberCamp, BuildingType.farm]) {
        expect([for (final l in [1, 4, 5, 9, 10, 30]) radius(t, level: l)], [1, 1, 2, 2, 3, 3], reason: t.name);
      }
    });

    test('every other building claims only its own tile', () {
      for (final t in BuildingType.values) {
        final (tier, r) = TerritorySource.claimOf(bld(t, 0, 0));
        expect(r, greaterThanOrEqualTo(0), reason: t.name);
        if (tier == SourceTier.site) expect(r, 0, reason: t.name);
      }
      for (final t in [BuildingType.wall, BuildingType.barracks, BuildingType.warehouse, BuildingType.flakTower, BuildingType.housing]) {
        expect(TerritorySource.claimOf(bld(t, 0, 0)), (SourceTier.site, 0), reason: t.name);
      }
    });
  });

  group('the claims of one building', () {
    test('a level 1 city holds the diamond of radius 5: 61 tiles, and nothing beyond', () {
      final t = territoryOf([city(0, 0)]);
      expect(tilesOf(t, 'player'), 61);
      expect(t.isOwn('player', pos(5, 0)), isTrue);
      expect(t.isOwn('player', pos(3, 2)), isTrue);
      expect(t.isOwn('player', pos(6, 0)), isFalse);
      expect(t.isOwn('player', pos(4, 2)), isFalse);
      expect(t.ownerAt(pos(10, 10)), isNull);
    });

    test('a wall holds the tile it stands on and nothing around it', () {
      final t = territoryOf([bld(BuildingType.wall, 4, 4)]);
      expect(tilesOf(t, 'player'), 1);
      expect(t.ownerAt(pos(4, 4)), 'player');
      expect(t.sourceAt(pos(4, 4))!.type, BuildingType.wall);
    });

    test('a building on land of a city: the tile is its owner\'s, the claim under it is the city\'s (claimSourceAt)', () {
      final t = territoryOf([city(0, 0), bld(BuildingType.wall, 2, 0), bld(BuildingType.wall, 4, 0, owner: 'ai_player_1')]);
      expect(t.sourceAt(pos(2, 0))!.type, BuildingType.wall);
      expect(t.claimSourceAt(pos(2, 0))!.type, BuildingType.cityCenter);
      // A wall of a rival in the countryside of the city: its own tile is the rival's, the land under it is the city's.
      expect(t.ownerAt(pos(4, 0)), 'ai_player_1');
      expect(t.claimSourceAt(pos(4, 0))!.ownerId, 'player');
      // Free land under a wall: the wall holds the tile and no claim holds it.
      final free = territoryOf([bld(BuildingType.wall, 30, 30)]);
      expect(free.ownerAt(pos(30, 30)), 'player');
      expect(free.claimSourceAt(pos(30, 30)), isNull);
      expect(free.claimedTiles, 1);
    });

    test('forEachClaimed visits every owned tile once, with the owner ownerAt gives (an enclave is its builder\'s)', () {
      final t = territoryOf([city(0, 0), bld(BuildingType.wall, 2, 0, owner: 'ai_player_1'), bld(BuildingType.farm, 12, 0)]);
      final seen = <Position, String>{};
      t.forEachClaimed((x, y, owner) {
        final p = pos(x, y);
        expect(seen.containsKey(p), isFalse, reason: 'twice: $p');
        seen[p] = owner;
      });
      expect(seen.length, t.claimedTiles);
      for (final e in seen.entries) {
        expect(t.ownerAt(e.key), e.value, reason: '${e.key}');
      }
      expect(seen[pos(2, 0)], 'ai_player_1');
    });

    test('forEachClaimed gives the real coordinates of land left of and above 0 too (no shifts of negative numbers)', () {
      final t = territoryOf([city(-40, -70)]);
      var n = 0;
      t.forEachClaimed((x, y, owner) {
        n++;
        expect((x + 40).abs() + (y + 70).abs(), lessThanOrEqualTo(5), reason: '($x,$y) is not near the city at (-40,-70)');
      });
      expect(n, 61);
    });

    test('a tower of level 1 holds 13 tiles, a farm 5, a fortress 41', () {
      expect(tilesOf(territoryOf([bld(BuildingType.defensiveTower, 0, 0)]), 'player'), 13);
      expect(tilesOf(territoryOf([bld(BuildingType.farm, 0, 0)]), 'player'), 5);
      expect(tilesOf(territoryOf([bld(BuildingType.fortress, 0, 0)]), 'player'), 41);
    });

    test('water is claimed as far as land', () {
      final water = {for (var x = 1; x <= 4; x++) pos(x, 0)};
      final t = territoryOf([city(0, 0)], water: water);
      expect(t.isOwn('player', pos(3, 0)), isTrue);
      expect(tilesOf(t, 'player'), 61);
    });
  });

  group('who wins a tile', () {
    test('the tile of a building is its owner\'s, also inside the core of a foreign city (an enclave)', () {
      final t = territoryOf([city(0, 0), bld(BuildingType.wall, 1, 1, owner: 'ai_player_1')]);
      expect(t.ownerAt(pos(1, 1)), 'ai_player_1');
      expect(t.ownerAt(pos(1, 0)), 'player');
      expect(t.ownerAt(pos(2, 1)), 'player');
    });

    test('a wall of another player inside a countryside is an enclave too, and the land around stays', () {
      final t = territoryOf([city(0, 0), bld(BuildingType.wall, 5, 0, owner: 'ai_player_1')]);
      expect(t.ownerAt(pos(5, 0)), 'ai_player_1');
      expect(t.ownerAt(pos(4, 0)), 'player');
    });

    test('a new city takes the countryside tiles that are nearer to it, also from an older city (D-27)', () {
      // A at (0,0) reaches 5; B at (7,0) reaches 5. Tile (3,3): 6 from A (out of reach), 7 from B (out of reach).
      // Tile (4,2): 6 from A (out), 5 from B. Tile (3,2): 5 from A, 6 from B: A. Tile (4,1): 5 from A, 4 from B: B.
      final alone = territoryOf([city(0, 0)]);
      expect(alone.ownerAt(pos(4, 1)), 'player');
      final both = territoryOf([city(0, 0), city(7, 0, owner: 'ai_player_1')]);
      expect(both.ownerAt(pos(4, 1)), 'ai_player_1');
      expect(both.ownerAt(pos(3, 2)), 'player');
    });

    test('on a tie the older city wins, whatever the owner', () {
      // (3,0): 3 from A at (0,0) and 3 from B at (6,0); both reach it; not in the core of either (core radius 2).
      final aFirst = territoryOf([city(0, 0), city(6, 0, owner: 'ai_player_1')]);
      expect(aFirst.ownerAt(pos(3, 0)), 'player');
      final bFirst = territoryOf([city(6, 0, owner: 'ai_player_1'), city(0, 0)]);
      expect(bFirst.ownerAt(pos(3, 0)), 'ai_player_1');
    });

    test('a city takes the land of a foreign tower and outposts in its reach, but not their own tiles', () {
      final tower = bld(BuildingType.defensiveTower, 6, 0, owner: 'ai_player_1');
      final farm = bld(BuildingType.farm, 4, 3, owner: 'ai_player_1');
      final t = territoryOf([tower, farm, city(0, 0)]);
      expect(t.ownerAt(pos(5, 0)), 'player'); // the tower claimed it, the city comes first
      expect(t.ownerAt(pos(6, 0)), 'ai_player_1'); // the tower's own tile
      expect(t.ownerAt(pos(4, 3)), 'ai_player_1'); // the farm's own tile
      expect(t.ownerAt(pos(7, 0)), 'ai_player_1'); // beyond the city's reach
    });

    test('a fortress or tower takes only tiles that are not taken yet; older first', () {
      final a = bld(BuildingType.defensiveTower, 0, 0);
      final b = bld(BuildingType.defensiveTower, 3, 0, owner: 'ai_player_1');
      final aFirst = territoryOf([a, b]);
      expect(aFirst.ownerAt(pos(2, 0)), 'player');
      expect(aFirst.ownerAt(pos(1, 0)), 'player');
      expect(aFirst.ownerAt(pos(4, 0)), 'ai_player_1');
      final bFirst = territoryOf([b, a]);
      expect(bFirst.ownerAt(pos(2, 0)), 'ai_player_1');
      expect(bFirst.ownerAt(pos(1, 0)), 'ai_player_1');
      expect(bFirst.ownerAt(pos(-1, 0)), 'player');
    });

    test('outposts are the weakest: a tower beats a farm on a shared tile, whichever is older', () {
      final farm = bld(BuildingType.farm, 0, 0);
      final tower = bld(BuildingType.defensiveTower, 2, 0, owner: 'ai_player_1');
      for (final list in [[farm, tower], [tower, farm]]) {
        final t = territoryOf(list);
        expect(t.ownerAt(pos(1, 0)), 'ai_player_1', reason: 'tile (1,0) is 1 from the farm and 1 from the tower');
        expect(t.ownerAt(pos(0, 0)), 'player'); // the farm's own tile
        expect(t.ownerAt(pos(-1, 0)), 'player'); // only the farm reaches it
      }
    });

    test('a captured building changes its claim to the new owner at once', () {
      final farm = bld(BuildingType.farm, 0, 0);
      expect(territoryOf([farm]).ownerAt(pos(1, 0)), 'player');
      expect(territoryOf([farm.copyWith(ownerID: 'ai_player_1')]).ownerAt(pos(1, 0)), 'ai_player_1');
    });

    test('a captured outpost inside a foreign city is an enclave of its new owner, and claims no more there', () {
      final farm = bld(BuildingType.farm, 3, 0, owner: 'ai_player_1');
      final t = territoryOf([city(0, 0), farm]);
      expect(t.ownerAt(pos(3, 0)), 'ai_player_1');
      expect(t.ownerAt(pos(4, 0)), 'player'); // inside the city's reach
      expect(t.ownerAt(pos(2, 0)), 'player');
    });

    test('a captured outpost beside free land claims the free tiles in its reach', () {
      final farm = bld(BuildingType.farm, 5, 0, owner: 'ai_player_1');
      final t = territoryOf([city(0, 0), farm]);
      expect(t.ownerAt(pos(5, 0)), 'ai_player_1');
      expect(t.ownerAt(pos(6, 0)), 'ai_player_1'); // free land, the farm's reach
      expect(t.ownerAt(pos(4, 0)), 'player'); // the city reaches it, and it comes first
    });
  });

  group('the cache', () {
    test('asking again for the same list returns the same territory', () {
      final state = land(buildings: [city(0, 0), bld(BuildingType.farm, 8, 0)]);
      expect(identical(Territory.of(state), Territory.of(state)), isTrue);
    });

    test('a list in which no source changed gives the very same instance (a wall hit, a building trained in)', () {
      final wall = bld(BuildingType.wall, 9, 9);
      final base = land(buildings: [city(0, 0), wall]);
      final before = Territory.of(base);
      final hit = base.copyWith(buildings: [base.buildings[0], wall.copyWith(currentHealth: 1)]);
      expect(identical(Territory.of(hit), before), isTrue);
      final copied = base.copyWith(buildings: [...base.buildings]);
      expect(identical(Territory.of(copied), before), isTrue);
    });

    test('a change that moves a claim gives a new territory: an upgrade that grows the radius, an owner, a new building', () {
      final farm = bld(BuildingType.farm, 8, 0);
      final base = land(buildings: [city(0, 0), farm]);
      final before = Territory.of(base);
      final grown = base.copyWith(buildings: [base.buildings[0], farm.copyWith(level: 5)]);
      expect(identical(Territory.of(grown), before), isFalse);
      expect(Territory.of(grown).ownerAt(pos(10, 0)), 'player');
      expect(before.ownerAt(pos(10, 0)), isNull);
      final taken = base.copyWith(buildings: [base.buildings[0], farm.copyWith(ownerID: 'ai_player_1')]);
      expect(Territory.of(taken).ownerAt(pos(9, 0)), 'ai_player_1');
      final more = base.copyWith(buildings: [...base.buildings, bld(BuildingType.wall, 20, 20)]);
      expect(identical(Territory.of(more), before), isFalse);
    });

    test('an upgrade inside a replaced entry that ListChanges knows about is seen too', () {
      final farm = bld(BuildingType.farm, 8, 0);
      final base = land(buildings: [city(0, 0), farm]);
      final before = Territory.of(base);
      final next = [base.buildings[0], farm.copyWith(level: 10)];
      ListChanges.replaced(next, base.buildings, [1]);
      final grown = Territory.of(base.copyWith(buildings: next));
      expect(identical(grown, before), isFalse);
      expect(grown.ownerAt(pos(11, 0)), 'player');
    });

    test('a city that grows takes more land: the cores come from the same area as CityArea', () {
      final base = land(buildings: [city(0, 0)]);
      final before = Territory.of(base);
      final grown = base.copyWith(buildings: [city(0, 0, level: 3)]);
      final after = Territory.of(grown);
      expect(identical(after, before), isFalse);
      expect(tilesOf(after, 'player'), greaterThan(tilesOf(before, 'player')));
      expect(after.ownerAt(pos(6, 0)), 'player');
    });

    test('a cached result equals a fresh one on a busy map: noted and unnoted changes, cities, the map, earlier lists asked again', () {
      final rng = Random(7);
      const types = [
        BuildingType.farm,
        BuildingType.mine,
        BuildingType.lumberCamp,
        BuildingType.defensiveTower,
        BuildingType.wall,
        BuildingType.fortress,
        BuildingType.cityCenter,
      ];
      String owner() => rng.nextInt(2) == 0 ? 'player' : 'ai_player_1';
      GameState mutate(GameState state) {
        final list = [...state.buildings];
        final i = rng.nextInt(list.length);
        var map = state.map;
        var noted = false;
        switch (rng.nextInt(7)) {
          case 0:
            list.add(bld(types[rng.nextInt(types.length)], rng.nextInt(41) - 20, rng.nextInt(41) - 20, owner: owner()));
          case 1:
            if (list.length > 3) list.removeAt(i);
          case 2:
            list[i] = list[i].copyWith(level: 1 + rng.nextInt(12));
            noted = true;
          case 3:
            list[i] = list[i].copyWith(ownerID: owner());
            noted = true;
          case 4:
            list[i] = list[i].copyWith(currentHealth: 1 + rng.nextInt(50));
            noted = true;
          case 5:
            // A flood: a tile near the cities turns to water, which moves the cores.
            final p = pos(rng.nextInt(21) - 10, rng.nextInt(21) - 10);
            map = map.withTile(Tile(position: p, type: TileType.water));
          default:
            list[i] = list[i].copyWith(currentHealth: 1 + rng.nextInt(50)); // not noted: a list nobody has a note for
        }
        if (noted) ListChanges.replaced(list, state.buildings, [i]);
        return state.copyWith(buildings: list, map: map);
      }

      var state = land(buildings: [city(0, 0), city(9, 2, owner: 'ai_player_1', level: 3)]);
      final history = <GameState>[state];
      for (var step = 0; step < 120; step++) {
        // Sometimes go on from an earlier state: the ring and the lists of that time are asked again.
        state = mutate(rng.nextInt(5) == 0 ? history[rng.nextInt(history.length)] : state);
        history.add(state);
        final asked = rng.nextInt(4) == 0 ? history[rng.nextInt(history.length)] : state;
        final cached = Territory.of(asked);
        final fresh = Territory.uncached(asked);
        expect(cached.sources, fresh.sources, reason: 'step $step');
        expect(cached.claimedTiles, fresh.claimedTiles, reason: 'step $step');
        for (var x = -30; x <= 30; x++) {
          for (var y = -30; y <= 30; y++) {
            expect(cached.ownerAt(pos(x, y)), fresh.ownerAt(pos(x, y)), reason: 'step $step tile $x,$y');
          }
        }
      }
    });
  });
}
