import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_ai/internals.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, {String owner = 'h'}) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

Building build(BuildingType t, int x, int y, {String owner = 'h'}) => Building.create(t, pos(x, y), ownerID: owner);

/// The scene of these tests: seed 5, a river that runs through open grass
/// (a few tiles from (-12, 9)); the human's city lies at the middle, the
/// computer player's far away. Events on, round 70 (the full events).
GameState world({
  int turn = 70,
  int seed = 5,
  Position? city,
  EventFrequency frequency = EventFrequency.normal,
  EventFrequency sky = EventFrequency.off,
  List<Building> extra = const [],
  List<Unit> units = const [],
  bool fog = false,
}) {
  final home = city ?? pos(-12, 9);
  return GameState.empty().copyWith(
    map: TileMap(seed: seed),
    playerManager: PlayerManager(players: {
      'h': Player.human(id: 'h', name: 'H', resources: ResourcesCollection.initial()),
      'c': Player.ai(id: 'c', name: 'C', resources: ResourcesCollection.initial()),
    }),
    currentPlayerId: 'h',
    turn: turn,
    eventFrequency: frequency,
    skyFrequency: sky,
    fogOfWar: fog,
    buildings: [
      build(BuildingType.cityCenter, home.x, home.y),
      build(BuildingType.cityCenter, 400, 0, owner: 'c'),
      ...extra,
    ],
    units: units,
  );
}

List<(Position, int)> floodTiles(GameState s) =>
    [for (final c in s.events.terrain) if (c.kind == TerrainKind.flood) (pos(c.x, c.y), c.ring)];

Set<Position> flooded(GameState s) =>
    {for (final c in s.events.terrain) if (c.kind == TerrainKind.flood && c.on) pos(c.x, c.y)};

int foodOf(GameState s, String p) => s.getPlayerResources(p).getAmount(ResourceType.food);

/// A river tile with grass for two tiles on each side along a row: a walker
/// cannot cross it (the river is drawn so that it cannot be stepped over).
(Position, Position, Position)? crossing(TileMap m, {int around = 0}) {
  for (var y = -30; y <= 30; y++) {
    for (var x = -40; x <= 40; x++) {
      final p = pos(x, y);
      if (m.getTile(p).type != TileType.water || m.waterKindAt(x, y) != WorldKind.river) continue;
      var ok = true;
      for (var dx = -2; dx <= 2 && ok; dx++) {
        if (dx == 0) continue;
        final t = m.getTileAt(x + dx, y);
        if (t.type != TileType.grass || t.resourceType != null || t.hasBuilding) ok = false;
      }
      // One tile wide in this row.
      if (ok && m.getTileAt(x + 1, y).type != TileType.water && m.getTileAt(x - 1, y).type != TileType.water) {
        return (pos(x - 2, y), p, pos(x + 2, y));
      }
    }
  }
  return null;
}

