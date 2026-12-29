// A small world with one side that its mission directs, for tests of more than one package.
import 'package:game_core/game_core.dart';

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

/// The start of the sketch above: a human side and the side 'ai_player_1' in the given role.
GameState directedSide(SeatRole? role) {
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

/// Makes the map of [directedSide] known.
void registerDirectedSketch() => Maps.register('directed_sketch', SketchWorld(_rows));
