// A side directed by its mission: the level at its seat without the head start, played by the computer player with the
// orders of the mission.
import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/ports/computer_round.dart';
import 'package:game_ai/internals.dart';
import 'package:test/test.dart';

const _rows = [
  '............',
  '............',
  '............',
];

const _mission = Objectives(
  stages: [
    Stage('one', [Goal('never', RoundReached(999))])
  ],
  briefs: {'foe': SideBrief()},
);

GameState _start(SeatRole? role) {
  ObjectiveLibrary.register('test.directed', _mission);
  return ScenarioStart.build(
          Scenario(
            id: 'test.directed',
            title: 'Directed',
            objectives: _mission,
            wars: const [War(['home', 'foe'])],
            start: PlacedStart(mapId: 'directed_sketch', rows: _rows, sides: [
              const Side(Seat.human('Home', id: 'home'), [Piece.unit(UnitType.soldierTroop, 1, 1)]),
              Side(const Seat.ai('Foe', id: 'foe', level: 'mediumEnhanced', style: 'turtle'),
                  const [Piece.unit(UnitType.soldierTroop, 9, 1)],
                  role: role,
                  brief: role == SeatRole.directed ? const SideBrief() : null,
                  stock: const {ResourceType.food: 500}),
            ]),
          ).resolve(const GameSetup()),
          worldSeed: 1)
      .state;
}

void main() {
  setUpAll(() {
    Maps.register('directed_sketch', SketchWorld(_rows));
    CentralPlayers.verbose = false;
  });
  setUp(() => GameRng.seed(3));

  test('it has its level and style at the seat and no head start', () {
    final directed = _start(SeatRole.directed);
    expect(directed.aiLevels, {'ai_player_1': 'mediumEnhanced'});
    expect(directed.aiStyles, {'ai_player_1': 'turtle'});
    expect(directed.units.where((u) => u.ownerID == 'ai_player_1'), hasLength(1));
    expect(directed.getPlayerResources('ai_player_1').getAmount(ResourceType.food), 500);
    // (the same seat without the role gets the double stock of its level)
    final free = _start(null);
    expect(free.getPlayerResources('ai_player_1').getAmount(ResourceType.food), greaterThan(500));
  });

  test('it is a side of the mission: saved as directed and never eliminated', () {
    var state = _start(SeatRole.directed);
    state = state.copyWith(units: [for (final u in state.units) if (u.ownerID != 'ai_player_1') u], turn: 5);
    expect(state.isEliminated('ai_player_1'), isFalse);
    final loaded = GameState.fromJson(jsonDecode(jsonEncode(state.toJson())) as Map<String, dynamic>);
    expect(loaded.scenario!.seats, {'ai_player_1': SeatRole.directed});
  });

  test('the computer player plays it: in the quiet start it stands and holds its fire', () {
    final state = _start(SeatRole.directed);
    final errors = ComputerRound.agentErrors;
    final after = CentralPlayers().runAiPlayers(state);
    expect(ComputerRound.agentErrors, errors);
    expect(after.units.map((u) => (u.position, u.currentHealth)), state.units.map((u) => (u.position, u.currentHealth)));
  });
}
