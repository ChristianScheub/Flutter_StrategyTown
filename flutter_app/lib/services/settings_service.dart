import 'dart:convert';
import 'dart:math' as math;

import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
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

  static const _developerKey = 'setting_developer_mode';

  static Future<bool> loadDeveloperMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_developerKey) ?? false;
  }

  static Future<void> saveDeveloperMode(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_developerKey, on);
  }

  static const _musicOnKey = 'setting_music_on';
  static const _musicVolumeKey = 'setting_music_volume';

  /// Whether music plays and how loud (0 to 1), where the player has set it.
  static Future<(bool?, double?)> loadMusic() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getBool(_musicOnKey), prefs.getDouble(_musicVolumeKey));
  }

  static Future<void> saveMusicEnabled(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_musicOnKey, on);
  }

  static Future<void> saveMusicVolume(double volume) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_musicVolumeKey, volume);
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
    return await savedSetup(scenario) ?? SetupChoice(scenario.setup.preset, scenario.defaultFaction);
  }

  /// What was remembered for [scenario]; null when no game of it was started yet, or what was stored cannot be read.
  static Future<SetupChoice?> savedSetup(Scenario scenario) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_setupKey(scenario));
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return SetupChoice(scenario.setup.enforce(GameSetup.fromJson(json)), json['faction'] as String? ?? scenario.defaultFaction);
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveSetup(Scenario scenario, SetupChoice choice) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _setupKey(scenario), jsonEncode({...choice.setup.toJson(), if (choice.faction != null) 'faction': choice.faction}));
  }

  /// The set-up of a free game on the player's own map, kept apart from that of a random world (a map with two places
  /// must not leave the random world with one rival). `mine` says which of the two was started last.
  static const _drawnKey = 'setting_drawn_setup';

  static Future<({GameSetup setup, String mapKey, bool endless, bool mine})?> savedDrawnSetup() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final json = jsonDecode(prefs.getString(_drawnKey)!) as Map<String, dynamic>;
      return (setup: GameSetup.fromJson(json), mapKey: json['map'] as String, endless: json['endless'] == true, mine: json['mine'] == true);
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveDrawnSetup(GameSetup setup, {required String mapKey, required bool endless}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_drawnKey, jsonEncode({...setup.toJson(), 'map': mapKey, 'endless': endless, 'mine': true}));
  }

  /// A game in a random world was started: the next set-up opens on it, the own map stays remembered.
  static Future<void> leaveDrawnSetup() async {
    final last = await savedDrawnSetup();
    if (last == null || !last.mine) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_drawnKey, jsonEncode({...last.setup.toJson(), 'map': last.mapKey, 'endless': last.endless, 'mine': false}));
  }

  static const _campaignKey = 'setting_campaign_stars';

  /// The best stars of every mission that was won (mission id to 1..3). A rebuilt mission also counts what was won
  /// under its former id.
  static Future<Map<String, int>> loadCampaignStars() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final stars = {...(jsonDecode(prefs.getString(_campaignKey) ?? '{}') as Map<String, dynamic>).cast<String, int>()};
      for (final MapEntry(key: id, value: former) in Campaign.formerIds.entries) {
        final best = math.max(stars[id] ?? 0, stars[former] ?? 0);
        if (best > 0) stars[id] = best;
      }
      return stars;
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

  static const _campaignChapterKey = 'setting_campaign_chapter';

  /// The chapter of the campaign opened or played last (its id), if any.
  static Future<String?> loadCampaignChapter() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_campaignChapterKey);
  }

  static Future<void> saveCampaignChapter(String chapter) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_campaignChapterKey, chapter);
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
