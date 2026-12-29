import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

class _Has implements Condition {
  const _Has(this.type, this.count);
  final BuildingType type;
  final int count;
  @override
  bool holds(ObjectiveView view) =>
      view.state.buildings.where((b) => b.ownerID == view.side && b.type == type).length >= count;
}

class _Never implements Condition {
  const _Never();
  @override
  bool holds(ObjectiveView view) => false;
}

class _Always implements Condition {
  const _Always();
  @override
  bool holds(ObjectiveView view) => true;
}

const _side = 'player';
Position _pos(int x, int y) => Position(x: x, y: y);

GameState _game(String id, {List<Unit> units = const [], List<Building> buildings = const [], String stage = 'one'}) =>
    GameState.empty().copyWith(
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: _side,
      units: units,
      buildings: buildings,
      scenario: ScenarioState(id: id, objectives: ObjectiveState(side: _side, stage: stage)),
    );

Building _building(BuildingType t, int x) => Building.create(t, _pos(x, 0), ownerID: _side);

void main() {
  setUp(() => GameRng.seed(1));

  ObjectiveLibrary.register(
      'test.stages',
      const Objectives(stages: [
        Stage('one', [Goal('farm', _Has(BuildingType.farm, 1))]),
        Stage('two', [Goal('mine', _Has(BuildingType.mine, 1))]),
      ], stars: [
        Goal('easy', _Always()),
        Goal('no', _Never()),
      ]));
  ObjectiveLibrary.register(
      'test.limit',
      const Objectives(
          stages: [Stage('one', [Goal('never', _Never())])],
          roundLimit: 3,
          locks: Locks(buildings: {BuildingType.farm}, units: {UnitType.settler})));

  test('stages follow each other and the win counts the stars', () {
    var state = _game('test.stages', buildings: [_building(BuildingType.cityCenter, 0), _building(BuildingType.farm, 1)]);
    state = ObjectiveRules.endOfRound(state, state.copyWith(turn: 2));
    expect(state.scenario!.objectives!.stage, 'two');
    expect(state.isGameOver, isFalse);
    final built = state.copyWith(buildings: [...state.buildings, _building(BuildingType.mine, 2)]);
    state = ObjectiveRules.endOfRound(state, built.copyWith(turn: 3));
    expect(state.scenario!.objectives!.verdict, const Verdict(won: true, round: 2, stars: 2));
    expect(state.isGameOver, isTrue);
    expect(state.winnerIds, [_side]);
    expect(state.victoryKind, VictoryKind.mission);
  });

  test('the round limit is a defeat, and lost things are counted', () {
    final soldier = UnitFactory.createUnit(UnitType.soldierTroop, _pos(5, 0), ownerID: _side);
    var state = _game('test.limit', units: [soldier], buildings: [_building(BuildingType.cityCenter, 0)]).copyWith(turn: 3);
    state = ObjectiveRules.endOfRound(state, state.copyWith(turn: 4, units: const []));
    final progress = state.scenario!.objectives!;
    expect(progress.lost[_side], {'soldierTroop': 1});
    expect(progress.verdict, const Verdict(won: false, round: 3));
    expect(state.winnerIds, isEmpty);
  });

  test('locks bind the mission side only', () {
    final state = _game('test.limit');
    expect(ResearchRules.canBuild(state, _side, BuildingType.farm), isFalse);
    expect(ResearchRules.canTrain(state, _side, UnitType.settler), isFalse);
    expect(ResearchRules.canBuild(state, 'ai', BuildingType.farm), isTrue);
    expect(ResearchRules.canBuild(state.copyWith(scenario: const ScenarioState(id: 'free')), _side, BuildingType.farm), isTrue);
  });

  test('an area counts as scouted while a flight of the side has it uncovered', () {
    const condition = Scouted(Area(4, 0, 6, 2));
    bool holds(List<Reveal> reveals) {
      final state = _game('test.limit').copyWith(reveals: reveals);
      return condition.holds(ObjectiveView(state, state.scenario!.objectives!, 1));
    }

    expect(holds(const []), isFalse);
    expect(holds([Reveal(playerId: _side, centre: _pos(5, 1), radius: 3)]), isTrue);
    expect(holds([Reveal(playerId: _side, centre: _pos(9, 1), radius: 8)]), isFalse);
    expect(holds([Reveal(playerId: 'ai', centre: _pos(5, 1), radius: 3)]), isFalse);
  });

  test('the progress survives saving, and an unknown mission does not load', () {
    var state = _game('test.limit', buildings: [_building(BuildingType.cityCenter, 0)]);
    state = state.copyWith(
        scenario: ScenarioState(
            id: 'test.limit',
            seats: const {'ai': SeatRole.directed},
            objectives: const ObjectiveState(
                side: _side,
                stage: 'one',
                lost: {_side: {'farm': 2}},
                done: {Counter.harvested},
                fired: {'wave'},
                tags: {'camp': ['a', 'b']})));
    final loaded = GameState.fromJson(state.toJson());
    expect(loaded.scenario, state.scenario);
    expect(loaded.isEliminated('ai'), isFalse);
    final unknown = state.copyWith(scenario: ScenarioState(id: 'gone', objectives: state.scenario!.objectives));
    expect(() => GameState.fromJson(unknown.toJson()), throwsStateError);
  });
}
