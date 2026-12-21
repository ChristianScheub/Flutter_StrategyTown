import 'package:game_core/src/commands/commands.dart';
import 'package:game_core/src/models/buildings/building.dart';
import 'package:game_core/src/models/map/position.dart';
import 'package:game_core/src/models/units/unit.dart';
import 'package:game_core/src/rules/rules.dart';
import 'package:game_core/src/services/game/base_game_service.dart';
import 'package:game_core/src/services/game/game_state_notifier.dart';
import 'package:game_core/src/services/game/selection.dart';

/// Translates UI-style interaction (pick a unit, tap a tile) into selection
/// changes and rule calls.
class SelectionService extends BaseGameService {
  SelectionService(GameStateNotifier notifier) : super(notifier);

  void selectUnit(String unitId) => setSelection(Selection.none.withUnit(unitId));

  void selectBuilding(String buildingId) =>
      setSelection(Selection.none.withBuilding(buildingId));

  void selectUnitForDetails(String unitId) => selectUnit(unitId);

  /// With a unit selected, tapping a tile attacks or moves; otherwise it
  /// selects the tile.
  void selectTile(Position position) {
    final unit = selectedUnit;
    if (unit != null) {
      // A passenger steps off onto the land beside its boat.
      if (state.isEmbarked(unit.id)) {
        if (MovementRules.validMoves(state, unit).contains(position)) {
          dispatch(Disembark(state.currentPlayerId, unit.id, position));
        }
        return;
      }
      // A nuclear launch comes through an explicit attack order after confirmation.
      if (!unit.spec.nuclearBlast && CombatRules.canAttack(state, unit, position)) {
        dispatch(Attack(state.currentPlayerId, unit.id, position));
        return;
      }
      // A land unit next to a boat steps on board.
      final boat = MovementRules.boardableBoat(state, unit, position);
      if (boat != null) {
        dispatch(Embark(state.currentPlayerId, unit.id, boat.id));
        return;
      }
      if (MovementRules.isValidMove(state, unit, position)) {
        dispatch(MoveUnit(state.currentPlayerId, unit.id, position, covert: MovementRules.continuesCovertly(state, unit)));
        return;
      }
      if (unit.position == position) return;
    }
    setSelection(Selection.none.withTile(position));
  }

  void clearSelection() => setSelection(Selection.none);

  void selectBuildingToBuild(BuildingType type) =>
      setSelection(selection.withBuildingToBuild(type));

  void selectUnitToTrain(UnitType type) =>
      setSelection(selection.withUnitToTrain(type));
}
