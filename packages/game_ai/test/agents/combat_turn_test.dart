import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import '../session/combat_defend_only_test.dart' show built, me, other, unit, world;
import 'package:game_ai/internals.dart';

/// The one turn of the combat autopilot that the app and the determinism check share.
void main() {
  setUp(() => GameRng.seed(17));

  GameState start() => world(units: [
        unit(UnitType.soldierTroop, 3, 0, me, 'free'),
        unit(UnitType.soldierTroop, 3, 1, me, 'held'),
        unit(UnitType.soldierTroop, 3, -1, me, 'ordered'),
        unit(UnitType.soldierTroop, 2, 0, me, 'used').copyWith(actionsLeft: 0),
        unit(UnitType.archer, 5, 0, other, 'enemy'),
      ], buildings: [
        built(BuildingType.farm, -2, 0, me),
      ]);

  test('orders go through dispatch and leave held, ordered and used units alone', () {
    var live = start();
    final sent = <GameCommand>[];
    final session = playCombatTurn(
      live,
      me,
      agent: combatAgent(),
      dispatch: (command) {
        sent.add(command);
        final result = executeCommand(live, command);
        if (result.ok) live = result.state;
        return result;
      },
      held: {'held'},
      hasOrder: (id) => id == 'ordered',
    );

    final ids = [
      for (final c in sent)
        if (c is Attack) c.unitId else if (c is MoveUnit) c.unitId,
    ];
    expect(ids, contains('free'));
    expect(ids, isNot(anyOf(contains('held'), contains('ordered'), contains('used'))));
    expect(session.reserved, {'held', 'ordered', 'used'});
    expect(session.accepted.values.fold<int>(0, (a, b) => a + b), greaterThan(0));
  });

  test('the agent plays on Hard', () {
    expect(combatAgent().profile, AiDifficulty.hardRules.profile);
  });
}
