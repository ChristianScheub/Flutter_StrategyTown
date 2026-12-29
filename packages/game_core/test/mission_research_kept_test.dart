import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_ai/internals.dart';

const _rows = [
  '~~~~~~~~',
  '~......~',
  '~......~',
  '~~~~~~~~',
];

class _Never implements Condition {
  const _Never();
  @override
  bool holds(ObjectiveView view) => false;
}

const _objectives = Objectives(stages: [Stage('one', [Goal('never', _Never())])], roundLimit: 40);

final _scenario = Scenario(
  id: 'test.library',
  title: 'Library',
  objectives: _objectives,
  wars: const [War(['home', 'foe'])],
  start: PlacedStart(mapId: 'library_sketch', rows: _rows, sides: const [
    Side(Seat.human('Home', id: 'home'), [Piece.building(BuildingType.library, 1, 1)], techs: {'writing', 'bronze_weapons'}),
    Side(Seat.ai('Foe', id: 'foe'), [Piece.unit(UnitType.soldierTroop, 6, 2)], role: SeatRole.directed, brief: SideBrief(), techs: {'writing', 'bronze_weapons'}),
  ]),
);

/// A side without a library keeps what it knew at the start of a mission: a computer side of a mission may have none, and a player
/// whose only one falls is not thrown back into an older era in the middle of the battle. A free game forgets (see the
/// research tests).
void main() {
  setUpAll(() {
    Maps.register('library_sketch', SketchWorld(_rows));
    CentralPlayers.verbose = false;
  });

  test('what a side of a mission without a library knows adds nothing to its strength', () {
    ObjectiveLibrary.register('test.library', _objectives);
    final state = ScenarioStart.build(_scenario.resolve(const GameSetup()), worldSeed: 1).state;
    final foe = state.playerManager.players.keys.firstWhere((p) => p != ScenarioStart.humanId);
    for (final player in [ScenarioStart.humanId, foe]) {
      final bonus = ResearchRules.techAttackBonus(state, player, UnitType.soldierTroop);
      expect(bonus, player == foe ? 0 : greaterThan(0), reason: player);
    }
  });

  test('a mission forgets nothing when there is no library', () {
    ObjectiveLibrary.register('test.library', _objectives);
    final start = ScenarioStart.build(_scenario.resolve(const GameSetup()), worldSeed: 1).state;
    final next = TurnService.finishRound(start.copyWith(buildings: const []));
    for (final player in next.playerManager.players.keys) {
      expect(next.researchOf(player).completed, contains('writing'), reason: player);
    }
  });
}
