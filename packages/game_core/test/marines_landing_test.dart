import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_core/testing/naval.dart' show coast, pos, unit;

void main() {
  for (final type in [UnitType.marines, UnitType.soldierTroop]) {
    test('${type.name} landing after a round aboard and on the boarding turn', () {
      final passenger = unit(type, 0, 0);
      final ship = unit(UnitType.scoutBoat, 1, 0);
      final enemy = unit(UnitType.soldierTroop, -1, 0, 'ai_player');
      final state = coast(units: [passenger, ship, enemy]);
      final board = executeCommand(state, Embark('player', passenger.id, ship.id));
      expect(board.ok, isTrue);
      Unit current(GameState s) => GameState.unitById(s.units, passenger.id)!;
      GameState land(GameState s) {
        final result = executeCommand(s, Disembark('player', passenger.id, pos(0, 0)));
        expect(result.ok, isTrue);
        expect(result.state.isEmbarked(passenger.id), isFalse);
        return result.state;
      }
      expect(current(land(board.state)).actionsLeft, 0);
      final next = board.state.nextTurn();
      expect(next.isEmbarked(passenger.id), isTrue);
      expect(current(next).actionsLeft, passenger.maxActions);
      final landed = land(next);
      expect(current(landed).actionsLeft, type == UnitType.marines ? 2 : 0);
      final hit = CombatRules.attack(landed, 'player', passenger.id, enemy.position);
      expect(hit.ok, type == UnitType.marines, reason: hit.error.toString());
      if (hit.ok) expect(GameState.unitById(hit.state.units, enemy.id)!.currentHealth, lessThan(enemy.currentHealth));
    });
  }
}
