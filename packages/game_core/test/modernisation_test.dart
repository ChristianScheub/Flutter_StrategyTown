import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/map_scan.dart';
import 'package:test/test.dart';

const me = 'player';
const other = 'ai_player';
const exoskeletons = PlayerResearch(completed: {'exoskeletons'});

Position at(int x, [int y = 0]) => Position(x: x, y: y);

Unit unit(UnitType type, {int x = 0, String owner = me}) =>
    UnitFactory.createUnit(type, at(x), ownerID: owner);

GameState field({
  List<Unit> units = const [],
  List<Building> buildings = const [],
  Map<String, PlayerResearch> research = const {},
}) {
  final state = GameState.empty().withEveryoneAtWar();
  var map = state.map;
  for (var x = -20; x <= 20; x++) {
    for (var y = -20; y <= 20; y++) {
      map = map.withTile(Tile(position: at(x, y), type: TileType.grass));
    }
  }
  return state.copyWith(
    map: map,
    units: units,
    buildings: buildings,
    research: research,
    currentPlayerId: me,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
  );
}

void main() {
  setUp(() => GameRng.seed(1));

  for (final memoize in [false, true]) {
    test(
        'stride costs and cache after learning and forgetting, memoize=$memoize',
        () {
      final original = PathFinder.memoize;
      PathFinder.memoize = memoize;
      addTearDown(() => PathFinder.memoize = original);
      final soldier = unit(UnitType.soldierTroop).copyWith(actionsLeft: 2);
      final before = field(units: [soldier]);
      final after = before.copyWith(research: {me: exoskeletons});
      final forgotten = ResearchRules.advance(after);
      expect(forgotten.researchOf(me).completed, isEmpty);
      expect(PathFinder.reachable(before, soldier, 2)[at(3)], isNull);
      final reach = PathFinder.reachable(after, soldier, 2);
      expect(reach[at(2)], 1);
      expect(reach[at(3)], 2);
      expect(reach[at(4)], 2);
      expect(reach[at(5)], isNull);
      expect(PathFinder.reachableSteps(after, soldier, 4)[at(4)], 4);
      expect(PathFinder.reachable(forgotten, soldier, 2)[at(3)], isNull);
      expect(
          MovementRules.moveUnit(after, me, soldier.id, at(3))
              .state
              .units
              .single
              .actionsLeft,
          0);
      expect(
          MovementRules.moveUnit(after, me, soldier.id, at(4))
              .state
              .units
              .single
              .position,
          at(4));
    });
  }

  test('workers and fighters walk twice as far while preserving the work pool',
      () {
    for (final type in [
      UnitType.settler,
      UnitType.farmer,
      UnitType.architect,
      UnitType.soldierTroop
    ]) {
      final walker = unit(type).copyWith(actionsLeft: 3);
      final before = field(units: [walker]);
      final after = before.copyWith(research: {me: exoskeletons});
      expect(MapScan(before).stepToward(walker, at(12)), at(3));
      expect(MapScan(after).stepToward(walker, at(12)), at(6));
      expect(MapScan(after).stepToward(walker, at(12), reserve: 1), at(4));
      final move = MovementRules.moveUnit(after, me, walker.id, at(4));
      expect(move.ok, isTrue, reason: type.name);
      expect(move.state.units.single.actionsLeft, 1);
      expect(move.state.units.single.maxActions, walker.maxActions);
    }
    final learned = field(research: {me: exoskeletons});
    for (final type in [
      UnitType.warship,
      UnitType.fighter,
      UnitType.cruiseMissile
    ]) {
      expect(MovementRules.strideOf(learned, unit(type)), 1, reason: type.name);
    }
  });

  test(
      'reach grows within the bounded diamond and the search window fits the roster',
      () {
    final tank = unit(UnitType.lightTank);
    final before = field(units: [tank]);
    final after = before.copyWith(research: {me: exoskeletons});
    final original = PathFinder.measure;
    PathFinder.measure = true;
    addTearDown(() => PathFinder.measure = original);
    final start = PathFinder.reachNodes;
    PathFinder.reachable(before, tank, 9);
    final ordinary = PathFinder.reachNodes - start;
    final reach = PathFinder.reachable(after, tank, 9);
    final modern = PathFinder.reachNodes - start - ordinary;
    expect(ordinary, 181);
    expect(modern, 685);
    expect(reach[at(18)], 9);
    expect(modern, lessThanOrEqualTo(4.5 * ordinary));
    expect(
        UnitType.values
            .where((type) => UnitSpecs.of(type).domain == UnitDomain.land)
            .every((type) =>
                UnitSpecs.of(type).actions * 12 <= PathFinder.maxReachSteps),
        isTrue);
  });

  test(
      'a stride-2 light tank raids a library in one move when the tile is clear',
      () {
    final tank = unit(UnitType.lightTank);
    final library =
        Building.create(BuildingType.library, at(16), ownerID: other);
    final before = field(units: [tank], buildings: [library]);
    final after = before.copyWith(research: {me: exoskeletons});
    expect(MovementRules.moveUnit(before, me, tank.id, library.position).error,
        ActionError.outOfRange);
    final raid = MovementRules.moveUnit(after, me, tank.id, library.position);
    expect(raid.ok, isTrue);
    expect(raid.state.buildings.single.ownerID, me);
    expect(raid.state.units.single.actionsLeft, 1);
    final defender = unit(UnitType.soldierTroop, owner: other, x: 16);
    final guarded = after.copyWith(units: [tank, defender]);
    expect(MovementRules.moveUnit(guarded, me, tank.id, library.position).error,
        ActionError.occupied);
  });

  test('a hidden infiltrator still stops a stride-2 move on the third tile',
      () {
    final soldier = unit(UnitType.soldierTroop).copyWith(actionsLeft: 2);
    final infiltrator = unit(UnitType.specialForces, owner: other, x: 3);
    final state =
        field(units: [soldier, infiltrator], research: {me: exoskeletons});
    expect(StealthRules.concealedFrom(state, {me}), contains(infiltrator.id));
    final moved = MovementRules.moveUnit(state, me, soldier.id, at(4));
    expect(moved.ok, isTrue);
    final stopped = GameState.unitById(moved.state.units, soldier.id)!;
    expect(stopped.position, at(2));
    expect(stopped.actionsLeft, 0);
  });

  test(
      'the SAM launcher requires its technology and needs a detector to engage stealth',
      () {
    final sam = unit(UnitType.samLauncher);
    final stealth = unit(UnitType.stealthBomber, owner: other, x: 6);
    final radar = unit(UnitType.mobileRadar).copyWith(position: at(4));
    final state = field(units: [sam, stealth]);
    expect(ResearchRules.canTrain(state, me, UnitType.samLauncher), isFalse);
    final learned = state.copyWith(research: {
      me: const PlayerResearch(completed: {'integrated_air_defence'})
    });
    expect(ResearchRules.canTrain(learned, me, UnitType.samLauncher), isTrue);
    expect(sam.combatCapability!.attackRange, 6);
    expect(CounterTable.matchup(sam.spec, stealth.spec), 2.5);
    expect(CombatRules.canAttack(learned, sam, stealth.position), isFalse);
    expect(
        CombatRules.canAttack(learned.copyWith(units: [sam, stealth, radar]),
            sam, stealth.position),
        isTrue);
  });

  test(
      'a mature city can build one technology-gated space centre with an architect',
      () {
    final city = CityCenter.create(at(0), ownerID: me).copyWith(level: 5);
    final first = unit(UnitType.architect, x: 1);
    final second = unit(UnitType.architect, x: 2);
    var state = field(buildings: [city], units: [first, second]);
    final resources = state.getPlayerResources(me);
    state = state.updatePlayerResources(
        me,
        resources.addMultiple({
          for (final type in ResourceType.values) type: 10000,
        }));
    expect(
        BuildRules.buildWithUnit(state, me, first.id, BuildingType.spaceCentre)
            .ok,
        isFalse);
    state = state.copyWith(research: {
      me: const PlayerResearch(completed: {'space_programme'})
    });
    final built =
        BuildRules.buildWithUnit(state, me, first.id, BuildingType.spaceCentre);
    expect(built.ok, isTrue, reason: built.error?.name);
    final duplicate = BuildRules.buildWithUnit(
        built.state, me, second.id, BuildingType.spaceCentre);
    expect(duplicate.error, ActionError.alreadyBuilt);
  });

  test(
      'rival stride comes from its public era, even before it learns exoskeletons',
      () {
    final tank = unit(UnitType.lightTank, owner: other, x: 8);
    final state = field(
      units: [tank, unit(UnitType.soldierTroop)],
      research: {
        other: PlayerResearch(completed: {
          for (final tech in TechTree.standard.technologies)
            if (tech.era < 6) tech.id,
        }),
      },
    ).copyWith(fogOfWar: true);
    expect(MovementRules.observedStride(state, me, tank), 2);
    final distant = tank.copyWith(position: at(30));
    expect(
        MovementRules.observedStride(
            state.copyWith(units: [state.units.last, distant]), me, distant),
        1);
  });

  test(
      'space centre saves as a wonder and its map reveal is personal and temporary',
      () {
    final wonder =
        Building.create(BuildingType.spaceCentre, at(0), ownerID: me);
    final farCity =
        Building.create(BuildingType.cityCenter, at(55), ownerID: other);
    final state =
        field(buildings: [wonder, farCity]).copyWith(fogOfWar: true, turn: 20);
    final tracker = PerceptionTracker(me);
    expect(GameState.fromJson(state.toJson()).buildings.first.type,
        BuildingType.spaceCentre);
    expect(landmarkTypes, contains(BuildingType.spaceCentre));
    expect(Vision.of(state, me).sees(farCity.position), isFalse);
    expect(EraRules.visibleRivals(state, me), isNot(contains(other)));
    expect(
        Vision.of(state, other, reveal: true).sees(wonder.position), isFalse);
    expect(Perception.of(state, me).buildings, contains(farCity));
    expect(tracker.of(state).buildings, contains(farCity));
    expect(tracker.of(state.copyWith(turn: 21)).buildings,
        isNot(contains(farCity)));
    final remembered = FogRules.endOfRound(state).copyWith(turn: 21);
    expect(Perception.lastSeen(remembered, me, farCity.id), 20);
  });

  test(
      'rogue AI removes research savings for three rounds and firewalls protect',
      () {
    final data = Building.create(BuildingType.dataCentre, at(0), ownerID: me);
    final otherData =
        Building.create(BuildingType.dataCentre, at(15), ownerID: other);
    final state = field(
      units: [
        unit(UnitType.soldierTroop),
        unit(UnitType.soldierTroop, owner: other, x: 15)
      ],
      buildings: [data, otherData],
      research: {
        me: const PlayerResearch(
            completed: {'computers', 'networks', 'artificial_intelligence'}),
        other: const PlayerResearch(completed: {
          'computers',
          'networks',
          'artificial_intelligence',
          'firewalls'
        }),
      },
    ).copyWith(turn: 60);
    final event = EventRules.forceStart(state, EventKind.rogueAi);
    expect(event.events.effects.map((effect) => effect.player), [me]);
    expect(ResearchRules.turnsSaved(state, me), 2);
    for (var round = 60; round <= 62; round++) {
      expect(ResearchRules.turnsSaved(event.copyWith(turn: round), me), 0);
      expect(ResearchRules.turnsSaved(event.copyWith(turn: round), other), 2);
    }
    expect(ResearchRules.turnsSaved(event.copyWith(turn: 63), me), 2);
    expect(
        EventRules.forceStart(
                state.copyWith(buildings: [otherData]), EventKind.rogueAi)
            .events
            .effects,
        isEmpty);
  });

  test('200 scheduled rogue AI starts affect only vulnerable players', () {
    final state = field(
      units: [
        unit(UnitType.soldierTroop),
        unit(UnitType.soldierTroop, owner: other)
      ],
      buildings: [
        Building.create(BuildingType.dataCentre, at(0), ownerID: me),
        Building.create(BuildingType.dataCentre, at(15), ownerID: other),
      ],
      research: {
        me: const PlayerResearch(completed: {'artificial_intelligence'}),
      },
    ).copyWith(eventFrequency: EventFrequency.wild);
    var starts = 0;
    for (var seed = 1; seed <= 4; seed++) {
      final seeded = state.copyWith(map: TileMap.generated(seed: seed));
      for (var turn = 2; turn < 10000 && starts < (seed * 50); turn++) {
        final planned = EventRules.plan(seeded, turn);
        if (planned?.kind != EventKind.rogueAi || !planned!.happens) continue;
        expect(turn, greaterThanOrEqualTo(60));
        final newRound = EventRules.endOfRound(seeded.copyWith(turn: turn));
        final effects = newRound.events.effects
            .where((effect) => effect.kind == EventKind.rogueAi);
        expect(effects.map((effect) => effect.player), [me]);
        starts++;
      }
    }
    expect(starts, 200);
  });
}
