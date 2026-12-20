import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

GameState land(List<Building> buildings, {Map<ResourceType, int> victim = const {}, Map<ResourceType, int> taker = const {}}) {
  var map = TileMap(seed: 1);
  for (var x = -30; x <= 30; x++) {
    for (var y = -30; y <= 30; y++) {
      final p = pos(x, y);
      map = map.withTile(Tile(position: p, type: TileType.grass, hasBuilding: buildings.any((b) => b.position == p)));
    }
  }
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        buildings: buildings,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
        turn: 5,
      );
  ResourcesCollection set(Map<ResourceType, int> m) =>
      ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: m[t] ?? 0)});
  s = s.updatePlayerResources('ai_player', set(victim));
  s = s.updatePlayerResources('player', set(taker));
  return s;
}

Building city(int x, int y, {String owner = 'ai_player', int level = 1}) {
  var b = Building.create(BuildingType.cityCenter, pos(x, y), ownerID: owner);
  for (var l = 1; l < level; l++) {
    b = b.upgrade();
  }
  return b;
}

Building bld(BuildingType t, int x, int y, {String owner = 'ai_player'}) => Building.create(t, pos(x, y), ownerID: owner);

void main() {
  setUp(() => GameRng.seed(1));

  group('a captured city', () {
    test('has half the level (rounded down, at least 1) and half the health of its new maximum', () {
      for (final (old, now) in [(1, 1), (2, 1), (3, 1), (8, 4), (9, 4), (21, 10)]) {
        final c = city(0, 0, level: old);
        final s = land([c, city(25, 25)]);
        final t = CityFall.take(s, c.id, 'player');
        final f = t.buildings.firstWhere((b) => b.id == c.id);
        expect(f.level, now, reason: 'level $old');
        expect(f.ownerID, 'player');
        expect(f.currentHealth, (f.maxHealth / 2).round());
        var ref = city(0, 0, level: now);
        expect(f.maxHealth, ref.maxHealth);
      }
    });

    test('buildings inside the new core go to the new owner; everything outside stays with its owner, nothing is demolished', () {
      final c = city(0, 0, level: 10); // radius 6 -> level 5, radius 4
      final inside = bld(BuildingType.mine, 2, 0);
      final outside = bld(BuildingType.farm, 6, 0);
      final far = bld(BuildingType.lumberCamp, 6, 1);
      final wall = bld(BuildingType.wall, 0, 6); // claims only its own tile
      final tower = bld(BuildingType.defensiveTower, 1, 1); // inside the new core: goes to the taker (D-19)
      final otherCity = city(25, 25);
      final farFromAll = bld(BuildingType.farm, 25, 24); // belongs to the other city
      final s = land([c, otherCity, inside, outside, far, wall, tower, farFromAll]);
      final t = CityFall.take(s, c.id, 'player');
      for (final b in [outside, far, wall]) {
        expect(t.buildings.firstWhere((x) => x.id == b.id).ownerID, 'ai_player', reason: '${b.type.name} outside the core stays');
      }
      for (final b in [inside, tower, outside, far, wall]) {
        expect(t.map.getTile(b.position).hasBuilding, isTrue, reason: '${b.type.name}: its tile is still built on');
      }
      // The wall is a one-tile enclave of its owner in the land of the taker's city.
      final land5 = Territory.of(t);
      expect(land5.ownerAt(wall.position), 'ai_player');
      expect(land5.ownerAt(pos(0, 5)), 'player');
      expect(t.buildings.length, s.buildings.length, reason: 'nothing is demolished');
      expect(t.buildings.firstWhere((b) => b.id == inside.id).ownerID, 'player');
      expect(t.buildings.firstWhere((b) => b.id == tower.id).ownerID, 'player');
      expect(t.buildings.firstWhere((b) => b.id == farFromAll.id).ownerID, 'ai_player');
      expect(t.buildings.firstWhere((b) => b.id == otherCity.id).ownerID, 'ai_player');
      final rec = t.events.captures.single;
      expect(rec.oldLevel, 10);
      expect(rec.newLevel, 5);
      expect(rec.newRadius, 4);
      expect(rec.gained, 2);
    });

    test('a farm outside the new core keeps what it claims beyond the land of the taker\'s city; the nearer land goes to the city', () {
      final c = city(0, 0, level: 10); // after the fall level 5: its land reaches 7
      final outside = bld(BuildingType.farm, 8, 0);
      final s = land([c, outside]);
      final t = CityFall.take(s, c.id, 'player');
      final holds = Territory.of(t);
      expect(holds.ownerAt(outside.position), 'ai_player');
      expect(holds.ownerAt(pos(9, 0)), 'ai_player'); // its own claim, where the city no longer reaches
      expect(holds.ownerAt(pos(7, 0)), 'player'); // cities come first
    });

    test('the preview says what really happens', () {
      final c = city(0, 0, level: 12);
      final mine = bld(BuildingType.mine, 1, 1);
      final s = land([c, city(28, 28), bld(BuildingType.farm, 7, 0), mine, bld(BuildingType.wall, 0, 5)],
          victim: {ResourceType.wood: 1000, ResourceType.food: 55});
      final p = CityFall.preview(s, c.id, 'player')!;
      final t = CityFall.take(s, c.id, 'player');
      expect(p.newLevel, t.buildings.firstWhere((b) => b.id == c.id).level);
      expect(p.newRadius, CityArea.radiusFor(p.newLevel));
      expect(p.oldRadius, 7);
      expect(t.buildings.length, s.buildings.length);
      expect({for (final b in p.gainedBuildings) b.id}, {mine.id}, reason: 'only the mine lies inside the new core');
      expect({for (final b in t.buildings) if (b.ownerID == 'player') b.id}, {c.id, mine.id}, reason: 'the take does what the preview says');
      expect(t.events.captures.single.gained, p.gainedBuildings.length);
      expect(p.newHealth, t.buildings.firstWhere((b) => b.id == c.id).currentHealth);
      expect(t.events.captures.single.loot, p.loot);
      expect(CityFall.preview(s, 'nope', 'player'), isNull);
    });

    test('the loot is 1/N of every store, N the cities before the capture', () {
      for (final n in [1, 2, 10]) {
        final cities = [for (var i = 0; i < n; i++) city((i % 4) * 14 - 20, (i ~/ 4) * 14 - 20)];
        final s = land(cities, victim: {ResourceType.wood: 1003, ResourceType.stone: 999, ResourceType.iron: 7, ResourceType.food: 0}, taker: {ResourceType.wood: 10});
        final t = CityFall.take(s, cities.first.id, 'player');
        final share = {ResourceType.wood: 1003 ~/ n, ResourceType.stone: 999 ~/ n, ResourceType.iron: 7 ~/ n, ResourceType.food: 0};
        for (final e in share.entries) {
          expect(t.getPlayerResources('ai_player').getAmount(e.key), s.getPlayerResources('ai_player').getAmount(e.key) - e.value, reason: 'n=$n ${e.key}');
          expect(t.getPlayerResources('player').getAmount(e.key), s.getPlayerResources('player').getAmount(e.key) + e.value);
        }
      }
    });

    test('the last city gives everything; the store limit caps the taker', () {
      final c = city(0, 0);
      final s = land([c], victim: {ResourceType.wood: 500, ResourceType.stone: 800}, taker: {ResourceType.wood: Resource.maxAmount - 100, ResourceType.stone: 5});
      final t = CityFall.take(s, c.id, 'player');
      expect(t.getPlayerResources('ai_player').getAmount(ResourceType.wood), 0);
      expect(t.getPlayerResources('ai_player').getAmount(ResourceType.stone), 0);
      expect(t.getPlayerResources('player').getAmount(ResourceType.wood), Resource.maxAmount);
      expect(t.getPlayerResources('player').getAmount(ResourceType.stone), 805);
    });

    test('a capital falls: the victim has no named capital any more, the record is kept in a saved game', () {
      final c = city(0, 0, level: 8), d = city(28, 0);
      var s = land([c, d]).copyWith(capitals: {'ai_player': c.id});
      s = CityFall.take(s, c.id, 'player');
      expect(s.capitals.containsKey('ai_player'), isFalse);
      expect(CityArea.capitalOf(s, 'ai_player'), isNull, reason: 'the other city is only level 1');
      final back = GameState.fromJson(s.toJson());
      expect(back.events.captures, s.events.captures);
      expect(back.buildings.firstWhere((b) => b.id == c.id).level, 4);
    });

    test('the last city falls while a barracks stands outside the new core: it stays, the player has the homeless rounds left', () {
      final c = city(0, 0);
      final barracks = bld(BuildingType.barracks, 10, 0);
      var s = land([c, barracks]).copyWith(turn: 5);
      s = CityFall.take(s, c.id, 'player');
      expect(s.buildings.firstWhere((b) => b.id == barracks.id).ownerID, 'ai_player');
      expect(s.isEliminated('ai_player'), isFalse, reason: 'a barracks is a base');
      final later = s.copyWith(homeless: {'ai_player': 5}, turn: 5 + GameState.homelessLimit);
      expect(later.isEliminated('ai_player'), isTrue, reason: 'without a city he has the homeless rounds to found one');
    });

    test('a save with the old record of demolished buildings still loads', () {
      final c = city(0, 0, level: 6);
      final t = CityFall.take(land([c]), c.id, 'player');
      final json = t.events.captures.single.toJson()
        ..['lost'] = [
          {'type': 'mine', 'level': 1, 'x': 3, 'y': 0},
        ];
      expect(CityCapture.fromJson(json), t.events.captures.single);
    });

    test('the last city of a player falls: he is eliminated once he has nothing else', () {
      final c = city(0, 0);
      var s = land([c]).copyWith(turn: 5);
      s = CityFall.take(s, c.id, 'player');
      expect(s.buildings.where((b) => b.ownerID == 'ai_player'), isEmpty);
      expect(s.isEliminated('ai_player'), isTrue);
      expect(s.buildings.single.ownerID, 'player');
    });
  });

  test('levelAfter halves, rounds down, at least 1', () {
    expect([for (var l = 1; l <= 9; l++) CityFall.levelAfter(l)], [1, 1, 1, 2, 2, 3, 3, 4, 4]);
  });
}
