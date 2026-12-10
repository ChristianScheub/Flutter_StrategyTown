import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:game_core/game_core.dart';

import '../widgets/mini_map.dart';
import 'auto_harvest/auto_harvest_save.dart';

/// Handles saving and loading game states using SharedPreferences
class SaveGameService {
  static const String _saveKeyPrefix = 'game_save_';
  static const String _saveListKey = 'game_save_list';

  /// What the player has seen (for the mini map): saved with the game, and
  /// handed back by [loadGame] in [pendingExplored].
  static ExploredArea? exploredToSave;
  static List<int>? pendingExplored;
  
  /// Returns a list of all saved games with their metadata
  static Future<List<Map<String, dynamic>>> getSaveList() async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> saveListJson = prefs.getStringList(_saveListKey) ?? [];
    
    return saveListJson
        .map((json) => jsonDecode(json) as Map<String, dynamic>)
        .toList();
  }
  
  /// Saves the current game state
  /// Returns true if successful, false otherwise
  static Future<bool> saveGame(GameState gameState, {String? name}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Generate unique key and default name if none provided
      final timestamp = DateTime.now();
      final saveKey = '${_saveKeyPrefix}${timestamp.millisecondsSinceEpoch}';
      final saveName = name ?? 'Save ${timestamp.day}/${timestamp.month} ${timestamp.hour}:${timestamp.minute}';
      
      // Convert gameState to JSON string
      final gameStateJson = gameState.toJson();
      if (exploredToSave != null) gameStateJson['explored'] = exploredToSave!.toJson();
      final gameStateString = jsonEncode(gameStateJson);
      
      // Save the game state
      await prefs.setString(saveKey, gameStateString);
      await AutoHarvestSave.saveFor(prefs, saveKey);
      
      // Create metadata for the save list
      final saveMetadata = {
        'key': saveKey,
        'name': saveName,
        'timestamp': timestamp.toIso8601String(),
      };
      
      // Update save list
      List<String> saveList = prefs.getStringList(_saveListKey) ?? [];
      saveList.add(jsonEncode(saveMetadata));
      await prefs.setStringList(_saveListKey, saveList);
      
      return true;
    } catch (e) {
      print('Error saving game: $e');
      return false;
    }
  }
  
  /// Loads a game state by its key
  /// Returns the loaded GameState if successful, null otherwise
  static Future<GameState?> loadGame(String saveKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final gameStateString = prefs.getString(saveKey);
      
      if (gameStateString == null) return null;
      
      final Map<String, dynamic> gameStateJson = jsonDecode(gameStateString);
      pendingExplored = (gameStateJson['explored'] as List?)?.cast<int>();
      final loaded = GameState.fromJson(gameStateJson);
      AutoHarvestSave.loadFor(prefs, saveKey);
      return loaded;
    } catch (e) {
      print('Error loading game: $e');
      return null;
    }
  }
  
  /// Deletes a saved game by its key
  /// Returns true if successful, false otherwise
  static Future<bool> deleteSave(String saveKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Remove the game state
      await prefs.remove(saveKey);
      await AutoHarvestSave.deleteFor(prefs, saveKey);
      
      // Remove from save list
      List<String> saveList = prefs.getStringList(_saveListKey) ?? [];
      saveList = saveList.where((item) {
        final data = jsonDecode(item) as Map<String, dynamic>;
        return data['key'] != saveKey;
      }).toList();
      
      await prefs.setStringList(_saveListKey, saveList);
      return true;
    } catch (e) {
      print('Error deleting save: $e');
      return false;
    }
  }

  static const String _recordingPrefix = 'game_recording_';

  /// Keeps a recording (see GameRecorder) in the browser's storage. False if it
  /// is too large for it.
  static Future<bool> saveRecording(String text) async {
    if (text.length > 4 * 1024 * 1024) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      // Only the latest three are kept.
      final keys = prefs.getKeys().where((k) => k.startsWith(_recordingPrefix)).toList()..sort();
      for (final old in keys.length >= 3 ? keys.take(keys.length - 2) : const <String>[]) {
        await prefs.remove(old);
      }
      return prefs.setString('$_recordingPrefix${DateTime.now().millisecondsSinceEpoch}', text);
    } catch (e) {
      print('Error saving recording: $e');
      return false;
    }
  }
}
