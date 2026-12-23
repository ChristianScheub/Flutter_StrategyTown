/// The quality level of the realistic map: what the player chose, what the device suggests, and what was learned from
/// slow frames, a lost graphics context or a crash.
library;

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_texts.dart';
import '../realistic/scene_debug.dart';
import 'device_hints.dart';
import 'device_probe.dart';
import 'quality_profile.dart';

/// The setting of the player.
enum MapQuality {
  auto(null, 'Auto'),
  high(QualityTier.high, 'High'),
  medium(QualityTier.medium, 'Medium'),
  low(QualityTier.low, 'Low');

  /// The level it stands for; null: chosen by the device.
  final QualityTier? tier;
  final String _label;
  const MapQuality(this.tier, this._label);

  String get label => tr('mapQuality:$name', fallback: _label);

  /// The next one in the settings list (auto, high, medium, low, auto).
  MapQuality get next => values[(index + 1) % values.length];

  static MapQuality byName(String? name) => values.firstWhere((q) => q.name == name, orElse: () => auto);
}

/// Holds the level for the whole app.
class MapQualityControl extends ChangeNotifier {
  static const settingKey = 'setting_map_quality';
  static const learnedKey = 'setting_map_learned_quality';

  /// Set while the map starts and runs its first seconds: still there at the next start, the page or app died there.
  static const runningKey = 'setting_map_running';

  /// The app's one instance. Tests replace it.
  static MapQualityControl instance = MapQualityControl();

  MapQualityControl({DeviceHints Function()? probe}) : _probe = probe ?? probeDevice;

  final DeviceHints Function() _probe;
  Future<void>? _loaded;

  MapQuality _setting = MapQuality.auto;
  QualityTier _device = QualityTier.high;
  QualityTier? _learned;
  DeviceHints _hints = const DeviceHints();

  /// Counts changes the player made: the map is then built again from scratch.
  int epoch = 0;

  /// The map died twice even at the lightest level: this start shows the classic map.
  bool crashedAtLightest = false;

  MapQuality get setting => _setting;
  DeviceHints get hints => _hints;

  /// What "Auto" stands for now.
  QualityTier get autoTier => _device.lighter(_learned ?? QualityTier.high);

  /// The level the map draws with.
  QualityTier get tier => QualityTier.byName(SceneDebug.quality) ?? _setting.tier ?? autoTier;

  QualityProfile get profile => QualityProfile.of(tier);

  /// Reads the device and the stored choices (once).
  Future<void> ensureLoaded() => _loaded ??= _load();

  Future<void> _load() async {
    try {
      _hints = _probe();
      _device = _hints.suggestedTier;
    } catch (_) {
      // Judged by the frame times alone.
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      _setting = MapQuality.byName(prefs.getString(settingKey));
      _learned = QualityTier.byName(prefs.getString(learnedKey));
      final died = QualityTier.byName(prefs.getString(runningKey));
      if (died != null) {
        await prefs.remove(runningKey);
        crashedAtLightest = died == QualityTier.low && _learned == QualityTier.low;
        _learned = died.lower.lighter(_learned ?? QualityTier.high);
        await prefs.setString(learnedKey, _learned!.name);
        // A level chosen by hand that kills the app would be tried again at every start, with no way to the settings.
        if (_setting != MapQuality.auto) {
          _setting = MapQuality.auto;
          await prefs.setString(settingKey, _setting.name);
        }
      }
    } catch (_) {
      // The defaults.
    }
    notifyListeners();
  }

  /// The player's choice. Choosing "Auto" again forgets what was learned.
  Future<void> choose(MapQuality value) async {
    _setting = value;
    if (value == MapQuality.auto) _learned = null;
    epoch++;
    notifyListeners();
    await _store((p) async {
      await p.setString(settingKey, value.name);
      if (value == MapQuality.auto) await p.remove(learnedKey);
    });
  }

  /// The device does not keep up (or lost the graphics context): "Auto" goes one level lighter. A level chosen by hand
  /// stays. Returns whether the level changed.
  Future<bool> stepDown() async {
    if (_setting.tier != null || SceneDebug.quality != null) return false;
    final now = tier;
    if (now == QualityTier.low) return false;
    _learned = now.lower;
    notifyListeners();
    await _store((p) => p.setString(learnedKey, _learned!.name));
    return true;
  }

  /// Who is running something heavy now: the mark is there while anyone is.
  final Set<Object> _running = {};
  static const Object _anyone = 'anyone';

  Future<void> markRunning([Object owner = _anyone]) {
    _running.add(owner);
    return _store((p) => p.setString(runningKey, tier.name));
  }

  Future<void> markStable([Object owner = _anyone]) {
    _running.remove(owner);
    if (_running.isNotEmpty) return Future.value();
    return _store((p) => p.remove(runningKey));
  }

  Future<void> _store(Future<void> Function(SharedPreferences prefs) write) async {
    try {
      await write(await SharedPreferences.getInstance());
    } catch (_) {
      // Kept for this session only.
    }
  }
}
