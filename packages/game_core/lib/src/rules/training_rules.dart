import '../models/buildings/building.dart';
import '../models/buildings/building_abilities.dart';
import '../models/buildings/missile_silo.dart';
import '../models/game/game_state.dart';
import '../models/units/unit.dart';
import '../models/units/unit_factory.dart';
import '../models/units/unit_spec.dart';
import '../services/score_service.dart';
import 'action_result.dart';
import 'naval_rules.dart';
import 'research_rules.dart';
import 'rule_helpers.dart';

class TrainingRules {
  TrainingRules._();

  static bool hasMissileCapacity(GameState state, String playerId) {
    final silos = state.buildings.where((b) => b is MissileSilo && b.ownerID == playerId).length;
    final missiles = state.units.where((u) => u.spec.expendable && u.ownerID == playerId).length;
    return missiles < MissileSilo.missileCapacity * silos;
  }

  static bool hasManhattanProject(GameState state, String playerId) =>
      state.buildings.any((b) => b.ownerID == playerId && b.type == BuildingType.manhattanProject);

  /// Trains a [unitType] in the given building and pays its cost.
  static ActionResult trainUnit(
      GameState state, String playerId, String buildingId, UnitType unitType) {
    final (building, err) = RuleLookup.ownedBuilding(state, playerId, buildingId);
    if (building == null) return ActionResult.fail(state, err!);
    if (building is! UnitTrainer) return ActionResult.fail(state, ActionError.cannotTrain);
    final trainer = building as UnitTrainer;
    if (!trainer.canTrainUnit(unitType)) {
      return ActionResult.fail(state, ActionError.cannotTrain);
    }
    if (!ResearchRules.canTrain(state, playerId, unitType)) {
      return ActionResult.fail(state, ActionError.notResearched);
    }
    if (UnitSpecs.of(unitType).nuclearBlast && !hasManhattanProject(state, playerId)) {
      return ActionResult.fail(state, ActionError.wonderMissing);
    }
    if (building is MissileSilo && !hasMissileCapacity(state, playerId)) {
      return ActionResult.fail(state, ActionError.siloLimit);
    }
    final cost = ResearchRules.trainingCost(state, playerId, trainer, unitType);
    final resources = state.getPlayerResources(playerId);
    for (final entry in cost.entries) {
      if (entry.value > 0 && !resources.hasEnough(entry.key, entry.value)) {
        return ActionResult.fail(state, ActionError.notEnoughResources);
      }
    }
    // Boats are launched on a free water tile beside the building, never on
    // the land tile of the harbour itself.
    final spawn = UnitFactory.createUnit(unitType, building.position, ownerID: playerId).isNaval
        ? NavalRules.spawnTile(state, building.position, playerId)
        : building.position;
    if (spawn == null) {
      return ActionResult.fail(
          state, NavalRules.seaIsClosed(state, building.position, playerId) ? ActionError.borderClosed : ActionError.noSpawnTile);
    }
    var paid = resources;
    for (final entry in cost.entries) {
      if (entry.value > 0) paid = paid.subtract(entry.key, entry.value);
    }
    final unit = ResearchRules.shapeNewUnit(state, playerId,
        UnitFactory.createUnit(unitType, spawn, ownerID: playerId),
        trainedAt: building.position);
    final next = state
        .updatePlayerResources(playerId, paid)
        .copyWith(units: [...state.units, unit]);
    return ActionResult.ok(ScoreService.addUnitTrainingPoints(next, playerId));
  }
}
