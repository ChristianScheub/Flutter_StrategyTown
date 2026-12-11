import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:game_core/game_core.dart';

import '../widgets/mini_map.dart';
import 'auto_harvest/auto_harvest_save.dart';
import 'recording/recording_codec.dart';
import 'recording/recording_save.dart';

/// Handles saving and loading game states using SharedPreferences
class SaveGameService {
  static const String _saveKeyPrefix = 'game_save_';
  static const String _saveListKey = 'game_save_list';

  /// What the player has seen (for the mini map): saved with the game, and
  /// handed back by [loadGame] in [pendingExplored].
  static ExploredArea? exploredToSave;
  static List<int>? pendingExplored;

  /// The difficulty of the computer players to note in the save list (set by the game
  /// screen: one level, or "Mixed"); empty: not noted.
  static String Function()? levelSummary;
  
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
      var stamp = timestamp.millisecondsSinceEpoch;
      while (prefs.containsKey('$_saveKeyPrefix$stamp')) {
        stamp++; // two saves in the same millisecond keep their own keys
      }
      final saveKey = '$_saveKeyPrefix$stamp';
      final saveName = name ?? 'Save ${timestamp.day}/${timestamp.month} ${timestamp.hour}:${timestamp.minute}';
      
      // Convert gameState to JSON string
      final gameStateJson = gameState.toJson();
      if (exploredToSave != null) gameStateJson['explored'] = exploredToSave!.toJson();
      final gameStateString = jsonEncode(gameStateJson);
      
      // Save the game state
      await prefs.setString(saveKey, gameStateString);
      await AutoHarvestSave.saveFor(prefs, saveKey);
      // The recording goes with it; if it does not fit, the game is saved all the same.
      await RecordingSave.saveFor(prefs, saveKey);
      
      // Create metadata for the save list
      final saveMetadata = {
        'key': saveKey,
        'name': saveName,
        'timestamp': timestamp.toIso8601String(),
        // For the load list: what the game looked like when it was saved.
        'round': gameState.turn,
        'players': gameState.playerManager.playerIds.length,
        if ((levelSummary?.call() ?? '').isNotEmpty) 'level': levelSummary!.call(),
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
      RecordingSave.loadFor(prefs, saveKey);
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
      await RecordingSave.deleteFor(prefs, saveKey);
      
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

  /// The name of the saves the game makes by itself.
  static const String autoSaveName = 'Autosave';

  /// How many autosaves are kept: the latest ones, older ones are deleted with
  /// their recordings.
  static const int autoSavesKept = 3;

  /// Saves the game as an autosave and deletes the autosaves beyond the latest
  /// [autoSavesKept]. If the storage is full, the oldest ones go first and it is
  /// tried once more. True if the game was saved.
  static Future<bool> autoSave(GameState gameState) async {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final name = '$autoSaveName ${two(now.day)}/${two(now.month)} ${two(now.hour)}:${two(now.minute)}';
    var ok = await saveGame(gameState, name: name);
    if (!ok) {
      await _pruneAutoSaves(keep: 1);
      ok = await saveGame(gameState, name: name);
    }
    if (ok) await _pruneAutoSaves(keep: autoSavesKept);
    return ok;
  }

  static bool _isAutoSave(Map<String, dynamic> save) => (save['name'] as String? ?? '').startsWith(autoSaveName);

  static Future<void> _pruneAutoSaves({required int keep}) async {
    final autos = (await getSaveList()).where(_isAutoSave).toList()
      ..sort((a, b) => (a['timestamp'] as String).compareTo(b['timestamp'] as String));
    for (final old in autos.take(autos.length > keep ? autos.length - keep : 0)) {
      await deleteSave(old['key'] as String);
    }
  }

  /// The newest save made by the game itself or by Quick Save, or null.
  static Future<Map<String, dynamic>?> latestAutoOrQuickSave() async {
    final saves = (await getSaveList())
        .where((s) => _isAutoSave(s) || s['name'] == 'Quick Save')
        .toList()
      ..sort((a, b) => (a['timestamp'] as String).compareTo(b['timestamp'] as String));
    return saves.isEmpty ? null : saves.last;
  }

  static const String _recordingPrefix = 'game_recording_';

  /// Keeps a recording (see GameRecorder) in the browser's storage. False if it
  /// is too large for it.
  static Future<bool> saveRecording(String text) async {
    try {
      final packed = RecordingCodec.encode(text);
      if (packed.length > RecordingSave.maxPacked) return false;
      final prefs = await SharedPreferences.getInstance();
      // Only the latest three are kept.
      final keys = prefs.getKeys().where((k) => k.startsWith(_recordingPrefix)).toList()..sort();
      for (final old in keys.length >= 3 ? keys.take(keys.length - 2) : const <String>[]) {
        await prefs.remove(old);
      }
      return await prefs.setString('$_recordingPrefix${DateTime.now().millisecondsSinceEpoch}', packed);
    } catch (e) {
      print('Error saving recording: $e');
      return false;
    }
  }
}
