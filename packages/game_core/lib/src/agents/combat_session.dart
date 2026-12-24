import '../models/game/game_state.dart';
import '../commands/commands.dart';
import '../models/map/position.dart';
import '../models/units/unit.dart';
import '../rules/action_result.dart';
import 'agent_session.dart';

/// The Hard player's ordinary combat orders, dispatched through the human
/// controller. No speculative execution: a command must consume RNG only once.
class CombatSession extends AgentSession {
  CombatSession(super.real, super.playerId, this.dispatch, Set<String> reserved)
      : reserved = Set.unmodifiable(reserved);

  final ActionResult Function(GameCommand) dispatch;
  final Set<String> reserved;

  static bool supports(Unit u) =>
      u.type != UnitType.fishingBoat &&
      u.type != UnitType.spy &&
      u.type != UnitType.gasArtillery &&
      !u.spec.nuclearBlast &&
      (u.isCombatUnit ||
          u.isAir ||
          u.isNaval ||
          u.type == UnitType.mobileRadar);

  bool _available(String id) {
    if (reserved.contains(id)) return false;
    final unit = GameState.unitById(real.units, id);
    return unit != null && unit.ownerID == playerId && supports(unit);
  }

  bool _freeGroup(String id) {
    if (!_available(id)) return false;
    final passengers = real.cargo[id];
    if (passengers != null && !passengers.every(_available)) return false;
    if (real.isEmbarked(id)) {
      for (final entry in real.cargo.entries) {
        if (entry.value.contains(id)) return _available(entry.key);
      }
    }
    return true;
  }

  /// Every order goes through the controller, one by one.
  @override
  int moveAlike(List<String> unitIds, Position target) {
    var done = 0;
    while (done < unitIds.length && move(unitIds[done], target)) {
      done++;
    }
    return done;
  }

  @override
  ActionResult issue(GameCommand command) {
    final allowed = switch (command) {
      MoveUnit c => _freeGroup(c.unitId),
      Attack c => _freeGroup(c.unitId),
      Embark c => _freeGroup(c.unitId) && _freeGroup(c.boatId),
      Disembark c => _freeGroup(c.unitId),
      _ => false,
    };
    if (!allowed ||
        command.playerId != playerId ||
        real.currentPlayerId != playerId ||
        !real.isHumanPlayer(playerId) ||
        real.isGameOver) {
      return ActionResult.fail(real, ActionError.cannotAct);
    }
    // Never use the covert border exception on behalf of the player.
    final order = command is MoveUnit && command.covert
        ? MoveUnit(playerId, command.unitId, command.target)
        : command;
    final result = dispatch(order);
    if (result.ok) {
      real = result.state;
      accepted[order.type] = (accepted[order.type] ?? 0) + 1;
    }
    return result;
  }
}