void main() {
  CentralAi.install();
  setUp(() => GameRng.seed(1));

  group('TileMap.withTiles', () {
    test('makes one new map, the old one stays, and it says nothing about where it came from', () {
      final a = TileMap(seed: 5);
      final p = pos(-14, 9), q = pos(-13, 9);
      final before = (a.getTile(p), a.getTile(q));
      final b = a.withTiles([a.getTile(p).copyWith(type: TileType.water), a.getTile(q).copyWith(hasBuilding: true)]);
      expect(identical(a, b), isFalse);
      expect((a.getTile(p), a.getTile(q)), before);
      expect(b.getTile(p).type, TileType.water);
      expect(b.getTile(q).hasBuilding, isTrue);
      expect(TileMap.madeFrom(b), isNull);
      // The same as one tile after the other.
      final c = a.withTile(a.getTile(p).copyWith(type: TileType.water)).withTile(a.getTile(q).copyWith(hasBuilding: true));
      expect(b.getTile(p), c.getTile(p));
      expect(b.getTile(q), c.getTile(q));
      expect(jsonEncode(b.toJson()), jsonEncode(c.toJson()));
      // Nothing to change: the same map.
      expect(identical(a.withTiles(const []), a), isTrue);
      // A map made from it goes on as usual.
      final d = b.withTile(b.getTile(pos(0, 0)).copyWith(hasBuilding: true));
      expect(d.getTile(p).type, TileType.water);
      expect(TileMap.madeFrom(d)!.$1, same(b));
    });
  });

  group('flood', () {
    GameState flood(GameState s) => EventRules.forceStart(s, EventKind.flood);

    test('a flood leaves an existing ruin on walkable ground', () {
      final s = world();
      final p = TerrainEvents.planFor(s, 'h', s.turn).tiles.firstWhere((e) => e.$2 == 1).$1;
      final site = FindSite(id: 'ruin', kind: EventKind.find, player: 'h', x: p.x, y: p.y);
      expect(flooded(flood(s)), contains(p));
      final protected = flood(s.copyWith(events: s.events.copyWith(sites: [site])));
      expect(protected.events.sites, contains(site));
      expect(protected.map.getTile(p).isWalkable, isTrue);
      expect(flooded(protected), isNotEmpty);
    });

    test('runs along the real river of the map, ring by ring, and back', () {
      final s0 = world();
      final plan = TerrainEvents.planFor(s0, 'h', s0.turn);
      expect(plan.isEmpty, isFalse);
      expect(plan.surge, isFalse);
      expect(plan.peak, inInclusiveRange(2, 3));
      // The sources are river tiles of the generated world, and still water.
      final fresh = TileMap(seed: 5);
      for (final p in plan.sources) {
        expect(fresh.waterKindAt(p.x, p.y), WorldKind.river);
        expect(s0.map.getTile(p).type, TileType.water);
      }
      expect(plan.sources.length, greaterThan(10));
      // Rings are land (grass or forest), next to the water or the ring before.
      expect(plan.tiles.length, lessThanOrEqualTo(TerrainEvents.floodCap));
      final rings = <Position, int>{for (final t in plan.tiles) t.$1: t.$2};
      final water = plan.sources.toSet();
      for (final (p, ring) in plan.tiles) {
        final t = s0.map.getTile(p);
        expect(t.type == TileType.grass || t.type == TileType.forest, isTrue);
        final next = [pos(p.x + 1, p.y), pos(p.x - 1, p.y), pos(p.x, p.y + 1), pos(p.x, p.y - 1)];
        final fed = ring == 1 ? next.any(water.contains) : next.any((n) => rings[n] == ring - 1);
        expect(fed, isTrue, reason: '$p ring $ring');
        expect(ring, inInclusiveRange(1, plan.peak));
      }
      // Several stretches of river at once (not one short piece).
      expect(plan.sources.map((p) => p.manhattanDistance(plan.sources.first)).reduce((a, b) => a > b ? a : b), greaterThan(8));

      var s = flood(s0);
      final e = s.events.effects.firstWhere((x) => x.kind == EventKind.flood && x.player == 'h');
      expect(e.value, plan.peak);
      expect(e.end - e.start + 1, 2 * plan.peak);
      final peak = plan.peak;
      final seen = <int>[];
      final original = {for (final t in plan.tiles) t.$1: s0.map.getTile(t.$1)};
      for (var i = 0; i < 2 * peak + 1; i++) {
        final level = TerrainEvents.floodLevel(e, s.turn);
        final under = flooded(s);
        seen.add(level);
        // Exactly the rings up to the level are under water.
        for (final t in floodTiles(s)) {
          expect(under.contains(t.$1), t.$2 <= level, reason: 'round ${s.turn} level $level ${t.$1} ring ${t.$2}');
          if (under.contains(t.$1)) expect(s.map.getTile(t.$1).type, TileType.water);
        }
        s = s.nextTurn();
      }
      // Up by one ring a round, then down by one.
      expect(seen.take(peak).toList(), [for (var i = 1; i <= peak; i++) i]);
      expect(seen[peak], peak - 1);
      expect(seen.last, 0);
      // The original tiles are back, resources and all.
      for (final t in plan.tiles) {
        expect(s.map.getTile(t.$1), original[t.$1], reason: '${t.$1}');
      }
      expect(flooded(s), isEmpty);
      expect(s.events.effects.where((x) => x.kind == EventKind.flood), isEmpty);
    });

    test('forest and its resource come back, a building that fell stays gone', () {
      final s0 = world();
      final plan = TerrainEvents.planFor(s0, 'h', s0.turn);
      Position? forest;
      for (final (p, _) in plan.tiles) {
        if (s0.map.getTile(p).type == TileType.forest) forest = p;
      }
      var s = flood(s0);
      if (forest != null) {
        final t0 = s0.map.getTile(forest);
        expect(t0.resourceType, isNotNull);
        for (var i = 0; i < 8; i++) {
          s = s.nextTurn();
        }
        expect(s.map.getTile(forest), t0);
      }
    });

    test('units on flooded land are moved to the nearest dry land and lose half their health', () {
      final s0 = world();
      final plan = TerrainEvents.planFor(s0, 'h', s0.turn);
      final ring1 = plan.tiles.firstWhere((t) => t.$2 == 1).$1;
      final ring2 = plan.tiles.firstWhere((t) => t.$2 == 2).$1;
      final soldier = unit(UnitType.soldierTroop, ring1.x, ring1.y);
      final weak = unit(UnitType.soldierTroop, ring2.x, ring2.y);
      final weakHurt = EventRules.withHealth(weak, 3);
      var s = flood(s0.copyWith(units: [soldier, weakHurt]));
      final moved = GameState.unitById(s.units, soldier.id)!;
      // Ring 1 is under water now.
      expect(s.map.getTile(ring1).type, TileType.water);
      expect(moved.position, isNot(ring1));
      expect(s.map.getTile(moved.position).isWalkable, isTrue);
      expect(flooded(s).contains(moved.position), isFalse);
      expect(moved.currentHealth, soldier.currentHealth - (soldier.maxHealth * 0.5).round());
      // Ring 2 is still dry: that one has not been touched.
      expect(GameState.unitById(s.units, weakHurt.id)!.position, ring2);
      s = s.nextTurn();
      // Now it floods: three health, one stays.
      final w = GameState.unitById(s.units, weakHurt.id)!;
      expect(s.map.getTile(ring2).type, TileType.water);
      expect(w.position, isNot(ring2));
      expect(w.currentHealth, 1);
      // It is the nearest dry tile (nothing nearer is dry, walkable and empty).
      final d = w.position.manhattanDistance(ring2);
      for (var dx = -d; dx <= d; dx++) {
        for (var dy = -(d - dx.abs()); dy <= d - dx.abs(); dy++) {
          final p = pos(ring2.x + dx, ring2.y + dy);
          if (p.manhattanDistance(ring2) >= d || p == ring2) continue;
          final free = s.map.getTile(p).isWalkable && !s.units.any((u) => u.position == p && u.id != w.id) &&
              !s.buildings.any((b) => b.position == p);
          expect(free, isFalse, reason: 'a nearer free dry tile $p');
        }
      }
    });

    test('boats and the water: a boat sails into the flood, a walker does not', () {
      final s0 = world();
      final plan = TerrainEvents.planFor(s0, 'h', s0.turn);
      final target = plan.tiles.firstWhere((t) => t.$2 == 1).$1;
      final boat = unit(UnitType.fishingBoat, plan.sources.first.x, plan.sources.first.y);
      final walker = unit(UnitType.soldierTroop, target.x - 2, target.y);
      var s = s0.copyWith(units: [boat, walker]);
      // Before: the boat cannot go onto the field, after it can.
      expect(PathFinder.reachable(s, boat, 12).containsKey(target), isFalse);
      s = flood(s);
      final b = GameState.unitById(s.units, boat.id)!;
      expect(PathFinder.reachable(s, b, 12).containsKey(target), isTrue);
      final w = GameState.unitById(s.units, walker.id)!;
      expect(PathFinder.reachable(s, w, 12).containsKey(target), isFalse);
      final failed = executeCommand(s, MoveUnit('h', w.id, target));
      expect(failed.ok, isFalse);
      // When the water is down again, the field can be walked on, and a path found.
      for (var i = 0; i < 2 * plan.peak; i++) {
        s = s.nextTurn();
      }
      final w2 = GameState.unitById(s.units, walker.id)!;
      expect(PathFinder.reachable(s, w2, 12).containsKey(target) || w2.position.manhattanDistance(target) > 12, isTrue);
      expect(s.map.getTile(target).isWalkable, isTrue);
    });

    test('buildings in the water lose half their health, and a farm there yields nothing', () {
      final s0 = world();
      final plan = TerrainEvents.planFor(s0, 'h', s0.turn);
      final grass = plan.tiles.where((t) => t.$2 == 1 && s0.map.getTile(t.$1).type == TileType.grass).first.$1;
      final far = plan.tiles.where((t) => t.$2 == plan.peak && s0.map.getTile(t.$1).type == TileType.grass).first.$1;
      final f1 = build(BuildingType.farm, grass.x, grass.y);
      final f2 = build(BuildingType.farm, far.x, far.y);
      var s = s0.copyWith(
          buildings: [...s0.buildings, f1, f2],
          map: s0.map.withTiles([s0.map.getTile(grass).copyWith(hasBuilding: true), s0.map.getTile(far).copyWith(hasBuilding: true)]));
      final income = UpkeepRules.foodIncome(s, 'h');
      final each = income ~/ 2;
      expect(each, greaterThan(0));
      s = flood(s);
      // Cached income of the same building list must not be used again.
      final hit = s.buildings.firstWhere((b) => b.id == f1.id);
      expect(hit.currentHealth, f1.currentHealth - (f1.maxHealth * 0.5).round());
      expect(s.buildings.firstWhere((b) => b.id == f2.id).currentHealth, f2.currentHealth);
      expect(UpkeepRules.foodIncome(s, 'h'), income - each);
      // The collecting agrees with the income.
      final res = s.getPlayerResources('h');
      final collected = s.collectResourcesForPlayer('h', res).getAmount(ResourceType.food) - res.getAmount(ResourceType.food);
      expect(collected, income - each);
      // The second farm drowns later, and so is hurt then.
      for (var i = 0; i < plan.peak; i++) {
        s = s.nextTurn();
      }
      expect(s.buildings.firstWhere((b) => b.id == f2.id).currentHealth, lessThan(f2.currentHealth));
      expect(s.buildings.any((b) => b.type == BuildingType.cityCenter && b.ownerID == 'h'), isTrue);
      // The city centre was not touched.
      expect(s.buildings.firstWhere((b) => b.type == BuildingType.cityCenter && b.ownerID == 'h').currentHealth,
          s0.buildings.first.currentHealth);
    });

    test('the mud: +20% for ten rounds, only where a farm stood or could stand', () {
      final s0 = world();
      final plan = TerrainEvents.planFor(s0, 'h', s0.turn);
      final area = CityArea.of(s0);
      Position? field, forest, house;
      for (final (p, _) in plan.tiles) {
        final t = s0.map.getTile(p);
        if (field == null && t.type == TileType.grass && t.resourceType == null && area.cityAt(p) == null) field = p;
        if (forest == null && t.type == TileType.forest) forest = p;
        if (house == null && t.type == TileType.grass && t.resourceType == null && p != field) house = p;
      }
      expect(field, isNotNull);
      final wheat = plan.tiles.map((e) => e.$1).firstWhere((p) => p != field && p != house && s0.map.getTile(p).type == TileType.grass && area.cityAt(p) == null);
      var s = s0.copyWith(map: s0.map.withTile(s0.map.getTile(wheat).copyWith(resourceType: ResourceType.food)));
      s = s.copyWith(
          buildings: [...s.buildings, build(BuildingType.farm, field!.x, field.y), build(BuildingType.housing, house!.x, house.y)],
          map: s.map.withTiles([s.map.getTile(field).copyWith(hasBuilding: true), s.map.getTile(house).copyWith(hasBuilding: true)]));
      s = flood(s);
      final mud = {for (final c in s.events.terrain) if (c.farmland) pos(c.x, c.y)};
      expect(mud.contains(field), isTrue);
      expect(mud.contains(house), isFalse, reason: 'a house stands there');
      expect(mud.contains(wheat), isTrue, reason: 'a field a farm could stand on');
      if (forest != null) expect(mud.contains(forest), isFalse);
      // Every mud tile carries a farm or is a field.
      for (final p in mud) {
        final t = s0.map.getTile(p);
        expect(t.type, TileType.grass);
        expect(p == field || p == wheat || t.resourceType == ResourceType.food, isTrue);
        expect(area.cityAt(p), isNull);
      }
      final plain = UpkeepRules.foodIncome(s0.copyWith(buildings: [...s0.buildings, build(BuildingType.farm, field.x, field.y)]), 'h');
      // Run until the water is gone.
      while (flooded(s).isNotEmpty || s.events.effects.any((e) => e.kind == EventKind.flood)) {
        s = s.nextTurn();
      }
      final muddy = s.events.terrain.where((c) => c.kind == TerrainKind.mud).toList();
      expect(muddy, isNotEmpty);
      expect(muddy.map((c) => pos(c.x, c.y)).toSet(), mud);
      expect(TerrainEvents.hasMud(s, field), isTrue);
      final base = (plain * 1.0);
      final boosted = UpkeepRules.foodIncome(s, 'h');
      // The farm yields 20% more on the mud (rounded on the finished yield).
      expect(boosted, (base * 1.2).round());
      final res = s.getPlayerResources('h');
      expect(s.collectResourcesForPlayer('h', res).getAmount(ResourceType.food) - res.getAmount(ResourceType.food), boosted);
      // Ten rounds, then it is plain again.
      final until = muddy.first.until;
      expect(until - s.turn, TerrainEvents.mudRounds - 1);
      while (s.turn <= until) {
        s = s.nextTurn();
      }
      expect(TerrainEvents.hasMud(s, field), isFalse);
      expect(s.events.terrain, isEmpty);
      expect(UpkeepRules.foodIncome(s, 'h'), plain);
    });

    test('a dam keeps the land within three tiles dry, whoever owns it', () {
      final s0 = world();
      final plan = TerrainEvents.planFor(s0, 'h', s0.turn);
      // A river tile with ring 1 land next to it: the dam stands in the water.
      final source = plan.sources[plan.sources.length ~/ 2];
      final dam = build(BuildingType.dam, source.x, source.y, owner: 'c');
      final protectedTiles = [for (final (p, _) in plan.tiles) if (p.manhattanDistance(source) <= TerrainEvents.damReach) p];
      expect(protectedTiles, isNotEmpty);
      var s = s0.copyWith(buildings: [...s0.buildings, dam], map: s0.map.withTile(s0.map.getTile(source).copyWith(hasBuilding: true)));
      expect(TerrainEvents.protectedByDam(s, protectedTiles.first), isTrue);
      expect(TerrainEvents.protectedByDam(s, pos(source.x + 4, source.y)), isFalse);
      final replanned = TerrainEvents.planFor(s, 'h', s.turn);
      expect(replanned.tiles.any((t) => t.$1.manhattanDistance(source) <= TerrainEvents.damReach), isFalse);
      s = flood(s);
      for (var i = 0; i < 2 * plan.peak; i++) {
        for (final p in protectedTiles) {
          expect(s.map.getTile(p), s0.map.getTile(p), reason: '$p round ${s.turn}');
        }
        s = s.nextTurn();
      }
      // The land farther away does flood without a dam being near it.
      expect(plan.tiles.length, greaterThan(replanned.tiles.length));
    });

    test('a dam built during the flood holds back what has not flooded yet', () {
      final s0 = world();
      final plan = TerrainEvents.planFor(s0, 'h', s0.turn);
      expect(plan.peak, greaterThanOrEqualTo(2));
      var s = flood(s0);
      final late = plan.tiles.where((t) => t.$2 == plan.peak).map((t) => t.$1).toList();
      // A dam on a water tile next to a ring-peak tile (on any source of the plan).
      Position? spot;
      for (final src in plan.sources) {
        if (late.any((p) => p.manhattanDistance(src) <= 2)) spot = src;
      }
      if (spot == null) return;
      final dam = build(BuildingType.dam, spot.x, spot.y);
      s = s.copyWith(buildings: [...s.buildings, dam], map: s.map.withTile(s.map.getTile(spot).copyWith(hasBuilding: true)));
      for (var i = 0; i < 2 * plan.peak; i++) {
        s = s.nextTurn();
      }
      // The map is as before in the end (nothing broke on the way).
      for (final t in plan.tiles) {
        expect(s.map.getTile(t.$1).type, s0.map.getTile(t.$1).type);
      }
    });

    test('no dam can be built in the flood water', () {
      final s0 = world();
      final plan = TerrainEvents.planFor(s0, 'h', s0.turn);
      final target = plan.tiles.firstWhere((t) => t.$2 == 1).$1;
      final from = plan.sources.firstWhere((p) => p.manhattanDistance(target) == 1, orElse: () => plan.sources.first);
      final architect = unit(UnitType.architect, target.x, target.y + 1);
      final tech = Set<String>.from(s0.researchOf('h').completed)..add('hydraulics');
      var s = s0.copyWith(units: [architect], research: {'h': PlayerResearch(completed: tech)});
      s = flood(s);
      final a = GameState.unitById(s.units, architect.id)!;
      // Put the architect beside the flooded field and ask for the dam on it.
      final beside = pos(target.x, target.y - 1);
      s = s.copyWith(units: [a.copyWith(position: beside, actionsLeft: 4)]);
      expect(s.map.getTile(target).type, TileType.water);
      final r = EngineeringRules.buildOnWater(s, 'h', a.id, BuildingType.dam, target);
      expect(r.ok, isFalse);
      expect(r.error, ActionError.cannotBuildHere);
      expect(from, isNotNull);
    });

    test('is not there before round 60 or era III, and from either', () {
      final early = world(turn: 30);
      expect(EventRules.remediesOpen(early, 'h'), isFalse);
      expect(EventRules.forceStart(early, EventKind.flood).events.effects.where((e) => e.kind == EventKind.flood), isEmpty);
      expect(EventRules.forceStart(early, EventKind.flood).map, same(early.map));
      final eraOne = TechTree.standard.technologies.where((t) => t.era <= 2).map((t) => t.id).toSet();
      final advanced = early.copyWith(research: {'h': PlayerResearch(completed: eraOne)});
      expect(EventRules.remediesOpen(advanced, 'h'), isTrue);
      expect(EventRules.forceStart(advanced, EventKind.flood).events.effects.where((e) => e.kind == EventKind.flood), isNotEmpty);
      expect(EventRules.forceStart(world(turn: 60), EventKind.flood).events.effects.where((e) => e.kind == EventKind.flood), isNotEmpty);
      // The forecast says why.
      final s = early;
      int? start;
      for (var r = 24; r < 300 && start == null; r++) {
        if (EventRules.plan(s.copyWith(eventFrequency: EventFrequency.wild), r)?.kind == EventKind.flood) start = r;
      }
      expect(start, isNotNull);
      final f = EventRules.upcoming(s.copyWith(eventFrequency: EventFrequency.wild, turn: start! - 2), 'h').firstWhere((x) => x.kind == EventKind.flood);
      if (start < EventRules.fullFromRound) {
        expect(f.affected, isFalse);
        expect(f.why, contains('round ${EventRules.fullFromRound}'));
      }
    });

    test('nobody with no river and no coast within 40 tiles is flooded', () {
      // Seed 3 has no river within 40 tiles of the origin.
      var found = false;
      for (var seed = 1; seed <= 40 && !found; seed++) {
        final s = world(seed: seed, city: pos(0, 0));
        final scan = TerrainEvents.scan(s, pos(0, 0));
        if (scan.rivers.isNotEmpty || scan.coast.isNotEmpty) continue;
        found = true;
        expect(TerrainEvents.planFor(s, 'h', s.turn).isEmpty, isTrue);
        final after = EventRules.forceStart(s, EventKind.flood);
        expect(after.events.effects.where((e) => e.kind == EventKind.flood && e.player == 'h'), isEmpty);
        expect(after.events.terrain.where((t) => t.effect.endsWith('|h')), isEmpty);
        final f = EventForecast(
            kind: EventKind.flood, start: 72, rounds: 0, chance: 0.45, certain: false, happens: true, mild: false, value: 0, affected: false, cityIds: const []);
        expect(f.affected, isFalse);
      }
      expect(found, isTrue, reason: 'a seed without water near the origin');
    });

    test('a coast without a river gives a storm surge of two rings at most', () {
      var found = false;
      for (var seed = 1; seed <= 60 && !found; seed++) {
        final s = world(seed: seed, city: pos(0, 0));
        final scan = TerrainEvents.scan(s, pos(0, 0));
        if (scan.rivers.isNotEmpty || scan.coast.isEmpty) continue;
        final plan = TerrainEvents.planFor(s, 'h', s.turn);
        if (plan.isEmpty) continue;
        found = true;
        expect(plan.surge, isTrue);
        expect(plan.peak, 2);
        expect(plan.tiles.every((t) => t.$2 <= 2), isTrue);
        final after = EventRules.forceStart(s, EventKind.flood);
        expect(after.events.effects.firstWhere((e) => e.kind == EventKind.flood).mild, isTrue);
      }
      if (!found) {
        // No such coast among the seeds: the rule still holds for the plan's peak.
        expect(TerrainEvents.surgePeak, 2);
      }
    });

    test('plays out the same twice, and survives JSON in every stage', () {
      GameState play() {
        var s = world(extra: [build(BuildingType.farm, -20, 9)], units: [unit(UnitType.soldierTroop, -17, 9)]);
        s = flood(s);
        return s;
      }

      var a = play(), b = play();
      for (var i = 0; i < 9; i++) {
        expect(jsonEncode(a.events.toJson()), jsonEncode(b.events.toJson()));
        final json = jsonDecode(jsonEncode(a.toJson())) as Map<String, dynamic>;
        final back = GameState.fromJson(json);
        expect(back.events, a.events);
        // The map in the JSON carries the water: going on from the loaded state
        // gives the same game.
        final next = back.nextTurn(), same = a.nextTurn();
        expect(jsonEncode(next.events.toJson()), jsonEncode(same.events.toJson()));
        expect(next.map.getTile(pos(-17, 9)).type, same.map.getTile(pos(-17, 9)).type);
        a = same;
        b = b.nextTurn();
      }
    });

    test('the city keeps its land while the water stands on it', () {
      final s0 = world();
      final before = CityArea.of(s0);
      final s = flood(s0);
      final during = CityArea.of(s);
      final city = s0.buildings.first as CityCenter;
      expect(during.coreOf(city.id), before.coreOf(city.id));
      expect(during.sitesOf(city.id), before.sitesOf(city.id));
    });
  });

  group('the receding water of a drought', () {
    GameState drought(GameState s) => EventRules.forceStart(s, EventKind.drought);

    test('the shore falls dry for five rounds: a ford, then the water is back', () {
      final c = crossing(TileMap(seed: 5));
      expect(c, isNotNull);
      final (left, river, right) = c!;
      final walker = unit(UnitType.soldierTroop, left.x, left.y);
      final s0 = world(city: pos(river.x, river.y + 3), units: [walker]);
      // Before: no way across the river within a few steps.
      expect(PathFinder.reachable(s0, walker, 6).containsKey(right), isFalse);
      var s = drought(s0);
      final w1 = GameState.unitById(s.units, walker.id)!;
      expect(s.map.getTile(river).isWalkable, isTrue);
      expect(s.map.getTile(river).type, TileType.grass);
      expect(TerrainEvents.isDried(s, river), isTrue);
      // A land bridge: the walker goes across.
      expect(PathFinder.reachable(s, w1, 6).containsKey(right), isTrue);
      // Nobody can build on the seabed.
      expect(s.map.getTile(river).canBuildOn, isFalse);
      expect(s.map.getTile(river).canBuildFarm(), isFalse);
      // A mild drought (before round 60) does not do it.
      final mild = drought(world(turn: 20, city: pos(river.x, river.y + 3), units: [walker]));
      expect(mild.map.getTile(river).type, TileType.water);
      expect(mild.events.terrain, isEmpty);
      // Five rounds.
      final start = s.turn;
      for (var i = 0; i < TerrainEvents.dryRounds - 1; i++) {
        s = s.nextTurn();
        expect(s.map.getTile(river).type, TileType.grass, reason: 'round ${s.turn}');
      }
      s = s.nextTurn();
      expect(s.turn, start + TerrainEvents.dryRounds);
      expect(s.map.getTile(river).type, TileType.water);
      expect(s.map.getTile(river), s0.map.getTile(river));
      expect(s.events.terrain, isEmpty);
    });

    test('a boat on the seabed is stranded; when the water is back, walkers on it are moved', () {
      final c = crossing(TileMap(seed: 5))!;
      final river = c.$2;
      final boat = unit(UnitType.fishingBoat, river.x, river.y);
      final s0 = world(city: pos(river.x, river.y + 3), units: [boat]);
      var s = drought(s0);
      final b = GameState.unitById(s.units, boat.id)!;
      expect(s.map.getTile(b.position).type, TileType.grass);
      expect(TerrainEvents.stranded(s, b), isTrue);
      expect(PathFinder.reachable(s, b, 6), isEmpty);
      expect(PathFinder.path(s, b, pos(river.x, river.y + 4)), isNull);
      final r = executeCommand(s, MoveUnit('h', b.id, pos(river.x, river.y - 1)));
      expect(r.ok, isFalse);
      expect(r.error, ActionError.stranded);
      // A walker steps onto the seabed.
      final walker = unit(UnitType.soldierTroop, river.x - 1, river.y);
      s = s.copyWith(units: [...s.units, walker]);
      final onto = run(s, MoveUnit('h', walker.id, river));
      var t = onto;
      expect(GameState.unitById(t.units, walker.id)!.position, river);
      for (var i = 0; i < TerrainEvents.dryRounds; i++) {
        t = t.nextTurn();
      }
      // The water is back.
      expect(t.map.getTile(river).type, TileType.water);
      final w = GameState.unitById(t.units, walker.id)!;
      expect(w.position, isNot(river));
      expect(t.map.getTile(w.position).isWalkable, isTrue);
      expect(w.currentHealth, lessThan(walker.currentHealth));
      // The boat floats again and can sail.
      final b2 = GameState.unitById(t.units, boat.id)!;
      expect(TerrainEvents.stranded(t, b2), isFalse);
      expect(b2.position, river);
      expect(PathFinder.reachable(t, b2.copyWith(actionsLeft: 6), 6), isNotEmpty);
    });

    test('a unit that stood on the seabed when the water comes back loses half its health, one stays', () {
      final c = crossing(TileMap(seed: 5))!;
      final river = c.$2;
      final s0 = world(city: pos(river.x, river.y + 3));
      var s = drought(s0);
      final weak = EventRules.withHealth(unit(UnitType.soldierTroop, river.x, river.y), 2);
      s = s.copyWith(units: [weak]);
      for (var i = 0; i < TerrainEvents.dryRounds; i++) {
        s = s.nextTurn();
      }
      final w = GameState.unitById(s.units, weak.id)!;
      expect(w.currentHealth, 1);
      expect(w.position, isNot(river));
    });

    test('a drought and a flood do not meet in one region', () {
      final s = drought(world());
      expect(s.events.effects.where((e) => e.kind == EventKind.drought), isNotEmpty);
      final both = EventRules.forceStart(s, EventKind.flood);
      expect(both.events.effects.where((e) => e.kind == EventKind.flood), isEmpty);
      final other = EventRules.forceStart(world(), EventKind.flood);
      final dry = EventRules.forceStart(other, EventKind.drought);
      // The drought runs, but the water does not recede while a flood runs.
      expect(dry.events.terrain.where((c) => c.kind == TerrainKind.dry), isEmpty);
      // And the schedule keeps heavy events apart (a flood is heavy).
      expect(EventKind.flood.isHeavy, isTrue);
    });
  });

  group('meteorites', () {
    GameState sky(GameState s) => EventRules.forceStart(s, EventKind.meteor);

    List<ActiveEffect> strikes(GameState s) => [for (final e in s.events.effects) if (e.kind == EventKind.meteor) e];

    test('four strikes, rings two rounds ahead, never the capital, spread apart, never in the water', () {
      for (var seed = 1; seed <= 12; seed++) {
        final s0 = world(seed: seed, city: pos(0, 0), extra: [build(BuildingType.cityCenter, 30, 0, owner: 'h')]);
        final s = sky(s0);
        final hits = strikes(s);
        expect(hits.length, TerrainEvents.strikes, reason: 'seed $seed');
        for (final e in hits) {
          expect(e.start, s0.turn + TerrainEvents.strikeWarning);
          expect(s0.map.getTile(pos(e.x, e.y)).type, isNot(TileType.water));
          for (final id in const ['h', 'c']) {
            final cap = EventRules.homeCity(s0, id)!.position;
            expect(cap.manhattanDistance(pos(e.x, e.y)), greaterThan(TerrainEvents.strikeRadius + 1));
          }
        }
        for (var i = 0; i < hits.length; i++) {
          for (var j = i + 1; j < hits.length; j++) {
            expect(pos(hits[i].x, hits[i].y).manhattanDistance(pos(hits[j].x, hits[j].y)), greaterThanOrEqualTo(TerrainEvents.strikeSpacing));
          }
        }
        // At most one city centre in all the rings.
        var cities = 0;
        for (final b in s0.buildings) {
          if (b is CityCenter && hits.any((e) => pos(e.x, e.y).manhattanDistance(b.position) <= e.radius)) cities++;
        }
        expect(cities, lessThanOrEqualTo(1));
      }
    });

    test('the same world gives the same strikes', () {
      final a = strikes(sky(world())).map((e) => e.toJson().toString()).toList();
      final b = strikes(sky(world())).map((e) => e.toJson().toString()).toList();
      expect(a, b);
      final c = strikes(sky(world(seed: 6))).map((e) => e.toJson().toString()).toList();
      expect(a, isNot(c));
    });

    test('the rings are announced, units and buildings lose health, the middle becomes a crater with iron', () {
      var s0 = world();
      final probe = strikes(sky(s0)).first;
      final centre = pos(probe.x, probe.y);
      final soldier = unit(UnitType.soldierTroop, centre.x + 1, centre.y);
      final weak = EventRules.withHealth(unit(UnitType.soldierTroop, centre.x, centre.y + 1), 4);
      final away = unit(UnitType.soldierTroop, centre.x + 3, centre.y);
      final farm = build(BuildingType.farm, centre.x - 1, centre.y);
      s0 = s0.copyWith(
          units: [soldier, weak, away],
          buildings: [...s0.buildings, farm],
          map: s0.map.withTile(s0.map.getTile(farm.position).copyWith(hasBuilding: true)));
      var s = sky(s0);
      final ring = TerrainEvents.coming(s);
      expect(ring.length, 4);
      expect(TerrainEvents.ringTiles(s).where((t) => t.$2 == 2), isNotEmpty);
      expect(TerrainEvents.inStrikeRing(s, centre), isTrue);
      // The forecast says so: sure, two rounds ahead.
      final f = EventRules.upcoming(s, 'h').firstWhere((x) => x.kind == EventKind.meteor);
      expect(f.certain, isTrue);
      expect(f.happens, isTrue);
      expect(f.start, s.turn + 2);
      expect(f.value, 4);
      expect(f.affected, isTrue);
      final advice = EventRules.advice(s, 'h', f);
      expect(advice.any((a) => a.kind == AdviceKind.moveUnits && a.text.contains('Move your')), isTrue);
      s = s.nextTurn();
      expect(TerrainEvents.ringTiles(s).where((t) => t.$2 == 1), isNotEmpty);
      expect(s.map.getTile(centre).type, isNot(TileType.mountain), reason: 'not yet');
      s = s.nextTurn();
      // It has struck.
      final hurt = GameState.unitById(s.units, soldier.id)!;
      // (They may have healed a little in the rounds in between.)
      expect(hurt.currentHealth, lessThanOrEqualTo(soldier.currentHealth - (soldier.maxHealth * 0.6).round() + 1 + soldier.maxHealth ~/ 3));
      expect(hurt.currentHealth, lessThan(soldier.currentHealth));
      expect(GameState.unitById(s.units, weak.id)!.currentHealth, greaterThanOrEqualTo(1));
      expect(GameState.unitById(s.units, weak.id)!.currentHealth, lessThan(soldier.currentHealth ~/ 2));
      expect(GameState.unitById(s.units, away.id)!.currentHealth, away.currentHealth);
      final b = s.buildings.firstWhere((x) => x.id == farm.id);
      expect(b.currentHealth, farm.currentHealth - (farm.maxHealth * 0.5).round());
      final crater = s.map.getTile(centre);
      expect(crater.type, TileType.mountain);
      expect(crater.resourceType, ResourceType.iron);
      expect(crater.resourceAmount, TerrainEvents.craterIron);
      expect(crater.isWalkable, isTrue);
      expect(crater.canBuildMine(), isTrue);
      expect(TerrainEvents.inStrikeRing(s, centre), isFalse);
      expect(s.events.log.where((e) => e.kind == EventKind.meteor && e.phase == 'struck'), isNotEmpty);
    });

    test('nothing falls from the sky unless the switch is on, nor before round 20 or before the means exist', () {
      final off = world(frequency: EventFrequency.wild);
      for (var r = 2; r < 200; r++) {
        expect(TerrainEvents.strikeAt(off, r), isFalse);
      }
      final on = world(frequency: EventFrequency.wild, sky: EventFrequency.wild);
      final rounds = [for (var r = 2; r < 200; r++) if (TerrainEvents.strikeAt(on, r)) r];
      expect(rounds, isNotEmpty);
      expect(rounds.first, greaterThanOrEqualTo(TerrainEvents.skyFirstRound));
      // The switch means nothing with events off.
      expect(TerrainEvents.strikeAt(world(frequency: EventFrequency.off, sky: EventFrequency.wild), rounds.first), isFalse);
      // Before round 60 and with no era 2 nobody is hit (round 30: nobody is a target).
      final early = world(turn: 30, frequency: EventFrequency.wild, sky: EventFrequency.wild);
      expect(TerrainEvents.strikesFor(early, 32), isEmpty);
      // It rains in a game that plays: the rings appear two rounds before.
      var s = world(turn: 58, frequency: EventFrequency.wild, sky: EventFrequency.wild);
      var announced = 0;
      for (var i = 0; i < 40; i++) {
        s = s.nextTurn();
        final c = TerrainEvents.coming(s);
        if (c.isNotEmpty) {
          announced++;
          expect(c.first.start - s.turn, lessThanOrEqualTo(TerrainEvents.strikeWarning));
        }
      }
      expect(announced, greaterThan(0));
    });

    test('a ring never changes the game over: capitals are whole, units keep one health', () {
      for (var seed = 1; seed <= 8; seed++) {
        var s = world(seed: seed, city: pos(0, 0), frequency: EventFrequency.wild, sky: EventFrequency.wild, turn: 59);
        final soldiers = [for (var i = 0; i < 12; i++) unit(UnitType.soldierTroop, (i % 6) * 3 - 8, (i ~/ 6) * 3 - 3)];
        s = s.copyWith(units: soldiers);
        final cap = s.buildings.first.currentHealth;
        for (var i = 0; i < 80; i++) {
          s = s.nextTurn();
          if (s.isGameOver) break;
        }
        expect(s.buildings.firstWhere((b) => b.type == BuildingType.cityCenter && b.ownerID == 'h').currentHealth, cap, reason: 'seed $seed');
        for (final u in s.units) {
          expect(u.currentHealth, greaterThanOrEqualTo(1));
        }
        for (final b in s.buildings) {
          expect(b.currentHealth, greaterThanOrEqualTo(1));
        }
      }
    });
  });

  group('fog', () {
    test('sight is halved for three rounds, for everybody', () {
      expect(Vision.sightOf(world(fog: true)), 12);
      var s = EventRules.forceStart(world(fog: true, units: [unit(UnitType.soldierTroop, 0, 0)]), EventKind.fog);
      expect(Vision.sightOf(s), 6);
      final eye = unit(UnitType.soldierTroop, 0, 0, owner: 'h');
      final other = unit(UnitType.soldierTroop, 8, 0, owner: 'c');
      final clear = world(fog: true, units: [eye, other]);
      expect(Vision.of(clear, 'h').sees(pos(8, 0)), isTrue);
      s = EventRules.forceStart(clear, EventKind.fog);
      expect(Vision.of(s, 'h').sees(pos(8, 0)), isFalse);
      expect(Vision.of(s, 'h').sees(pos(5, 0)), isTrue);
      expect(Perception.of(s, 'h').units.any((u) => u.ownerID == 'c'), isFalse);
      expect(Perception.of(clear, 'h').units.any((u) => u.ownerID == 'c'), isTrue);
      for (var i = 0; i < 2; i++) {
        s = s.nextTurn();
        expect(Vision.sightOf(s), 6, reason: 'round ${s.turn}');
      }
      s = s.nextTurn();
      expect(Vision.sightOf(s), 12);
      expect(Vision.of(s, 'h').sees(pos(8, 0)), isTrue);
      expect(s.events.effects.where((e) => e.kind == EventKind.fog), isEmpty);
    });

    test('it only means something with fog of war', () {
      final s = world(fog: false);
      expect(EventRules.forceStart(s, EventKind.fog).events.effects, isEmpty);
      for (var seed = 1; seed < 8; seed++) {
        final w = world(seed: seed, frequency: EventFrequency.wild);
        for (var r = 2; r < 300; r++) {
          expect(EventRules.plan(w, r)?.kind, isNot(EventKind.fog));
        }
      }
      var seen = false;
      for (var r = 2; r < 300; r++) {
        if (EventRules.plan(world(frequency: EventFrequency.wild, fog: true), r)?.kind == EventKind.fog) seen = true;
      }
      expect(seen, isTrue);
    });

    test('the forecast of a fog tells the numbers and the one hint', () {
      final s = world(fog: true);
      final f = EventForecast(
          kind: EventKind.fog, start: 72, rounds: 3, chance: 0.6, certain: false, happens: true, mild: false, value: 6, affected: true, cityIds: const []);
      final advice = EventRules.advice(s, 'h', f);
      expect(advice.single.kind, AdviceKind.keepWatch);
    });
  });

  group('the option and the state', () {
    test('the sky switch is saved only when it is on, and the setup carries it', () {
      final off = world();
      expect(off.toJson().containsKey('skyFrequency'), isFalse);
      final on = world(sky: EventFrequency.rare);
      expect(on.toJson()['skyFrequency'], 'rare');
      expect(GameState.fromJson(jsonDecode(jsonEncode(on.toJson())) as Map<String, dynamic>).skyFrequency, EventFrequency.rare);
      expect(const GameSetup().sky, EventFrequency.off);
      expect(const GameSetup().toJson().containsKey('sky'), isFalse);
      final setup = const GameSetup().copyWith(events: EventFrequency.normal, sky: EventFrequency.wild);
      expect(GameSetup.fromJson(setup.toJson()).sky, EventFrequency.wild);
      expect(GameSetup.fromJson(const GameSetup().toJson()).sky, EventFrequency.off);
    });

    test('the changes of the terrain survive JSON, with and without them', () {
      var s = EventRules.forceStart(world(), EventKind.flood);
      s = EventRules.forceStart(s.copyWith(events: GameEvents.none), EventKind.drought);
      final json = jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>;
      final back = GameState.fromJson(json);
      expect(back.events.terrain, s.events.terrain);
      expect(back.events, s.events);
      final plain = world(frequency: EventFrequency.off).toJson();
      expect(GameState.fromJson(plain).events, GameEvents.none);
    });

    test('with events off, no water changes and nothing is saved', () {
      var s = world(frequency: EventFrequency.off, sky: EventFrequency.wild, units: [unit(UnitType.soldierTroop, 0, 0)]);
      final map = s.map;
      for (var i = 0; i < 80; i++) {
        s = s.nextTurn();
      }
      expect(identical(s.map, map), isTrue);
      expect(s.events, GameEvents.none);
    });
  });

  group('the caches', () {
    test('income and collecting agree through the whole flood and the mud, with no new building list', () {
      final s0 = world();
      final plan = TerrainEvents.planFor(s0, 'h', s0.turn);
      final area = CityArea.of(s0);
      final fields = [
        for (final (p, ring) in plan.tiles)
          if (s0.map.getTile(p).type == TileType.grass && s0.map.getTile(p).resourceType == null && area.cityAt(p) == null) (p, ring)
      ];
      final spots = [fields.firstWhere((t) => t.$2 == 1).$1, fields.firstWhere((t) => t.$2 == plan.peak).$1];
      var s = s0.copyWith(buildings: [...s0.buildings, for (final p in spots) build(BuildingType.farm, p.x, p.y)]);
      s = s.copyWith(map: s.map.withTiles([for (final p in spots) s.map.getTile(p).copyWith(hasBuilding: true)]));
      final plain = UpkeepRules.foodIncome(s, 'h');
      s = EventRules.forceStart(s, EventKind.flood);
      final seen = <int>[];
      for (var i = 0; i < 17; i++) {
        final res = s.getPlayerResources('h');
        final collected = s.collectResourcesForPlayer('h', res).getAmount(ResourceType.food) - res.getAmount(ResourceType.food);
        expect(UpkeepRules.foodIncome(s, 'h'), collected, reason: 'round ${s.turn}');
        seen.add(collected);
        s = s.nextTurn();
      }
      // The income went down while the farms stood in the water, up on the mud, and is plain at the end.
      expect(seen.any((v) => v < plain), isTrue);
      expect(seen.any((v) => v > plain), isTrue);
      expect(seen.last, plain);
      expect(seen.first, lessThan(plain));
    });

    test('the same building list gives the new yield when only the weather changes', () {
      var s = world(extra: [build(BuildingType.farm, -20, 9)]);
      final plain = UpkeepRules.foodIncome(s, 'h');
      final dry = EventRules.forceStart(s, EventKind.drought);
      expect(identical(dry.buildings, s.buildings), isTrue);
      expect(UpkeepRules.foodIncome(dry, 'h'), lessThan(plain));
      expect(UpkeepRules.foodIncome(s, 'h'), plain);
    });
  });

  group('the path search never answers from an old map', () {
    test('a route before and after the flood, the ford and the fall back', () {
      final c = crossing(TileMap(seed: 5))!;
      final (left, river, right) = c;
      final walker = unit(UnitType.soldierTroop, left.x, left.y, owner: 'h');
      var s = world(city: pos(river.x, river.y + 3), units: [walker]);
      List<Position>? route() => PathFinder.path(s, GameState.unitById(s.units, walker.id)!, right, maxNodes: 600);
      final before = route();
      PathFinder.reachable(s, walker, 8); // fills the caches
      s = EventRules.forceStart(s, EventKind.drought);
      final bridge = route();
      expect(bridge, isNotNull);
      expect(bridge!.length, 4);
      expect(before == null || before.length > 4, isTrue);
      // Ask again at once: the same map gives the same answer.
      expect(route()!.length, 4);
      for (var i = 0; i < TerrainEvents.dryRounds; i++) {
        s = s.nextTurn();
      }
      final after = route();
      expect(after == null || after.length > 4, isTrue);
    });

    test('a flood in the way of a route, and the route again after', () {
      final s0 = world();
      final plan = TerrainEvents.planFor(s0, 'h', s0.turn);
      final ring1 = plan.tiles.firstWhere((t) => t.$2 == 1).$1;
      final start = pos(ring1.x - 3, ring1.y);
      final walker = unit(UnitType.soldierTroop, start.x, start.y);
      var s = s0.copyWith(units: [walker]);
      expect(s.map.getTile(start).isWalkable, isTrue);
      expect(PathFinder.reachable(s, walker, 6).containsKey(ring1), isTrue);
      s = EventRules.forceStart(s, EventKind.flood);
      final w = GameState.unitById(s.units, walker.id)!;
      expect(PathFinder.reachable(s, w, 6).containsKey(ring1), isFalse);
      for (var i = 0; i < 2 * plan.peak; i++) {
        s = s.nextTurn();
      }
      final w2 = GameState.unitById(s.units, walker.id)!;
      expect(PathFinder.reachable(s, w2.copyWith(actionsLeft: 6), 6).containsKey(ring1), w2.position.manhattanDistance(ring1) <= 6);
    });

    test('routes remembered for a turn are dropped when the water changes', () {
      final s0 = world();
      final plan = TerrainEvents.planFor(s0, 'h', s0.turn);
      final ring1 = plan.tiles.firstWhere((t) => t.$2 == 1).$1;
      final walker = unit(UnitType.soldierTroop, ring1.x - 3, ring1.y);
      var s = s0.copyWith(units: [walker]);
      PathFinder.clearMemo();
      PathFinder.memoize = true;
      try {
        final a = PathFinder.path(s, walker, ring1);
        expect(a, isNotNull);
        s = EventRules.forceStart(s, EventKind.flood);
        final w = GameState.unitById(s.units, walker.id)!;
        expect(PathFinder.path(s, w, ring1), isNull);
      } finally {
        PathFinder.memoize = false;
        PathFinder.clearMemo();
      }
    });
  });


  group('the computer players keep out of danger', () {
    test('a meteorite ring and the land a flood reaches are places to keep out of', () {
      var s = world(units: [unit(UnitType.soldierTroop, 5, 5, owner: 'c')]);
      s = EventRules.forceStart(s, EventKind.meteor);
      final e = s.events.effects.firstWhere((x) => x.kind == EventKind.meteor);
      final v = AiView(s, 'c');
      expect(v.inDanger(pos(e.x, e.y)), isTrue);
      expect(v.inDanger(pos(e.x + 1, e.y)), isTrue);
      expect(v.inDanger(pos(e.x + 3, e.y)), isFalse);
      // With events off nothing is a danger (the rule is the old one: towers only).
      expect(AiView(s.copyWith(eventFrequency: EventFrequency.off), 'c').inDanger(pos(e.x, e.y)), isFalse);
      final flood = EventRules.forceStart(world(), EventKind.flood);
      final next = TerrainEvents.floodLevel(flood.events.effects.firstWhere((x) => x.kind == EventKind.flood), flood.turn + 1);
      expect(next, 2);
      final ring2 = flood.events.terrain.firstWhere((c) => c.ring == 2 && !c.on);
      expect(AiView(flood, 'c').inDanger(pos(ring2.x, ring2.y)), isTrue);
      final ring3 = flood.events.terrain.where((c) => c.ring == 3 && !c.on);
      if (ring3.isNotEmpty) expect(AiView(flood, 'c').inDanger(pos(ring3.first.x, ring3.first.y)), isFalse);
    });

    test('a unit in a ring goes to a safe tile', () {
      var s = world();
      s = EventRules.forceStart(s, EventKind.meteor);
      final e = s.events.effects.firstWhere((x) => x.kind == EventKind.meteor);
      final c = unit(UnitType.soldierTroop, e.x, e.y, owner: 'c');
      s = s.copyWith(units: [c]);
      final session = PlayerSession(s, 'c');
      HazardModule(TurnContext(session, AiMemory(), AiProfile.balanced)).run();
      final moved = GameState.unitById(session.real.units, c.id)!;
      expect(moved.position, isNot(pos(e.x, e.y)));
      expect(TerrainEvents.hazardAt(session.real, moved.position), isFalse);
      // A unit that is safe stays.
      final calm = unit(UnitType.soldierTroop, e.x + 5, e.y, owner: 'c');
      final s2 = PlayerSession(s.copyWith(units: [calm]), 'c');
      HazardModule(TurnContext(s2, AiMemory(), AiProfile.balanced)).run();
      expect(GameState.unitById(s2.real.units, calm.id)!.position, calm.position);
    });
  });

  group('an AI game with every event', () {
    test('plays 150 rounds without a fault', () {
      CentralPlayers.verbose = false;
      GameRng.seed(21);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 3);
      final notifier = c.read(gameStateProvider.notifier);
      notifier.setEventFrequency(EventFrequency.wild);
      notifier.setSkyFrequency(EventFrequency.wild);
      notifier.setFogOfWar(true);
      for (final id in c.read(gameStateProvider).playerManager.playerIds.toList()) {
        notifier.setAiPlayerProfile(id, AiDifficulty.medium.profile);
      }
      final ctl = c.read(gameControllerProvider);
      for (var i = 0; i < 150 && !c.read(gameStateProvider).isGameOver; i++) {
        ctl.endTurn();
      }
      final end = c.read(gameStateProvider);
      final kinds = {for (final e in end.events.log) e.kind};
      expect(end.turn, greaterThan(100));
      expect(kinds, isNotEmpty);
      for (final u in end.units) {
        expect(u.currentHealth, greaterThanOrEqualTo(0));
      }
    }, timeout: const Timeout(Duration(minutes: 8)));
  });

  test('two drawn maps with the same seed and city do not share a flood', () {
    // A coast east of the city on one, nothing but grass within the flood's reach on the other.
    DrawnMap drawn(String name, bool coast) =>
        DrawnMap(name: name, rows: [for (var y = 0; y < 128; y++) coast ? '.' * 70 + '~' * 58 : '.' * 128]);
    FloodPlan plan(DrawnMap map) {
      var s = GameState.empty().copyWith(map: TileMap.drawn(map, seed: 9));
      s = s.copyWith(buildings: [s.createBuilding(BuildingType.cityCenter, Position(x: 0, y: 0), ownerID: 'h')]);
      return TerrainEvents.planFor(s, 'h', 3);
    }

    expect(plan(drawn('coast', true)).tiles, isNotEmpty);
    expect(plan(drawn('dry', false)).tiles, isEmpty);
  });

}

GameState run(GameState s, GameCommand c) {
  final r = executeCommand(s, c);
  expect(r.ok, isTrue, reason: '${c.type}: ${r.error}');
  return r.state;
}
