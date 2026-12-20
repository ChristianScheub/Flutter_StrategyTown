import 'package:game_core/src/rules/rules.dart';
import 'package:game_core/src/commands/commands.dart';
import 'package:riverpod/riverpod.dart';
import 'package:game_core/src/models/game/game_state.dart';
import 'package:game_core/src/models/buildings/building.dart';
import 'package:game_core/src/models/units/unit.dart';
import 'package:game_core/src/models/map/position.dart';
import 'package:game_core/src/services/game/game_state_notifier.dart';
import 'package:game_core/src/agents/rule_based/ai_difficulty.dart';

/// Service für Spielaktionen
/// Stellt eine vereinfachte API für alle Spielaktionen zur Verfügung
class GameActionService {
  final Ref _ref;
  
  GameActionService(this._ref);
  
  GameStateNotifier get _gameNotifier => _ref.read(gameStateProvider.notifier);
  GameState get _currentState => _ref.read(gameStateProvider);
  
  /// Wählt eine Einheit aus (nur wenn sie dem aktuellen Spieler gehört)
  void selectUnit(String unitId) {
    print('GameActionService.selectUnit called with ID: $unitId');
    print('Current player ID: "${_currentState.currentPlayerId}"');
    print('Available players: ${_currentState.playerManager.playerIds}');
    
    // First, try to find the unit by ID in ALL units (regardless of owner)
    Unit? unit = _currentState.units.where((u) => u.id == unitId).firstOrNull;
    
    if (unit != null) {
      print('🚶 Unit found in global list: ${unit.type}');
      print('🚶 Unit owner ID: "${unit.ownerID}"');
      print('🚶 Unit owner ID length: ${unit.ownerID.length}');
      print('🚶 Current player ID: "${_currentState.currentPlayerId}"');
      print('🚶 Current player ID length: ${_currentState.currentPlayerId.length}');
    }
    
    // Now check if it belongs to any modern player
    Unit? ownedUnit;
    for (final playerId in _currentState.playerManager.playerIds) {
      print('Checking player: "$playerId"');
      final playerUnits = _currentState.getUnitsByOwner(playerId);
      print('Player $playerId has ${playerUnits.length} units');
      
      ownedUnit = playerUnits.where((u) => u.id == unitId).firstOrNull;
      if (ownedUnit != null) {
        print('Unit found in player units: ${ownedUnit.type}');
        break;
      }
    }
    
    // Use the unit from global list for ownership check
    unit = ownedUnit ?? unit;
    
    // Prüfe, ob die Einheit dem aktuellen Spieler gehört
    if (unit == null) {
      print('Kann Einheit $unitId nicht auswählen: Einheit existiert nicht');
      return;
    }

    if (unit.ownerID != _currentState.currentPlayerId) {
      print('Einheit gehört nicht dem aktuellen Spieler, aber Details werden angezeigt.');
      _gameNotifier.selectUnitForDetails(unit.id);
      return;
    }

    // Einheit gehört dem aktuellen Spieler, Auswahl erlauben
    _gameNotifier.selectUnit(unit.id);
  }

  /// Wählt ein Gebäude aus (nur wenn es dem aktuellen Spieler gehört)
  void selectBuilding(String buildingId) {
    print('GameActionService.selectBuilding called with ID: $buildingId');
    print('Current player ID: "${_currentState.currentPlayerId}"');
    print('Available players: ${_currentState.playerManager.playerIds}');
    
    // First, try to find the building by ID in ALL buildings (regardless of owner)
    Building? building = _currentState.buildings.where((b) => b.id == buildingId).firstOrNull;
    
    if (building != null) {
      print('🏢 Building found in global list: ${building.displayName}');
      print('🏢 Building owner ID: "${building.ownerID}"');
      print('🏢 Building owner ID length: ${building.ownerID.length}');
      print('🏢 Current player ID: "${_currentState.currentPlayerId}"');
      print('🏢 Current player ID length: ${_currentState.currentPlayerId.length}');
    }
    
    // Now check if it belongs to any modern player
    Building? ownedBuilding;
    for (final playerId in _currentState.playerManager.playerIds) {
      print('Checking player: "$playerId"');
      final playerBuildings = _currentState.getBuildingsByOwner(playerId);
      print('Player $playerId has ${playerBuildings.length} buildings');
      
      ownedBuilding = playerBuildings.where((b) => b.id == buildingId).firstOrNull;
      if (ownedBuilding != null) {
        print('Building found in player buildings: ${ownedBuilding.displayName}');
        break;
      }
    }
    
    // Use the building from global list for ownership check
    building = ownedBuilding ?? building;
    
    // Prüfe, ob das Gebäude dem aktuellen Spieler gehört
    if (building == null || building.ownerID != _currentState.currentPlayerId) {
      if (building != null) {
        print('🚨 Building owner ID: "${building.ownerID}"');
        print('🚨 Current player ID: "${_currentState.currentPlayerId}"');
        print('🚨 String length check - Building: ${building.ownerID.length}, Current: ${_currentState.currentPlayerId.length}');
      }
      print('Kann Gebäude $buildingId nicht auswählen: gehört nicht dem aktuellen Spieler');
      return;
    }
    
    print('Selecting building: ${building.displayName}');
    _gameNotifier.selectBuilding(buildingId);
  }
  
  /// Wählt eine Kachel aus
  void selectTile(Position position) {
    _gameNotifier.selectTile(position);
  }
  
  /// Hebt die Auswahl auf
  void clearSelection() {
    _gameNotifier.clearSelection();
  }
  
