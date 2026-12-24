import 'package:game_core/src/services/game/selection.dart';
import 'package:riverpod/riverpod.dart';
import 'package:game_core/src/models/buildings/building.dart';
import 'package:game_core/src/models/map/position.dart';
import 'package:game_core/src/models/units/unit.dart';
import 'package:game_core/src/services/game/base_game_service.dart';
import 'package:game_core/src/models/engine_log.dart';
import '../../models/same_sort.dart';

// Create a controller typedef to avoid dependencies on app code
typedef JumpToPositionCallback = void Function(Position position);

// GameMapController interface
class GameMapController {
  final JumpToPositionCallback? jumpToPosition;
  
  GameMapController({this.jumpToPosition});
}

// Provider to access the controller
final gameMapControllerProvider = StateProvider<GameMapController?>((ref) => null);

class CameraService extends BaseGameService {
  final Ref _ref;

  CameraService(super.notifier, this._ref);

  void moveCamera(Position newPosition) {
    updateState(state.copyWith(cameraPosition: newPosition));
  }

  Position? getFirstCityPosition() {
    final cityCenters = state.buildings.where(
      (building) => building.type == BuildingType.cityCenter
    ).toList();
    
    if (cityCenters.isNotEmpty) {
      return cityCenters.first.position;
    }
    
    return null;
  }

  Position? getFirstSettlerPosition() {
    // Get current player's settlers
    final currentPlayerSettlers = state.currentPlayerUnits.where(
      (unit) => unit.type == UnitType.settler
    ).toList();
    
    if (currentPlayerSettlers.isNotEmpty) {
      return currentPlayerSettlers.first.position;
    }
    
    return null;
  }

  void jumpToFirstCity() {
    final firstCityPosition = getFirstCityPosition();
    if (firstCityPosition == null) return;
    
    moveCamera(firstCityPosition);
    
    final cityCenters = state.buildings.where(
      (building) => building.type == BuildingType.cityCenter
    ).toList();
    
    if (cityCenters.isNotEmpty) {
      _selectBuilding(cityCenters.first.id);
      _jumpCameraToPosition(firstCityPosition);
    }
  }

  void jumpToFirstSettler() {
    final firstSettlerPosition = getFirstSettlerPosition();
    if (firstSettlerPosition == null) return;
    
    moveCamera(firstSettlerPosition);
    
    // Get current player's settlers
    final currentPlayerSettlers = state.currentPlayerUnits.where(
      (unit) => unit.type == UnitType.settler
    ).toList();
    
    if (currentPlayerSettlers.isNotEmpty) {
      _selectUnit(currentPlayerSettlers.first.id);
      _jumpCameraToPosition(firstSettlerPosition);
    }
  }

  /// Jumps the camera to the nearest city that belongs to another player.
  void jumpToEnemyHeadquarters() {
    final from = getFirstCityPosition() ?? state.cameraPosition;
    final enemyCities = state.buildings
        .where((b) => b.type == BuildingType.cityCenter && b.ownerID != state.currentPlayerId)
        .toList();
    if (enemyCities.isEmpty) return;
    enemyCities.sortSame((a, b) =>
        a.position.manhattanDistance(from).compareTo(b.position.manhattanDistance(from)));
    final target = enemyCities.first.position;
    moveCamera(target);
    _jumpCameraToPosition(target);
  }

  void _selectBuilding(String buildingId) =>
      setSelection(Selection.none.withBuilding(buildingId));

  void _selectUnit(String unitId) => setSelection(Selection.none.withUnit(unitId));

  void _jumpCameraToPosition(Position position) {
    final controller = _ref.read(gameMapControllerProvider);
    final jump = controller?.jumpToPosition;
    if (jump != null) {
      jump(position);
    } else {
      engineLog('GameMap controller not initialized or jumpToPosition is null');
    }
  }
}
