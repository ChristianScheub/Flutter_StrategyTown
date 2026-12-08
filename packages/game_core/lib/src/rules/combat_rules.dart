import '../models/buildings/building.dart';
import '../models/buildings/wall.dart';
import '../models/combat/combat_system.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/units/unit.dart';
import '../services/score_service.dart';
import 'action_result.dart';
import 'research_rules.dart';
import 'rule_helpers.dart';

/// Attacks between players. Targets are units and buildings of anyone else.
class CombatRules {
  CombatRules._();

  static Unit? hostileUnitAt(GameState state, String playerId, Position pos) => state
      .units
      .where((u) => u.position == pos && u.ownerID != playerId && !state.isEmbarked(u.id))
      .firstOrNull;

  static Building? hostileBuildingAt(GameState state, String playerId, Position pos) =>
      state.buildings
          .where((b) => b.position == pos && b.ownerID != playerId)
          .firstOrNull;

  /// Whether [attacker] could attack [target] right now.
  static bool canAttack(GameState state, Unit attacker, Position target) {
    final cap = attacker.combatCapability;
    if (cap == null || !attacker.canAct) return false;
    if (!cap.canAttackAt(attacker.position, target)) return false;
    if (hostileUnitAt(state, attacker.ownerID, target) != null) return true;
    final building = hostileBuildingAt(state, attacker.ownerID, target);
    return building != null &&
        (building is Wall || attacker.isSiege || !_isRanged(attacker));
  }

  /// Units that fight from a distance (archers) cannot capture buildings, so
  /// they cannot take things from behind a wall.
  static bool _isRanged(Unit unit) => (unit.combatCapability?.attackRange ?? 1) > 1;

  /// [unitId] attacks whatever hostile unit or building is at [target].
  /// Units are attacked first; walls are damaged, other buildings are captured
  /// (by melee units only; ranged units can only hit units and walls).
  /// An attack uses up all remaining action points.
  static ActionResult attack(
      GameState state, String playerId, String unitId, Position target) {
    final (unit, err) = RuleLookup.ownedUnit(state, playerId, unitId);
    if (unit == null) return ActionResult.fail(state, err!);
    if (unit.combatCapability == null) {
      return ActionResult.fail(state, ActionError.wrongUnitType);
    }
    if (!unit.canAct) return ActionResult.fail(state, ActionError.cannotAct);
    if (!unit.combatCapability!.canAttackAt(unit.position, target)) {
      return ActionResult.fail(state, ActionError.outOfRange);
    }

    GameState next;
    final defender = hostileUnitAt(state, playerId, target);
    if (defender != null) {
      next = CombatSystem.performAttack(state, unit, defender);
    } else {
      final building = hostileBuildingAt(state, playerId, target);
      if (building == null) return ActionResult.fail(state, ActionError.nothingToAttack);
      if (building is! Wall && !unit.isSiege && _isRanged(unit)) {
        return ActionResult.fail(state, ActionError.cannotCaptureAtRange);
      }
      next = unit.isSiege
          ? _ramBuilding(state, unit, building)
          : building is Wall
              ? _damageWall(state, unit, building)
              : captureBuilding(state, building, playerId);
    }
    final spent = next.units
        .map((u) => u.id == unit.id ? u.copyWith(actionsLeft: 0) : u)
        .toList();
    return ActionResult.ok(next.copyWith(units: spent));
  }

  /// A battering ram wrecks buildings. A city centre is damaged but never
  /// destroyed (it must be captured), everything else is destroyed at 0 health.
  static GameState _ramBuilding(GameState state, Unit ram, Building building) {
    final bonus = 1 + ResearchRules.attackBonus(state, ram.ownerID, ram.type);
    final multiplier = ram.isNaval ? 3 : 5; // ship guns are weaker than rams and cannons
    final damage = (ram.combatCapability!.attackValue * multiplier * bonus).round();
    var health = building.currentHealth - damage;
    if (building.type == BuildingType.cityCenter) {
      if (health < 1) health = 1;
    } else if (health <= 0) {
      return state.withoutBuilding(building);
    }
    return state.copyWith(
      buildings: state.buildings
          .map((b) => b.id == building.id ? b.copyWith(currentHealth: health) : b)
          .toList(),
    );
  }

  static GameState _damageWall(GameState state, Unit attacker, Wall wall) {
    final health = wall.currentHealth - attacker.combatCapability!.attackValue;
    if (health <= 0) return state.withoutBuilding(wall);
    return state.copyWith(
      buildings: state.buildings
          .map((b) => b.id == wall.id ? wall.copyWith(currentHealth: health) : b)
          .toList(),
    );
  }

  /// Hands [building] over to [newOwner] (with the score for the capture).
  static GameState captureBuilding(GameState state, Building building, String newOwner) {
    final scored = ScoreService.handleBuildingCapture(state, building, newOwner);
    return scored.copyWith(
      buildings: scored.buildings
          .map((b) => b.id == building.id ? b.copyWith(ownerID: newOwner) : b)
          .toList(),
    );
  }
}
