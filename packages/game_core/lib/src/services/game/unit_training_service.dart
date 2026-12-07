import 'package:game_core/src/models/units/unit.dart';
import 'package:game_core/src/rules/rules.dart';
import 'package:game_core/src/services/game/base_game_service.dart';
import 'package:game_core/src/services/game/game_state_notifier.dart';

class UnitTrainingService extends BaseGameService {
  UnitTrainingService(GameStateNotifier notifier) : super(notifier);

  /// Trains [unitType] in the selected building.
  ActionResult trainUnit(UnitType unitType) {
    final buildingId = state.selectedBuildingId;
    if (buildingId == null) return ActionResult.fail(state, ActionError.buildingNotFound);
    return trainUnitIn(buildingId, unitType);
  }

  /// Trains [unitType] in an explicit building, independent of the selection.
  ActionResult trainUnitIn(String buildingId, UnitType unitType) =>
      apply((s) => TrainingRules.trainUnit(s, s.currentPlayerId, buildingId, unitType));
}
