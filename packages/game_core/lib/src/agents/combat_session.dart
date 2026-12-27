import '../models/game/game_state.dart';
import '../commands/commands.dart';
import '../models/map/position.dart';
import '../models/units/unit.dart';
import '../rules/action_result.dart';
import '../rules/air/air_bases.dart';
import '../rules/air/air_flight.dart';
import '../rules/territory_rules.dart';
import '../rules/combat_rules.dart';
import '../rules/territory.dart';
import 'agent_session.dart';

/// The Hard player's ordinary combat orders, dispatched through the human
/// controller. No speculative execution: a command must consume RNG only once.
class CombatSession extends AgentSession {
  CombatSession(super.real, super.playerId, this.dispatch, Set<String> reserved, {this.defendOnly = false})
      : reserved = Set.unmodifiable(reserved);

  /// "AI defends": the orders never start anything away from home. An enemy unit may still be hit wherever it is in reach, a
  /// building only when it stands on the player's land, and a missile is fired only at the player's land.
  final bool defendOnly;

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

  /// A carrier takes the aircraft based on it along: it stays while one of them is under manual control.
  bool _freeToSail(String id) {
    final unit = GameState.unitById(real.units, id);
    if (unit == null || unit.spec.hangar == 0) return true;
    return AirBases.aircraftAt(real, playerId, unit.position).every((a) => _freeGroup(a.id));
  }

  /// Whether a stealth aircraft among [unitIds] would cross land closed to the player on the way to [target]. That is the
  /// air form of the covert border exception, which is never used on the player's behalf.
  bool _sneaks(Iterable<String> unitIds, Position target) {
    for (final id in unitIds) {
      final unit = GameState.unitById(real.units, id);
      if (unit == null || unit.spec.stealth == null) continue;
      final path = AirFlight.path(real, unit, unit.position, target, 2 * AirFlight.radiusOf(real, unit));
      // The start tile does not count: a base may lie in waters that closed since.
      if (path != null && path.skip(1).any((p) => TerritoryRules.isClosedAt(real, playerId, p))) return true;
    }
    return false;
  }

  bool _defensive(String unitId, Position target) {
    final attacker = GameState.unitById(real.units, unitId);
    if (attacker == null) return false;
    if (_home(target)) return true;
    // Units in a city, tower or other building abroad: hitting them is an attack on that place.
    if (CombatRules.hostileBuildingAt(real, playerId, target) != null) return false;
    return !attacker.spec.expendable && CombatRules.targetAt(real, attacker, target) != null;
  }

  bool _home(Position p) => Territory.of(real).claimedBy(playerId, p);

  /// Whether this move takes a building over (walking onto a hostile one does) that is not on the player's own land.
  bool _takesAbroad(MoveUnit c) {
    final unit = GameState.unitById(real.units, c.unitId);
    return unit != null &&
        !unit.isAir &&
        CombatRules.hostileBuildingAt(real, playerId, c.target) != null &&
        !_home(c.target);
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
      MoveUnit c => _freeGroup(c.unitId) && _freeToSail(c.unitId) && (!defendOnly || !_takesAbroad(c)),
      Attack c => _freeGroup(c.unitId) && (!defendOnly || _defensive(c.unitId, c.target)),
      Embark c => _freeGroup(c.unitId) && _freeGroup(c.boatId),
      Disembark c => _freeGroup(c.unitId),
      AirAttack c => [...c.unitIds, ...c.escortIds].every(_freeGroup) &&
          (!defendOnly || c.unitIds.every((id) => _defensive(id, c.target))) &&
          // A strike flies as one group: with an aircraft without stealth aboard, the whole of it goes round closed land.
          ([...c.unitIds, ...c.escortIds].any((id) => GameState.unitById(real.units, id)?.spec.stealth == null) ||
              !_sneaks(c.unitIds, c.target)),
      AirScout c => c.unitIds.every(_freeGroup) && !_sneaks(c.unitIds, c.target),
      AirPatrol c => c.unitIds.every(_freeGroup) && !_sneaks(c.unitIds, c.centre),
      AirRelocate c => c.unitIds.every(_freeGroup) && !_sneaks(c.unitIds, c.base),
      AirJump c => _freeGroup(c.unitId) && (!defendOnly || _home(c.target)) && !_sneaks([c.unitId], c.target),
      AirLift c => _freeGroup(c.unitId) &&
          c.passengerIds.every(_freeGroup) &&
          (!defendOnly || _home(c.drop)) &&
          !_sneaks([c.unitId], c.drop),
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
