import '../models/buildings/airfield.dart';
import '../models/buildings/barracks.dart';
import '../models/buildings/building_abilities.dart';
import '../models/buildings/harbour.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/list_changes.dart';
import '../models/resource/resource.dart';
import '../models/units/military/spec_unit.dart';
import '../models/units/unit.dart';
import '../models/units/unit_spec.dart';
import 'action_result.dart';
import 'naval_rules.dart';
import 'research_rules.dart';

/// Stage 16's deterministic conversion of an existing unit to its direct successor.
class UnitUpgradeRules {
  UnitUpgradeRules._();
  static const int baseReach = 2;

  static Map<ResourceType, int> listCost(UnitType type) {
    if (Barracks.unitTypeCosts.containsKey(type)) return Barracks.unitTypeCosts[type]!;
    if (Harbour.costs.containsKey(type)) return Harbour.costs[type]!;
    if (Airfield.costs.containsKey(type)) return Airfield.costs[type]!;
    return const {};
  }

  static Map<ResourceType, int> price(UnitType from, UnitType to) {
    final a = listCost(from), b = listCost(to);
    final out = <ResourceType, int>{};
    for (final r in ResourceType.values) {
      final d = (b[r] ?? 0) - (a[r] ?? 0);
      if (d > 0) out[r] = (d + 1) ~/ 2;
    }
    return out;
  }

  static ActionError? check(GameState state, String playerId, String unitId) {
    final unit = GameState.unitById(state.units, unitId);
    if (unit == null) return ActionError.unitNotFound;
    if (unit.ownerID != playerId) return ActionError.notOwner;
    final next = unit.spec.successor;
    if (next == null || unit.combatCapability == null) return ActionError.wrongUnitType;
    if (state.isEmbarked(unitId)) return ActionError.embarked;
    if (!ResearchRules.canTrain(state, playerId, next)) return ActionError.notResearched;
    if (!_baseNearby(state, playerId, unit.position, next)) return ActionError.noUpgradeBase;
    if ((state.cargo[unitId]?.length ?? 0) > NavalRules.capacity(next)) return ActionError.cargoAboard;
    if (unit.actionsLeft != unit.maxActions) return ActionError.actionsSpent;
    if (!state.getPlayerResources(playerId).hasEnoughMultiple(price(unit.type, next))) {
      return ActionError.notEnoughResources;
    }
    return null;
  }

  static bool canUpgrade(GameState state, String playerId, String unitId) => check(state, playerId, unitId) == null;

  static bool replacedIn(GameState state, String playerId, UnitTrainer trainer, UnitType type) {
    final next = UnitSpecs.of(type).successor;
    return next != null && trainer.canTrainUnit(next) && ResearchRules.canTrain(state, playerId, next);
  }

  /// Keep the original preference slot even when several generations are hidden.
  static UnitType trainingChoice(GameState state, String playerId, UnitTrainer trainer, UnitType type) {
    while (replacedIn(state, playerId, trainer, type)) {
      type = UnitSpecs.of(type).successor!;
    }
    return type;
  }

  static ActionResult upgrade(GameState state, String playerId, String unitId) {
    final error = check(state, playerId, unitId);
    if (error != null) return ActionResult.fail(state, error);
    final old = GameState.unitById(state.units, unitId)!;
    final next = old.spec.successor!;
    final oldCombat = old.combatCapability!;
    final max = (UnitSpecs.of(next).health * (1 + ResearchRules.healthBonus(state, playerId, next))).round();
    final current = (oldCombat.currentHealth * max ~/ oldCombat.maxHealth).clamp(1, max);
    final combat = oldCombat.copyWith(
      attackValue: UnitSpecs.of(next).attack,
      defenseValue: UnitSpecs.of(next).defense,
      attackRange: UnitSpecs.of(next).range,
      maxHealth: max,
      currentHealth: current,
    );
    final replacement = SpecUnit(id: old.id, type: next, position: old.position,
        maxActions: UnitSpecs.of(next).actions, actionsLeft: 0, halfPoint: false,
        isSelected: old.isSelected, combatCapability: combat,
        creationTurn: old.creationTurn, hasBuiltSomething: old.hasBuiltSomething, ownerID: old.ownerID);
    final units = List<Unit>.of(state.units);
    final index = units.indexWhere((u) => u.id == unitId);
    units[index] = replacement;
    ListChanges.replaced(units, state.units, [index]);
    final paid = state.getPlayerResources(playerId).subtractMultiple(price(old.type, next));
    return ActionResult.ok(state.copyWith(units: units).updatePlayerResources(playerId, paid));
  }

  static bool _baseNearby(GameState state, String playerId, Position unitPosition, UnitType next) {
    for (final b in state.buildings) {
      if (b.ownerID != playerId || b.position.manhattanDistance(unitPosition) > baseReach) continue;
      if (b is UnitTrainer) {
        final trainer = b as UnitTrainer;
        if (trainer.canTrainUnit(next)) return true;
      }
    }
    return false;
  }
}
