import 'package:game_core/src/models/buildings/building.dart';
import 'package:game_core/src/models/map/position.dart';
import 'package:game_core/src/models/units/unit.dart';
import 'package:game_core/src/rules/rules.dart';
import 'package:game_core/src/models/combat/combat_helper.dart';
import 'package:game_core/src/services/game/base_game_service.dart';
import 'package:game_core/src/services/game/game_state_notifier.dart';

class SelectionService extends BaseGameService {
  SelectionService(GameStateNotifier notifier) : super(notifier);

  void selectUnit(String unitId) {
    updateState(state.copyWith(
      selectedUnitId: unitId,
      selectedBuildingId: null,
      selectedTilePosition: null,
      buildingToBuild: null,
      unitToTrain: null,
    ));
  }

  void selectBuilding(String buildingId) {
    updateState(state.copyWith(
      selectedUnitId: null,
      selectedBuildingId: buildingId,
      selectedTilePosition: null,
      buildingToBuild: null,
      unitToTrain: null,
    ));
  }

  void selectTile(Position position) {
    // Check if we should attack or move
    if (state.selectedUnitId != null && selectedUnit != null) {
      final selectedUnit = this.selectedUnit!;
      
      // Check for enemy attack
      if (state.enemyFaction != null && 
          CombatHelper.canAttackEnemyAt(state, selectedUnit, position)) {
        _handleAttack(position);
        return;
      }
      
      // Check for movement
      if (state.isValidMovePosition(position)) {
        _handleMovement(position);
        return;
      }
      
      // Keep unit selected if clicking on its own position
      if (selectedUnit.position == position) {
        return;
      }
    }

    // Default tile selection
    updateState(state.copyWith(
      selectedTilePosition: position,
      selectedUnitId: null,
      selectedBuildingId: null,
      buildingToBuild: null,
      unitToTrain: null,
    ));
  }

  void clearSelection() {
    updateState(state.copyWith(
      selectedUnitId: null,
      selectedBuildingId: null,
      selectedTilePosition: null,
      buildingToBuild: null,
      unitToTrain: null,
    ));
  }

  void selectBuildingToBuild(BuildingType type) {
    // copyWith clears the selection unless it is passed again, so keep it.
    updateState(state.copyWith(
      selectedUnitId: state.selectedUnitId,
      buildingToBuild: type,
    ));
  }

  void selectUnitToTrain(UnitType type) {
    // copyWith clears the selection unless it is passed again, so keep it.
    updateState(state.copyWith(
      selectedBuildingId: state.selectedBuildingId,
      unitToTrain: type,
    ));
  }

  void selectUnitForDetails(String unitId) {
    updateState(state.copyWith(
      selectedUnitId: unitId,
      selectedBuildingId: null,
      selectedTilePosition: null,
      buildingToBuild: null,
      unitToTrain: null,
    ));
  }

  void _handleAttack(Position targetPosition) {
    final unit = selectedUnit;
    if (unit == null || !CombatHelper.canAttackEnemyAt(state, unit, targetPosition)) {
      return;
    }
    
    final updatedState = CombatHelper.attackEnemyAt(state, unit, targetPosition);
    updateState(updatedState);
  }

  void _handleMovement(Position newPosition) {
    final unit = selectedUnit;
    if (unit == null) return;
    apply((s) => MovementRules.moveUnit(s, s.currentPlayerId, unit.id, newPosition));
  }
}
