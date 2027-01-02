import '../models/buildings/airfield.dart';
import '../models/buildings/barracks.dart';
import '../models/buildings/building_abilities.dart';
import '../models/buildings/city_center.dart';
import '../models/buildings/harbour.dart';
import '../models/buildings/missile_silo.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/list_changes.dart';
import '../models/resource/resource.dart';
import '../models/units/civilian/civilian_boat.dart';
import '../models/units/military/spec_unit.dart';
import '../models/units/unit.dart';
import '../models/units/unit_spec.dart';
import 'action_result.dart';
import 'naval_rules.dart';
import 'objectives/objective_library.dart';
import 'research_rules.dart';

/// Stage 16's deterministic conversion of an existing unit to its direct successor.
class UnitUpgradeRules {
  UnitUpgradeRules._();
  static const int baseReach = 2;

  static Map<ResourceType, int> listCost(UnitType type) {
    if (Barracks.unitTypeCosts.containsKey(type)) return Barracks.unitTypeCosts[type]!;
    if (Harbour.costs.containsKey(type)) return Harbour.costs[type]!;
    if (Airfield.costs.containsKey(type)) return Airfield.costs[type]!;
    if (MissileSilo.costs.containsKey(type)) return MissileSilo.costs[type]!;
    return type == UnitType.mercenary ? CityCenter.mercenaryCost : const {};
  }

  /// Half of what the successor costs more in each resource, rounded up. When it costs more in none, a tenth of its list
  /// price: no upgrade is free.
  static Map<ResourceType, int> price(UnitType from, UnitType to) {
    final a = listCost(from), b = listCost(to);
    final out = <ResourceType, int>{};
    for (final r in ResourceType.values) {
      final d = (b[r] ?? 0) - (a[r] ?? 0);
      if (d > 0) out[r] = (d + 1) ~/ 2;
    }
    return out.isNotEmpty ? out : b.map((r, v) => MapEntry(r, (v + 9) ~/ 10));
  }

  static ActionError? check(GameState state, String playerId, String unitId) {
    final unit = GameState.unitById(state.units, unitId);
    if (unit == null) return ActionError.unitNotFound;
    if (unit.ownerID != playerId) return ActionError.notOwner;
    final next = unit.spec.successor;
    if (next == null) return ActionError.wrongUnitType;
    if (state.isEmbarked(unitId)) return ActionError.embarked;
    if (ObjectiveLibrary.bindsType(state, unit.type)) return ActionError.missionLocked;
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

  /// Whether [type] has left the list of [trainer]: its successor is trained there and researched (with
  /// [UnitSpec.retiresWith]: that type as well), and no mission counts [type]. Training it stays legal.
  static bool replacedIn(GameState state, String playerId, UnitTrainer trainer, UnitType type) {
    if (trainer is CityCenter) {
      // A city hires along its own list, which leaves out the machine-gun team between musketeer and carrier.
      final at = CityCenter.hired.indexOf(type);
      return at >= 0 && CityCenter.hired.skip(at + 1).any((t) => ResearchRules.canTrainAt(state, playerId, trainer, t)) &&
          !ObjectiveLibrary.needsType(state, type);
    }
    final spec = UnitSpecs.of(type), next = spec.successor;
    return next != null &&
        trainer.canTrainUnit(next) &&
        ResearchRules.canTrainAt(state, playerId, trainer, next) &&
        (spec.retiresWith == null || ResearchRules.canTrain(state, playerId, spec.retiresWith!)) &&
        !ObjectiveLibrary.needsType(state, type);
  }

  /// Whether a list of what [trainer] trains shows [type]. What is not researched yet is shown too (with its reason), but
  /// a city names only the newest infantry it can hire.
  static bool offeredIn(GameState state, String playerId, UnitTrainer trainer, UnitType type) {
    if (replacedIn(state, playerId, trainer, type)) return false;
    return trainer is! CityCenter || type == UnitType.mercenary || !CityCenter.hired.contains(type) ||
        ResearchRules.canTrainAt(state, playerId, trainer, type);
  }

  /// Keep the original preference slot even when several generations are hidden.
  static UnitType trainingChoice(GameState state, String playerId, UnitTrainer trainer, UnitType type) {
    while (replacedIn(state, playerId, trainer, type)) {
      type = trainer is CityCenter ? CityCenter.hired[CityCenter.hired.indexOf(type) + 1] : UnitSpecs.of(type).successor!;
    }
    return type;
  }

  /// The full health a unit of [type] has after its upgrade, with the bonuses of [playerId].
  static int healthOf(GameState state, String playerId, UnitType type) =>
      (UnitSpecs.of(type).health * (1 + ResearchRules.healthBonus(state, playerId, type))).round();

  static ActionResult upgrade(GameState state, String playerId, String unitId) {
    final error = check(state, playerId, unitId);
    if (error != null) return ActionResult.fail(state, error);
    final old = GameState.unitById(state.units, unitId)!;
    final next = old.spec.successor!;
    final spec = UnitSpecs.of(next);
    final max = healthOf(state, playerId, next);
    final current = (old.currentHealth * max ~/ old.maxHealth).clamp(1, max);
    final oldCombat = old.combatCapability;
    final Unit replacement;
    if (oldCombat == null) {
      // An unarmed aircraft stays one.
      replacement = CivilianBoat(id: old.id, type: next, position: old.position,
          maxActions: spec.actions, actionsLeft: 0, halfPoint: false,
          isSelected: old.isSelected, maxHealth: max, currentHealth: current,
          creationTurn: old.creationTurn, hasBuiltSomething: old.hasBuiltSomething, ownerID: old.ownerID);
    } else {
      final combat = oldCombat.copyWith(
        attackValue: spec.attack,
        defenseValue: spec.defense,
        attackRange: spec.range,
        maxHealth: max,
        currentHealth: current,
      );
      replacement = SpecUnit(id: old.id, type: next, position: old.position,
          maxActions: spec.actions, actionsLeft: 0, halfPoint: false,
          isSelected: old.isSelected, combatCapability: combat,
          creationTurn: old.creationTurn, hasBuiltSomething: old.hasBuiltSomething, ownerID: old.ownerID);
    }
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
        if (trainer.canTrainUnit(next) && ResearchRules.canTrainAt(state, playerId, trainer, next)) return true;
      }
    }
    return false;
  }
}
