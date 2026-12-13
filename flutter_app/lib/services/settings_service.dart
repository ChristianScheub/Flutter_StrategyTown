import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Settings that stay between sessions.
class SettingsService {
  static const _aiDifficultyKey = 'setting_ai_difficulty';

  /// The AI level the player chose last (a name of AiDifficulty), if any.
  static Future<String?> loadAiDifficulty() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_aiDifficultyKey);
  }

  static Future<void> saveAiDifficulty(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_aiDifficultyKey, name);
  }

  static const _gameSetupKey = 'setting_game_setup';

  /// The opponents, map size and start distance chosen for the last game.
  static Future<GameSetup> loadGameSetup() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_gameSetupKey);
    if (raw == null) return const GameSetup();
    try {
      return GameSetup.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const GameSetup();
    }
  }

  static Future<void> saveGameSetup(GameSetup setup) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_gameSetupKey, jsonEncode(setup.toJson()));
  }

  static const _map3dKey = 'setting_3d_map';

  /// Whether the map is drawn in 3D (on unless the player switched it off:
  /// the 2D map is the developer view).
  static Future<bool> loadMap3d() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_map3dKey) ?? true;
  }

  static Future<void> saveMap3d(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_map3dKey, on);
  }

  static const _eraStampKey = 'setting_era_stamp_seen';

  /// Whether the full-screen moment of a new era was shown before (the first
  /// time it is a whole screen, later a short banner).
  static Future<bool> loadEraStampSeen() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_eraStampKey) ?? false;
  }

  static Future<void> saveEraStampSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_eraStampKey, true);
  }

  static const _eraCoachKey = 'setting_era_coach_seen';

  /// Whether the player tapped "Understood" on the first hint of the era chip.
  static Future<bool> loadEraCoachSeen() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_eraCoachKey) ?? false;
  }

  static Future<void> saveEraCoachSeen(bool seen) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_eraCoachKey, seen);
  }

  /// Whether a first hint was understood: 'slot' (research slot) or 'rank'.
  static Future<bool> loadCoachSeen(String which) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('setting_coach_$which') ?? false;
  }

  static Future<void> saveCoachSeen(String which) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('setting_coach_$which', true);
  }
}
