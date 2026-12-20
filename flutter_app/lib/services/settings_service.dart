import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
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

  static const _mapStyleKey = 'setting_map_style';

  /// The map style the player chose last (a name of MapStyle), if any.
  static Future<String?> loadMapStyle() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_mapStyleKey);
  }

  static Future<void> saveMapStyle(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_mapStyleKey, name);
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

  static String _scenarioSetupKey(String scenario) => 'setting_scenario_setup_$scenario';

  /// What was chosen for the last game of [scenario]: the country, the level and the options (on
  /// the first visit Germany at Easy). Kept apart from [loadGameSetup], so a scenario never
  /// changes what the free game remembers.
  static Future<GameSetup> loadScenarioSetup(String scenario) async {
    final fresh = GameSetup(scenario: scenario, nation: ScenarioCatalog.forSetup(GameSetup(scenario: scenario))?.defaultFaction);
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_scenarioSetupKey(scenario));
    if (raw == null) return fresh;
    try {
      final setup = GameSetup.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      return setup.scenario == scenario ? setup : fresh;
    } catch (_) {
      return fresh;
    }
  }

  static Future<void> saveScenarioSetup(GameSetup setup) async {
    final scenario = setup.scenario;
    if (scenario == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_scenarioSetupKey(scenario), jsonEncode(setup.toJson()));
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

  // The first steps (the list of goals for a new player) ------------------------

  /// Hidden for good: the player chose "Hide goals".
  static Future<bool> loadFirstStepsHidden() async =>
      (await SharedPreferences.getInstance()).getBool('setting_first_steps_hidden') ?? false;

  static Future<void> saveFirstStepsHidden(bool hidden) async =>
      (await SharedPreferences.getInstance()).setBool('setting_first_steps_hidden', hidden);

  /// Shown in every new game (the option "Show first steps in new games").
  static Future<bool> loadFirstStepsAlways() async =>
      (await SharedPreferences.getInstance()).getBool('setting_first_steps_always') ?? false;

  static Future<void> saveFirstStepsAlways(bool always) async =>
      (await SharedPreferences.getInstance()).setBool('setting_first_steps_always', always);

  /// Whether the list was opened at least once.
  static Future<bool> loadFirstStepsOpened() async =>
      (await SharedPreferences.getInstance()).getBool('setting_first_steps_opened') ?? false;

  static Future<void> saveFirstStepsOpened() async =>
      (await SharedPreferences.getInstance()).setBool('setting_first_steps_opened', true);

  /// How many games were started with the list on the map.
  static Future<int> loadFirstStepsGames() async =>
      (await SharedPreferences.getInstance()).getInt('setting_first_steps_games') ?? 0;

  static Future<void> saveFirstStepsGames(int n) async =>
      (await SharedPreferences.getInstance()).setInt('setting_first_steps_games', n);
}
