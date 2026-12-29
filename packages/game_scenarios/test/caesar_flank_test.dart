import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/solutions.dart';
import 'package:game_ai/internals.dart';

/// The flank at Bibracte comes later: its goal waits for it, then for it to be thrown back.
void main() {
  setUpAll(Campaign.install);

  test('caesar_02: the flank goal holds only after the flank has come and been thrown back', () {
    final mission = Campaign.missions.firstWhere((m) => m.id == 'caesar_02');
    final places = [
      for (final t in mission.objectives!.allTriggers.where((t) => t.id == 'flank'))
        for (final spawn in t.then.whereType<Spawn>())
          for (final (_, x, y) in spawn.units) Position(x: x, y: y),
    ];
    var state = ScenarioStart.build(mission.resolve(const GameSetup()), worldSeed: 1).state;
    // Own troops stand on every place of arrival: the flank comes next to them.
    final mine = state.units.first;
    state = state.copyWith(
      units: [
        ...state.units,
        for (final place in places)
          UnitFactory.createUnit(UnitType.legionary, place, ownerID: mine.ownerID, currentTurn: state.turn),
      ],
    );
    final column = state.scenario!.objectives!.tags['column']!.toSet();
    GameState round(GameState s) => ObjectiveRules.endOfRound(s, s.copyWith(turn: s.turn + 1));
    ObjectiveState progress() => state.scenario!.objectives!;

    // While the column is whole nobody is announced.
    state = round(state);
    expect(progress().due, isEmpty);
    // It gives way: the next stage begins with the flank still on its way.
    state = state.copyWith(units: [for (final u in state.units) if (!column.contains(u.id)) u]);
    state = round(state);
    expect(progress().stage, 'flank');
    expect(progress().tags['flank'], isNull);

    for (var i = 0; i < 4 && progress().tags['flank'] == null; i++) {
      state = round(state);
      expect(progress().stage, 'flank');
    }
    final flank = progress().tags['flank']!.toSet();
    expect(flank, hasLength(places.length));
    state = round(state);
    expect(progress().stage, 'flank');

    state = state.copyWith(units: [for (final u in state.units) if (!flank.contains(u.id)) u]);
    state = round(state);
    expect(progress().stage, 'camp');
  });

  // The flank comes from the far edge: that must not take the star for a fast win away.
  test('caesar_02: the fast star can still be won', () {
    CentralPlayers.verbose = false;
    GameRng.seed(5);
    final bot = Bot('caesar_02');
    final verdict = bot.play(solutions['caesar_02']!(), rounds: 90);
    expect(verdict?.won, isTrue);
    expect(verdict!.round, lessThanOrEqualTo(30));
  });

  // The villages have to be held against the raids, not before them.
  test('alexander_08: a player who never moves does not get the villages', () {
    CentralPlayers.verbose = false;
    GameRng.seed(5);
    final bot = Bot('alexander_08');
    bot.play((_) {}, rounds: 20);
    expect(bot.state.scenario!.objectives!.stage, 'hold');
  });
}
