import 'package:game_core/src/models/buildings/building.dart';
import 'package:game_core/src/models/game/game_state.dart';
import 'package:game_core/src/models/map/position.dart';
import 'package:game_core/src/rules/rules.dart';
import 'package:game_core/src/services/game/base_game_service.dart';
import 'package:game_core/src/services/game/game_state_notifier.dart';

/// Selection-based entry points for building-related actions. The game rules
/// live in [BuildRules] and [HarvestRules]; this class only resolves the
/// current selection and the acting player.
class BuildingService extends BaseGameService {
  BuildingService(GameStateNotifier notifier) : super(notifier);

  ActionResult buildBuilding(Position position) {
    final type = selection.buildingToBuild;
    if (type == null) return ActionResult.fail(state, ActionError.cannotBuildHere);
    final result = apply((s) => BuildRules.buildAt(s, s.currentPlayerId, type, position));
    if (result.ok) setSelection(selection.withoutBuildingToBuild());
    return result;
  }

  ActionResult foundCity() => _withSelectedUnit(
      (s, unitId) => BuildRules.foundCity(s, s.currentPlayerId, unitId));

  /// Builds [type] with the selected unit on its own tile.
  ActionResult buildWithSelectedUnit(BuildingType type) => _withSelectedUnit(
      (s, unitId) => BuildRules.buildWithUnit(s, s.currentPlayerId, unitId, type));

  ActionResult harvestResource() => _withSelectedUnit(
      (s, unitId) => HarvestRules.harvest(s, s.currentPlayerId, unitId));

  ActionResult upgradeBuilding() {
    final id = selection.buildingId;
    if (id == null) return ActionResult.fail(state, ActionError.buildingNotFound);
    return apply((s) => BuildRules.upgradeBuilding(s, s.currentPlayerId, id));
  }

  ActionResult repairWall() {
    final id = selection.buildingId;
    if (id == null) return ActionResult.fail(state, ActionError.buildingNotFound);
    return apply((s) => BuildRules.repairWall(s, s.currentPlayerId, id));
  }

  ActionResult _withSelectedUnit(
      ActionResult Function(GameState state, String unitId) rule) {
    final id = selection.unitId;
    if (id == null) return ActionResult.fail(state, ActionError.unitNotFound);
    return apply((s) => rule(s, id));
  }
}
