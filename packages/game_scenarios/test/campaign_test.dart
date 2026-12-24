import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

GameState startOf(Scenario m) => ScenarioStart.build(m.resolve(const GameSetup()), worldSeed: 1).state;

void main() {
  setUpAll(() {
    Campaign.install();
    TurnOrchestrator.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  test('every farm a mission starts with stands on farmland', () {
    for (final m in Campaign.missions) {
      final state = startOf(m);
      for (final b in state.buildings.whereType<Farm>()) {
        expect(state.map.getTile(b.position).isFarmland, isTrue, reason: '${m.id} at ${b.position.x},${b.position.y}');
      }
    }
  });

  // A farm is built on wheat only: every mission offers the player a field for one, free, not on a city's tiles or
  // foreign land, near a city or settler of the player and walkable from it. "The Right Weapon" and the battles
  // without a city or settler have no economy.
  test('every mission with an economy offers the player a field for a farm', () {
    for (final m in Campaign.missions) {
      final state = startOf(m);
      final me = ScenarioStart.humanId;
      final homes = [
        for (final b in state.buildings)
          if (b.ownerID == me && b is CityCenter) b.position,
        for (final u in state.units)
          if (u.ownerID == me && u.type == UnitType.settler) u.position,
      ];
      if (homes.isEmpty) {
        expect(const ['foundations_04', 'caesar_11', 'caesar_13', 'caesar_17', 'caesar_18'], contains(m.id));
        continue;
      }
      final farmer = UnitFactory.createUnit(UnitType.farmer, homes.first, ownerID: me);
      final reach = PathFinder.reachableSteps(state, farmer, 15);
      final rows = (m.start as PlacedStart).rows;
      final fields = [
        for (var y = 0; y < rows.length; y++)
          for (var x = 0; x < rows[y].length; x++)
            if (state.map.getTile(Position(x: x, y: y)).canBuildFarm() &&
                BuildRules.zoneError(state, me, BuildingType.farm, Position(x: x, y: y)) == null &&
                homes.any((h) => h.manhattanDistance(Position(x: x, y: y)) <= 9) &&
                reach.containsKey(Position(x: x, y: y)))
              Position(x: x, y: y),
      ];
      expect(fields, isNotEmpty, reason: m.id);
    }
  });

  for (final m in Campaign.missions) {
    test('${m.id} starts, plays on while the player waits, and survives saving', () {
      var state = startOf(m);
      expect(state.isGameOver, isFalse);
      final orchestrator = TurnOrchestrator();
      final errors = TurnOrchestrator.agentErrors;
      final limit = (m.objectives!.roundLimit ?? 40) + 5;
      while (!state.isGameOver && state.turn < limit) {
        state = TurnService.finishRound(orchestrator.runAiPlayers(state));
        if (state.turn == 4) state = GameState.fromJson(state.toJson());
      }
      expect(TurnOrchestrator.agentErrors, errors);
      final verdict = state.scenario!.objectives!.verdict;
      print('${m.id}: waiting ends ${verdict == null ? 'open' : verdict.won ? 'WON' : 'lost'} in round ${verdict?.round}');
      expect(verdict?.won ?? false, isFalse, reason: 'doing nothing must not win');
    });
  }

  test('Alesia is not won by closing the ring and then sitting still', () {
    var state = startOf(Campaign.byId('caesar_20')!);
    state = state.copyWith(buildings: [
      ...state.buildings,
      for (final y in const [11, 12])
        Building.create(BuildingType.wall, Position(x: 18, y: y), ownerID: ScenarioStart.humanId),
    ]);
    final orchestrator = TurnOrchestrator();
    while (!state.isGameOver && state.turn < 45) {
      state = TurnService.finishRound(orchestrator.runAiPlayers(state));
    }
    expect(state.scenario!.objectives!.verdict?.won ?? false, isFalse);
  });

  test('a Caesar battle with a city lets the player recruit more men', () {
    final state = startOf(Campaign.byId('caesar_12')!);
    final city = state.buildings
        .firstWhere((b) => b.ownerID == ScenarioStart.humanId && b.type == BuildingType.cityCenter);
    final result = executeCommand(state, TrainUnit(ScenarioStart.humanId, city.id, UnitType.farmer));
    expect(result.ok, isTrue, reason: '${result.error}');
  });

  test('the closed ring of Alesia lets nobody out to the west', () {
    var state = startOf(Campaign.byId('caesar_20')!);
    state = state.copyWith(buildings: [
      ...state.buildings,
      for (final y in const [11, 12])
        Building.create(BuildingType.wall, Position(x: 18, y: y), ownerID: ScenarioStart.humanId),
    ]);
    final sally = UnitFactory.createUnit(UnitType.soldierTroop, const Position(x: 22, y: 12),
        ownerID: state.units.firstWhere((u) => u.ownerID != ScenarioStart.humanId).ownerID);
    state = state.copyWith(units: [...state.units, sally]);
    expect(PathFinder.path(state, sally, const Position(x: 14, y: 12)), isNull);
  });

  test("Cicero's camp falls when nobody comes", () {
    var state = startOf(Campaign.byId('caesar_17')!);
    final orchestrator = TurnOrchestrator();
    while (!state.isGameOver && state.turn < 30) {
      state = TurnService.finishRound(orchestrator.runAiPlayers(state));
    }
    expect(state.scenario!.objectives!.verdict!.round, lessThan(24));
  });

  for (final m in Campaign.missions.where((m) => m.objectives!.defeat.isNotEmpty)) {
    test('${m.id} is lost when everything of the player is gone', () {
      var state = startOf(m);
      final me = ScenarioStart.humanId;
      state = state.copyWith(
        buildings: [for (final b in state.buildings) if (b.ownerID != me) b],
        units: [for (final u in state.units) if (u.ownerID != me) u],
      );
      for (var i = 0; i < 12 && !state.isGameOver; i++) {
        state = TurnService.finishRound(state);
      }
      expect(state.scenario!.objectives!.verdict?.won, isFalse);
    });
  }
}
