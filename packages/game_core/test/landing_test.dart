// Reinforcements that come over the sea: they appear aboard, sail to a beach and step ashore.
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_ai/internals.dart';

const _rows = [
  '~~~~~~~~~~~~~~~~~~~~',
  '~..................~',
  '~..................~',
  '~..................~',
  '~~~~~~~~~~~~~~~~~~~~',
  '~~~~~~~~~~~~~~~~~~~~',
  '~~~~~~~~~~~~~~~~~~~~',
  '~~~~~~~~~~~~~~~~~~~~',
];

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

const _beach = Area(4, 3, 9, 3);
const _landing = SpawnAboard('foe',
    boat: UnitType.galley,
    places: [(17, 7), (18, 7)],
    cargo: [UnitType.soldierTroop, UnitType.soldierTroop, UnitType.soldierTroop, UnitType.soldierTroop],
    tag: 'landing',
    boatTag: 'boats');

const _mission = Objectives(
  stages: [Stage('one', [Goal('never', _Never())], triggers: [Trigger('ashore', _Always(), [_landing])])],
  orders: [Order('foe', Land(_beach), groups: {'boats'})],
  roundLimit: 40,
);

GameState _start() {
  ObjectiveLibrary.register('test.landing', _mission);
  return ScenarioStart.build(
          Scenario(
            id: 'test.landing',
            title: 'Landing',
            objectives: _mission,
            wars: const [War(['home', 'foe'])],
            start: PlacedStart(mapId: 'landing_sketch', rows: _rows, sides: const [
              Side(Seat.human('Home', id: 'home'), [Piece.unit(UnitType.soldierTroop, 17, 1)], stock: {ResourceType.food: 500}),
              Side(Seat.ai('Foe', id: 'foe'), [], role: SeatRole.guard, stock: {ResourceType.food: 500}),
            ]),
          ).resolve(const GameSetup()),
          worldSeed: 1)
      .state;
}

GameState _round(GameState state) => TurnService.finishRound(CentralPlayers().runAiPlayers(state));

void main() {
  setUpAll(() {
    Maps.register('landing_sketch', SketchWorld(_rows));
    CentralPlayers.verbose = false;
  });
  setUp(() => GameRng.seed(3));

  test('the boats hold as many as they need, sail to the beach and put everybody ashore there', () {
    var state = _round(_start());
    final tags = state.scenario!.objectives!.tags;
    expect(tags['boats'], hasLength(2));
    expect(tags['landing'], hasLength(4));
    expect(state.cargo.values.expand((ids) => ids), hasLength(4));
    for (var i = 0; i < 8 && state.cargo.isNotEmpty; i++) {
      state = _round(state);
    }
    expect(state.cargo, isEmpty);
    final ashore = [for (final u in state.units) if (tags['landing']!.contains(u.id)) u.position];
    expect(ashore, hasLength(4));
    expect(ashore.every(_beach.contains), isTrue, reason: '$ashore');
    expect(ashore.toSet(), hasLength(4));
  });

  test('a warned landing is told like any arrival, where the first boat appears', () {
    const warned = Objectives(stages: [Stage('one', [], triggers: [Trigger('ashore', _Always(), [_landing], warning: 2)])]);
    final arrival = warned.arrivals(const ObjectiveState(side: 'home', stage: 'one', due: {'ashore': 3})).single;
    expect(arrival.spawns.single.side, 'foe');
    expect(arrival.spawns.single.units.first, (UnitType.galley, 17, 7));
  });

  int ashore(GameState state) => state.scenario!.objectives!.tags['landing']!.length - state.cargo.values.expand((ids) => ids).length;

  GameState sailFor(GameState state, int rounds) {
    for (var i = 0; i < rounds; i++) {
      state = _round(state);
    }
    return state;
  }

  GameState withUnits(GameState state, List<(UnitType, int, int)> units) => state.copyWith(units: [
        ...state.units,
        for (final (type, x, y) in units)
          UnitFactory.createUnit(type, Position(x: x, y: y), ownerID: 'home', currentTurn: state.turn),
      ]);

  test('boats that lie off part of the beach do not stop the landing', () {
    var state = withUnits(_start(), [for (var x = 6; x <= 9; x++) (UnitType.scoutBoat, x, 4)]);
    state = sailFor(state, 10);
    expect(ashore(state), greaterThan(0));
  });

  test('with the whole beach taken the boats come up to it and wait', () {
    var state = withUnits(_start(), [for (var x = 4; x <= 9; x++) (UnitType.soldierTroop, x, 3)]);
    state = sailFor(state, 10);
    expect(ashore(state), 0);
    final boats = [for (final u in state.units) if (u.type == UnitType.galley) u.position];
    expect(boats.any((p) => p.y == 4 && p.x >= 4 && p.x <= 9), isTrue, reason: '$boats');
  });

  test('one boat off a beach of a single tile does not keep the landing away: the boats come up and fight', () {
    const narrow = Objectives(
      stages: [Stage('one', [Goal('never', _Never())], triggers: [Trigger('ashore', _Always(), [_landing])])],
      orders: [Order('foe', Land(Area(9, 3, 9, 3)), groups: {'boats'})],
      roundLimit: 40,
    );
    var state = _start();
    ObjectiveLibrary.register('test.landing', narrow);
    state = withUnits(state, [(UnitType.scoutBoat, 9, 4)]);
    state = sailFor(state, 12);
    final blockers = state.units.where((u) => u.type == UnitType.scoutBoat);
    final boats = [for (final u in state.units) if (u.type == UnitType.galley) u.position];
    // (either the boat in the way is sunk and they land, or they lie beside it)
    expect(blockers.isEmpty || boats.any((p) => p.manhattanDistance(const Position(x: 9, y: 4)) <= 3), isTrue, reason: '$boats');
  });
}
