import 'package:game_core/src/commands/commands.dart';
import 'package:game_core/src/models/buildings/building.dart';
import 'package:game_core/src/models/map/position.dart';
import 'package:game_core/src/rules/rules.dart';
import 'package:game_core/src/services/game/base_game_service.dart';
import 'package:game_core/src/services/game/game_state_notifier.dart';

/// Selection-based entry points for building-related actions. The game rules
/// live in the rule layer and are reached through commands; this class only
/// resolves the current selection and the acting player.
class BuildingService extends BaseGameService {
  BuildingService(GameStateNotifier notifier) : super(notifier);

  String get _player => state.currentPlayerId;

  ActionResult buildBuilding(Position position) {
    final type = selection.buildingToBuild;
    if (type == null) return ActionResult.fail(state, ActionError.cannotBuildHere);
    final result = dispatch(BuildAt(_player, type, position));
    if (result.ok) setSelection(selection.withoutBuildingToBuild());
    return result;
  }

  ActionResult foundCity() =>
      _withSelectedUnit((unitId) => dispatch(FoundCity(_player, unitId)));

  /// Builds [type] with the selected unit on its own tile.
  ActionResult buildWithSelectedUnit(BuildingType type) =>
      _withSelectedUnit((unitId) => dispatch(BuildWithUnit(_player, unitId, type)));

  ActionResult harvestResource() =>
      _withSelectedUnit((unitId) => dispatch(Harvest(_player, unitId)));

  ActionResult upgradeBuilding() =>
      _withSelectedBuilding((id) => dispatch(UpgradeBuilding(_player, id)));

  /// The selected university starts researching [techId].
  ActionResult startResearch(String techId) =>
      _withSelectedBuilding((id) => dispatch(StartResearch(_player, id, techId)));

  /// The selected minelayer lays a mine where it is.
  ActionResult layMine() => _withSelectedUnit((id) => dispatch(LayMine(_player, id)));

  /// The selected unit builds a sea barrier or a dam on the water tile [target].
  ActionResult buildOnWater(BuildingType type, Position target) =>
      _withSelectedUnit((id) => dispatch(BuildOnWater(_player, id, type, target)));

  /// The selected architect tears down the own building it stands on.
  ActionResult demolish() => _withSelectedUnit((id) => dispatch(Demolish(_player, id)));

  ActionResult repairWall() =>
      _withSelectedBuilding((id) => dispatch(RepairWall(_player, id)));

  ActionResult _withSelectedUnit(ActionResult Function(String unitId) action) {
    final id = selection.unitId;
    if (id == null) return ActionResult.fail(state, ActionError.unitNotFound);
    return action(id);
  }

  ActionResult _withSelectedBuilding(ActionResult Function(String id) action) {
    final id = selection.buildingId;
    if (id == null) return ActionResult.fail(state, ActionError.buildingNotFound);
    return action(id);
  }
}
