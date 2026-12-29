import 'package:game_core/game_core.dart';
import 'package:game_ai/internals.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, {String owner = 'c'}) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

Building build(BuildingType t, int x, int y, {String owner = 'c'}) => Building.create(t, pos(x, y), ownerID: owner);

/// The computer player 'c' with a city by the river of seed 5 at (-12, 9); a
/// human 'h' far away. Events on, round 70 (the full events).
GameState world({
  int turn = 70,
  EventFrequency frequency = EventFrequency.normal,
  List<Building> extra = const [],
  List<Unit> units = const [],
}) {
  return GameState.empty().copyWith(
    map: TileMap(seed: 5),
    playerManager: PlayerManager(players: {
      'c': Player.ai(id: 'c', name: 'C', resources: ResourcesCollection.initial()),
      'h': Player.human(id: 'h', name: 'H', resources: ResourcesCollection.initial()),
    }),
    currentPlayerId: 'c',
    turn: turn,
    eventFrequency: frequency,
    buildings: [
      build(BuildingType.cityCenter, -12, 9),
      build(BuildingType.cityCenter, 400, 0, owner: 'h'),
      ...extra,
    ],
    units: units,
  );
}

/// The round before the first event of [kind] that comes (from round 70 on).
int roundBefore(GameState s, EventKind kind) {
  for (var r = 71; r < 3000; r++) {
    final p = EventRules.plan(s, r);
    if (p != null && p.kind == kind && p.happens) return r - 1;
  }
  throw StateError('no ${kind.name}');
}

GameState withFood(GameState s, String p, int food) {
  final r = s.getPlayerResources(p);
  return s.updatePlayerResources(p, r.subtract(ResourceType.food, r.getAmount(ResourceType.food)).add(ResourceType.food, food));
}

Unit hurt(Unit u, int health) => u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: health));

