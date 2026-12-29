import 'package:game_core/src/rules/rules.dart';
import 'package:game_core/src/commands/commands.dart';
import 'package:riverpod/riverpod.dart';
import 'package:game_core/src/models/game/game_state.dart';
import 'package:game_core/src/models/buildings/building.dart';
import 'package:game_core/src/models/units/unit.dart';
import 'package:game_core/src/models/map/position.dart';
import 'package:game_core/src/services/game/game_state_notifier.dart';
import 'package:game_core/src/models/ai/ai_difficulty.dart';
import 'package:game_core/src/models/ai/ai_setting.dart';
import 'package:game_core/src/services/game/default_players.dart';
import 'package:game_core/src/scenario/kit.dart';
import 'package:game_core/src/models/engine_log.dart';

/// Service für Spielaktionen
/// Stellt eine vereinfachte API für alle Spielaktionen zur Verfügung
class GameActionService {
  final Ref _ref;
  
  GameActionService(this._ref);
  
  GameStateNotifier get _gameNotifier => _ref.read(gameStateProvider.notifier);
  GameState get _currentState => _ref.read(gameStateProvider);
  
  /// Wählt eine Einheit aus (nur wenn sie dem aktuellen Spieler gehört)
  void selectUnit(String unitId) {
    final unit = _currentState.units.where((u) => u.id == unitId).firstOrNull;
    if (unit == null) {
      engineLog('Kann Einheit $unitId nicht auswählen: Einheit existiert nicht');
      return;
    }

    if (unit.ownerID != _currentState.currentPlayerId) {
      // Einheit gehört nicht dem aktuellen Spieler, aber Details werden angezeigt.
      _gameNotifier.selectUnitForDetails(unit.id);
      return;
    }

    // Einheit gehört dem aktuellen Spieler, Auswahl erlauben
    _gameNotifier.selectUnit(unit.id);
  }

  /// Wählt ein Gebäude aus (nur wenn es dem aktuellen Spieler gehört)
  void selectBuilding(String buildingId) {
    final building = _currentState.buildings.where((b) => b.id == buildingId).firstOrNull;
    if (building == null || building.ownerID != _currentState.currentPlayerId) {
      engineLog('Kann Gebäude $buildingId nicht auswählen: gehört nicht dem aktuellen Spieler');
      return;
    }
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
      engineLog('Fehler beim Bauen des Gebäudes: $e');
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
      engineLog('Fehler beim Gründen der Stadt: $e');
      return false;
    }
  }
  
  /// Erntet Ressourcen mit der ausgewählten Einheit
  bool harvestResource() {
    try {
      return _gameNotifier.harvestResource().ok;
    } catch (e) {
      engineLog('Fehler beim Ernten der Ressourcen: $e');
      return false;
    }
  }
  
  /// The AI level in play, by name (veryEasy, easy, ...).
  String get aiDifficulty => _gameNotifier.aiProfile.level.name;

  /// The level one AI player plays on, by name.
  String aiDifficultyOf(String playerId) =>
      _gameNotifier.aiProfileOf(playerId).level.name;

  /// Gives one AI player its own level. Levels that are not built yet are refused.
  bool setAiDifficultyFor(String playerId, String name) {
    final level = AiDifficulty.byName(name);
    if (level == null || !level.available) return false;
    _gameNotifier.setAiPlayerSetting(playerId, AiSetting(level));
    return true;
  }

  /// Switches the AI level. Levels that are not built yet are refused.
  bool setAiDifficulty(String name) {
    final level = AiDifficulty.byName(name);
    if (level == null || !level.available) return false;
    _gameNotifier.setAiSetting(AiSetting(level));
    return true;
  }

  /// The selected university starts researching [techId].
  bool startResearch(String techId) {
    try {
      return _gameNotifier.startResearch(techId).ok;
    } catch (e) {
      engineLog('Error starting research: $e');
      return false;
    }
  }

  /// Repariert eine Mauer
  bool repairWall() {
    try {
      return _gameNotifier.repairWall().ok;
    } catch (e) {
      engineLog('Fehler beim Reparieren der Mauer: $e');
      return false;
    }
  }
  
  /// Verbessert ein Gebäude
  bool upgradeBuilding() {
    try {
      return _gameNotifier.upgradeBuilding().ok;
    } catch (e) {
      engineLog('Fehler beim Verbessern des Gebäudes: $e');
      return false;
    }
  }
  
  /// The computer logic of the level [levelName] (and the play style [doctrine],
  /// null: the level's own) plays the turn of [playerId], as for a computer
  /// player. False for a level that is unknown or not built yet.
  bool playSide(String playerId, String levelName, {String? doctrine}) {
    final setting = AiSeat.resolve(levelName, style: doctrine);
    if (setting == null) return false;
    _gameNotifier.playSide(playerId, setting);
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