  /// Moves a unit (stateless: no selection involved).
  bool moveUnit(String unitId, Position targetPosition) {
    return _gameNotifier
        .dispatch(MoveUnit(_currentState.currentPlayerId, unitId, targetPosition))
        .ok;
  }
  
  /// Baut ein Gebäude an einer Position
  bool buildBuilding(BuildingType buildingType, Position position) {
    try {
      // Gebäude zum Bauen auswählen
      _gameNotifier.selectBuildingToBuild(buildingType);
      
      // Position für den Bau auswählen
      return _gameNotifier.buildBuilding(position).ok;
    } catch (e) {
      print('Fehler beim Bauen des Gebäudes: $e');
      return false;
    }
  }
  
  /// Trains a unit in a building (stateless: no selection involved).
  bool trainUnit(UnitType unitType, String buildingId) {
    return _gameNotifier.trainUnitIn(buildingId, unitType).ok;
  }
  
  /// Attacks the hostile unit or building at [targetPosition] (stateless).
  bool attackTarget(String attackerUnitId, Position targetPosition) {
    return _gameNotifier
        .dispatch(Attack(_currentState.currentPlayerId, attackerUnitId, targetPosition))
        .ok;
  }
  
  /// Gründet eine Stadt mit der ausgewählten Einheit
  bool foundCity() {
    try {
      return _gameNotifier.foundCity().ok;
    } catch (e) {
      print('Fehler beim Gründen der Stadt: $e');
      return false;
    }
  }
  
  /// Erntet Ressourcen mit der ausgewählten Einheit
  bool harvestResource() {
    try {
      return _gameNotifier.harvestResource().ok;
    } catch (e) {
      print('Fehler beim Ernten der Ressourcen: $e');
      return false;
    }
  }
  
  /// The AI level in play, by name (veryEasy, easy, ...).
  String get aiDifficulty => AiDifficulty.of(_gameNotifier.aiProfile).name;

  /// The level one AI player plays on, by name.
  String aiDifficultyOf(String playerId) =>
      AiDifficulty.of(_gameNotifier.aiProfileOf(playerId)).name;

  /// Gives one AI player its own level. Levels that are not built yet are refused.
  bool setAiDifficultyFor(String playerId, String name) {
    final level = AiDifficulty.byName(name);
    if (level == null || !level.available) return false;
    _gameNotifier.setAiPlayerProfile(playerId, level.profile);
    return true;
  }

  /// Switches the AI level. Levels that are not built yet are refused.
  bool setAiDifficulty(String name) {
    final level = AiDifficulty.byName(name);
    if (level == null || !level.available) return false;
    _gameNotifier.setAiProfile(level.profile);
    return true;
  }

  /// The selected university starts researching [techId].
  bool startResearch(String techId) {
    try {
      return _gameNotifier.startResearch(techId).ok;
    } catch (e) {
      print('Error starting research: $e');
      return false;
    }
  }

  /// Repariert eine Mauer
  bool repairWall() {
    try {
      return _gameNotifier.repairWall().ok;
    } catch (e) {
      print('Fehler beim Reparieren der Mauer: $e');
      return false;
    }
  }
  
  /// Verbessert ein Gebäude
  bool upgradeBuilding() {
    try {
      return _gameNotifier.upgradeBuilding().ok;
    } catch (e) {
      print('Fehler beim Verbessern des Gebäudes: $e');
      return false;
    }
  }
  
  /// The computer logic of the level [levelName] (and the play style [doctrine],
  /// null: the level's own) plays the turn of [playerId], as for a computer
  /// player. False for a level that is unknown or not built yet.
  bool playSide(String playerId, String levelName, {String? doctrine}) {
    final level = AiDifficulty.byName(levelName);
    if (level == null || !level.available) return false;
    final profile = doctrine == null || !level.allowsPlaystyle
        ? level.profile
        : level.profile.copyWith(fixedDoctrine: doctrine);
    _gameNotifier.playSide(playerId, profile);
    return true;
  }

  /// The human plays [playerId] again (the computer logic is forgotten).
  void releaseSide(String playerId) => _gameNotifier.releaseSide(playerId);

  /// Beendet den aktuellen Zug
  void endTurn() {
    _gameNotifier.nextTurn();
  }

  /// Like [endTurn], in steps that leave the screen time to draw.
  Future<void> endTurnAsync() => _gameNotifier.nextTurnAsync();
  
  /// Springt zur ersten Stadt
  void jumpToFirstCity() {
    _gameNotifier.jumpToFirstCity();
  }
  
  /// Springt zum feindlichen Hauptquartier
  void jumpToEnemyHeadquarters() {
    _gameNotifier.jumpToEnemyHeadquarters();
  }
  
  /// Springt zum ersten Siedler
  void jumpToFirstSettler() {
    _gameNotifier.jumpToFirstSettler();
  }
  
  /// Builds with a specific unit at [position]: walks there first if needed.
  bool buildWithUnit(String unitId, BuildingType buildingType, Position position) {
    final player = _currentState.currentPlayerId;
    final unit = _currentState.units.where((u) => u.id == unitId).firstOrNull;
    if (unit == null) return false;
    if (unit.position != position &&
        !_gameNotifier.dispatch(MoveUnit(player, unitId, position)).ok) {
      return false;
    }
    final isUnitBuildable = BuildRules.unitBuildableTypes.contains(buildingType);
    final command = isUnitBuildable
        ? BuildWithUnit(player, unitId, buildingType)
        : BuildAt(player, buildingType, position);
    return _gameNotifier.dispatch(command).ok;
  }
}
