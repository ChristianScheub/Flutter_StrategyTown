import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'setup_choice.dart';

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

  static String _setupKey(Scenario scenario) =>
      scenario.id == Scenario.free.id ? _gameSetupKey : 'setting_scenario_setup_${scenario.id}';

  /// What was chosen for the last game of [scenario] (the free game is a scenario too): the set-up, and the faction played.
  /// A scenario keeps its own, so it never changes what the free game remembers; on a first visit, or when what was stored
  /// cannot be read, it is the scenario's preset and default faction. What the scenario fixes is enforced on what was stored.
  static Future<SetupChoice> loadSetup(Scenario scenario) async {
    final fresh = SetupChoice(scenario.setup.preset, scenario.defaultFaction);
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_setupKey(scenario));
    if (raw == null) return fresh;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return SetupChoice(scenario.setup.enforce(GameSetup.fromJson(json)), json['faction'] as String? ?? scenario.defaultFaction);
    } catch (_) {
      return fresh;
    }
  }

  static Future<void> saveSetup(Scenario scenario, SetupChoice choice) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _setupKey(scenario), jsonEncode({...choice.setup.toJson(), if (choice.faction != null) 'faction': choice.faction}));
  }

  static const _campaignKey = 'setting_campaign_stars';

  /// The best stars of every mission that was won (mission id to 1..3).
  static Future<Map<String, int>> loadCampaignStars() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      return {...(jsonDecode(prefs.getString(_campaignKey) ?? '{}') as Map<String, dynamic>).cast<String, int>()};
    } catch (_) {
      return {};
    }
  }

  static Future<void> saveMissionStars(String mission, int stars) async {
    final all = await loadCampaignStars();
    if ((all[mission] ?? 0) >= stars) return;
    all[mission] = stars;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_campaignKey, jsonEncode(all));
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
