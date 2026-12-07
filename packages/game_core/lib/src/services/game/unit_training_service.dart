import 'package:game_core/src/commands/commands.dart';
import 'package:game_core/src/models/units/unit.dart';
import 'package:game_core/src/rules/rules.dart';
import 'package:game_core/src/services/game/base_game_service.dart';
import 'package:game_core/src/services/game/game_state_notifier.dart';

class UnitTrainingService extends BaseGameService {
  UnitTrainingService(GameStateNotifier notifier) : super(notifier);

  /// Trains [unitType] in the selected building.
  ActionResult trainUnit(UnitType unitType) {
    final buildingId = selection.buildingId;
    if (buildingId == null) return ActionResult.fail(state, ActionError.buildingNotFound);
    return trainUnitIn(buildingId, unitType);
  }

  /// Trains [unitType] in an explicit building, independent of the selection.
  ActionResult trainUnitIn(String buildingId, UnitType unitType) {
    final result = dispatch(TrainUnit(state.currentPlayerId, buildingId, unitType));
    if (result.ok) setSelection(selection.withoutUnitToTrain());
    return result;
  }
}