void main() {
  setUp(() => GameRng.seed(1));
  tearDown(AiExperiment.off.clear);

  test('every answer is played by default; each can be switched off, and none with events off', () {
    var s = world(units: [unit(UnitType.soldierTroop, -12, 10)]);
    s = s.copyWith(turn: roundBefore(s, EventKind.plague));
    expect(EventResponse.wantsMedicine(s, 'c'), isTrue);
    AiExperiment.off.add('evPlague');
    expect(EventResponse.wantsMedicine(s, 'c'), isFalse);
    AiExperiment.off.clear();
    expect(EventResponse.wantsMedicine(s.copyWith(eventFrequency: EventFrequency.off), 'c'), isFalse);
  });

  group('plague', () {
    test('an announced plague puts Medicine first', () {
      var s = world(units: [unit(UnitType.soldierTroop, -12, 10)]);
      expect(EventResponse.wantsMedicine(s, 'c'), EventResponse.coming(s, 'c', EventKind.plague) != null);
      s = s.copyWith(turn: roundBefore(s, EventKind.plague));
      expect(EventResponse.coming(s, 'c', EventKind.plague), isNotNull);
      expect(EventResponse.wantsMedicine(s, 'c'), isTrue);
    });

    test('while it runs the wounded go home to heal; the healthy and those at the enemy stay', () {
      // Land three to five tiles from the city that a soldier can walk from.
      final s0 = world();
      final spots = <Position>[];
      for (var dx = -5; dx <= 5 && spots.length < 3; dx++) {
        for (var dy = -5; dy <= 5 && spots.length < 3; dy++) {
          final p = pos(-12 + dx, 9 + dy);
          final d = dx.abs() + dy.abs();
          if (d < 3 || d > 5 || !s0.map.getTile(p).isWalkable) continue;
          if (spots.any((q) => q.manhattanDistance(p) < 3)) continue;
          spots.add(p);
        }
      }
      expect(spots.length, 3);
      final weak = hurt(unit(UnitType.soldierTroop, spots[0].x, spots[0].y), 20);
      final fit = unit(UnitType.soldierTroop, spots[1].x, spots[1].y);
      final fighting = hurt(unit(UnitType.soldierTroop, spots[2].x, spots[2].y), 20);
      final enemy = unit(UnitType.soldierTroop, spots[2].x + 1, spots[2].y, owner: 'h');
      var s = EventRules.forceStart(world(units: [weak, fit, fighting, enemy]), EventKind.plague);
      expect(EventRules.plagueActive(s, 'c'), isTrue);
      final session = PlayerSession(s, 'c');
      final mem = AiMemory();
      EventResponseModule(TurnContext(session, mem, AiProfile.balanced)).run();
      Position at(Unit u) => GameState.unitById(session.real.units, u.id)!.position;
      final city = pos(-12, 9);
      expect(at(weak).manhattanDistance(city), lessThan(weak.position.manhattanDistance(city)));
      expect(mem.drafted, contains(weak.id));
      expect(at(fit), fit.position);
      expect(at(fighting), fighting.position);

      // Announced: they go already. Without a plague nobody moves.
      final warned = world(units: [weak]);
      final early = PlayerSession(warned.copyWith(turn: roundBefore(warned, EventKind.plague)), 'c');
      EventResponseModule(TurnContext(early, AiMemory(), AiProfile.balanced)).run();
      expect(GameState.unitById(early.real.units, weak.id)!.position, isNot(weak.position));
      final quiet = world(units: [weak]);
      var calmTurn = 71;
      while (EventResponse.coming(quiet.copyWith(turn: calmTurn), 'c', EventKind.plague) != null) {
        calmTurn++;
      }
      final calm = PlayerSession(quiet.copyWith(turn: calmTurn), 'c');
      EventResponseModule(TurnContext(calm, AiMemory(), AiProfile.balanced)).run();
      expect(GameState.unitById(calm.real.units, weak.id)!.position, weak.position);
    });
  });

  group('food', () {
    test('food a drought would spoil becomes soldiers, a little food stays', () {
      var s = withFood(world(), 'c', 3000);
      s = s.copyWith(turn: roundBefore(s, EventKind.drought));
      expect(EventRules.spoilEstimate(s, 'c'), greaterThan(0));
      expect(EventResponse.extraSoldiers(s, 'c'), greaterThan(0));
      expect(EventResponse.spendFood(s, 'c'), isTrue);
      // A little food: nothing worth spending.
      expect(EventResponse.extraSoldiers(withFood(s, 'c', 50), 'c'), 0);
    });

    test('a rich harvest that runs trains one more soldier', () {
      final s = EventRules.forceStart(world(), EventKind.richHarvest);
      expect(EventResponse.extraSoldiers(s, 'c'), 1);
      expect(EventResponse.spendFood(s, 'c'), isFalse);
    });
  });

  group('flood', () {
    test('nothing is built on land an announced flood will cover', () {
      var s = world();
      s = s.copyWith(turn: roundBefore(s, EventKind.flood));
      final f = EventResponse.coming(s, 'c', EventKind.flood);
      expect(f, isNotNull);
      final plan = TerrainEvents.planFor(s, 'c', f!.start);
      expect(plan.tiles, isNotEmpty);
      final wet = plan.tiles.first.$1;
      expect(EventResponse.floodSite(s, 'c', wet), isTrue);
      expect(EventResponse.floodSite(s, 'c', pos(-12, 9)), isFalse);
      AiExperiment.off.add('evFlood');
      expect(EventResponse.floodSite(s, 'c', wet), isFalse);
    });

    test('farms go on the fertile mud first', () {
      final s = EventRules.forceStart(world(), EventKind.flood);
      expect(EventResponse.mudFirst(s, 'c'), isTrue);
      expect(EventResponse.mudFirst(world(), 'c'), isFalse);
    });
  });

  test('a crater is a mountain with the iron of a meteorite', () {
    final crater = Tile(
        position: pos(0, 0), type: TileType.mountain, resourceType: ResourceType.iron, resourceAmount: TerrainEvents.craterIron);
    final ore = Tile(position: pos(0, 0), type: TileType.mountain, resourceType: ResourceType.iron, resourceAmount: 100);
    expect(EventResponse.crater(crater), isTrue);
    expect(EventResponse.crater(ore), isFalse);
    expect(EventResponse.craterFirst(world(), 'c'), isFalse);
    final struck = world().copyWith(
        events: GameEvents.none.copyWith(log: [EventLogEntry(round: 69, kind: EventKind.meteor, player: 'c', phase: 'struck')]));
    expect(EventResponse.craterFirst(struck, 'c'), isTrue);
  });

  test('an enemy that events have just hurt is attacked sooner', () {
    GameState logged(List<EventLogEntry> log) => world().copyWith(events: GameEvents.none.copyWith(log: log));
    final theirs = EventLogEntry(round: 68, kind: EventKind.flood, player: 'h', phase: 'hit', amount: 6);
    expect(EventResponse.aggression(logged([theirs]), 'c', ['h']), greaterThan(0));
    // Hurt as badly ourselves: no window.
    final mine = EventLogEntry(round: 68, kind: EventKind.plague, player: 'c', phase: 'started', amount: 6);
    expect(EventResponse.aggression(logged([theirs, mine]), 'c', ['h']), 0);
    // Long ago: no window either.
    final old = EventLogEntry(round: 50, kind: EventKind.flood, player: 'h', phase: 'hit', amount: 6);
    expect(EventResponse.aggression(logged([old]), 'c', ['h']), 0);
  });

  test('the bearer of an enemy sword is the first target', () {
    final bearer = unit(UnitType.commander, 5, 5, owner: 'h');
    final other = unit(UnitType.commander, 6, 5, owner: 'h');
    final soldier = unit(UnitType.soldierTroop, 7, 5, owner: 'h');
    final sword = FindSite(id: 'sw', kind: EventKind.sword, player: 'h', x: 5, y: 5, carrier: bearer.id, until: 90);
    final s = world(units: [bearer, other, soldier]).copyWith(events: GameEvents.none.copyWith(sites: [sword]));
    expect(EventResponse.targetBonus(s, 'c', bearer), greaterThan(0));
    expect(EventResponse.targetBonus(s, 'c', other), 0);
    expect(EventResponse.targetBonus(s, 'c', soldier), 0);
    // Its time is over: no sword any more.
    expect(EventResponse.targetBonus(s.copyWith(turn: 91), 'c', bearer), 0);
    AiExperiment.off.add('evSword');
    expect(EventResponse.targetBonus(s, 'c', bearer), 0);
  });

  group('ruins', () {
    // A walkable tile a few tiles from the city, and a ruin farther on.
    Position walkable(GameState s, int dx) {
      for (var dy = 0; dy < 10; dy++) {
        final p = pos(-12 + dx, 9 + dy);
        if (s.map.getTile(p).isWalkable) return p;
      }
      throw StateError('no land');
    }

    test('a fighter goes for a ruin once it has been seen, not before', () {
      final s0 = world();
      final at = walkable(s0, 2);
      final ruinAt = walkable(s0, 9);
      final fighter = unit(UnitType.soldierTroop, at.x, at.y);
      FindSite ruin(bool seen) => FindSite(id: 'r', kind: EventKind.find, player: 'c', x: ruinAt.x, y: ruinAt.y, seen: seen);
      final unseen = world(units: [fighter]).copyWith(events: GameEvents.none.copyWith(sites: [ruin(false)]));
      // In sight of the fighter it counts as seen as well: put it out of sight for this one.
      if (EventRules.visibleSites(unseen, 'c').isEmpty) {
        final session = PlayerSession(unseen, 'c');
        EventResponseModule(TurnContext(session, AiMemory(), AiProfile.balanced)).run();
        expect(GameState.unitById(session.real.units, fighter.id)!.position, fighter.position);
      }
      final seen = world(units: [fighter]).copyWith(events: GameEvents.none.copyWith(sites: [ruin(true)]));
      final session = PlayerSession(seen, 'c');
      final mem = AiMemory();
      EventResponseModule(TurnContext(session, mem, AiProfile.balanced)).run();
      final now = GameState.unitById(session.real.units, fighter.id)?.position;
      // It went (or took the ruin on the way, which ends the site).
      expect(now == null || now.manhattanDistance(ruinAt) < fighter.position.manhattanDistance(ruinAt), isTrue);
      expect(mem.drafted, contains(fighter.id));
    });
  });

  group('dams', () {
    test('a flood threat puts Hydraulics first; an architect builds a dam where it keeps most buildings dry', () {
      // Farms on the land the river floods.
      final s0 = world();
      final plan = TerrainEvents.planFor(s0, 'c', s0.turn);
      final ring1 = [for (final (p, ring) in plan.tiles) if (ring == 1) p];
      final farms = <Building>[];
      for (final p in ring1) {
        if (farms.length >= 4) break;
        if (farms.any((f) => f.position.manhattanDistance(p) > 4)) continue;
        farms.add(build(BuildingType.farm, p.x, p.y));
      }
      expect(farms.length, greaterThanOrEqualTo(EventResponse.damWorth));
      final struck = GameEvents.none.copyWith(log: [EventLogEntry(round: 60, kind: EventKind.flood, player: 'c', phase: 'started')]);
      var s = world(extra: farms).copyWith(events: struck);
      expect(EventResponse.wantsHydraulics(s, 'c'), isTrue);
      expect(EventResponse.damSite(s, 'c'), isNull, reason: 'no Hydraulics yet');
      s = s.copyWith(research: {'c': const PlayerResearch(completed: {'hydraulics'})});
      final rich = s.getPlayerResources('c').add(ResourceType.wood, 1000).add(ResourceType.stone, 1000);
      s = s.updatePlayerResources('c', rich);
      final site = EventResponse.damSite(s, 'c');
      expect(site, isNotNull);
      expect(s.map.getTile(site!).type, TileType.water);
      final kept = farms.where((f) => f.position.manhattanDistance(site) <= TerrainEvents.damReach).length;
      expect(kept, greaterThanOrEqualTo(EventResponse.damWorth));
      expect(EventResponseModule.wantsArchitect(s, 'c'), isTrue);

      // Before reaching the shore the architect must actually walk. Pick
      // an approach with a clear three-tile straight path to the water.
      for (final stride in [1, 2]) {
        final direction = const [(1, 0), (-1, 0), (0, 1), (0, -1)].firstWhere((d) =>
            [1, 2, 3, 4].every((r) => s.map.getTile(pos(site.x + r * d.$1, site.y + r * d.$2)).isWalkable));
        Position away(int n) => pos(site.x + n * direction.$1, site.y + n * direction.$2);
        final builder = unit(UnitType.architect, away(4).x, away(4).y).copyWith(actionsLeft: 1);
        final approach = PlayerSession(s.copyWith(units: [builder], research: {
          'c': PlayerResearch(completed: {'hydraulics', if (stride == 2) 'exoskeletons'}),
        }), 'c');
        EventResponseModule(TurnContext(approach, AiMemory(), AiProfile.balanced)).run();
        // With the double step the last tiles are own land, which goes twice as far again.
        expect(approach.real.units.single.position, away(stride == 1 ? 3 : 1));
      }

      // An architect on the shore beside it builds the dam.
      Position? shore;
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final p = pos(site.x + dx, site.y + dy);
        if (s.map.getTile(p).isWalkable) shore = p;
      }
      expect(shore, isNotNull);
      final architect = unit(UnitType.architect, shore!.x, shore.y);
      final session = PlayerSession(s.copyWith(units: [architect]), 'c');
      EventResponseModule(TurnContext(session, AiMemory(), AiProfile.balanced)).run();
      expect(session.real.buildings.any((b) => b.type == BuildingType.dam && b.position == site), isTrue);
      // Now they are dry: no second dam for them.
      expect(EventResponse.damSite(session.real, 'c'), isNot(site));
      // Without a flood threat no dam.
      expect(EventResponse.damSite(s.copyWith(events: GameEvents.none, turn: 71), 'c') == null ||
          EventResponse.coming(s.copyWith(events: GameEvents.none, turn: 71), 'c', EventKind.flood) != null, isTrue);
    });
  });
}
