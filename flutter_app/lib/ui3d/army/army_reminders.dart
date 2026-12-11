import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'army_overview.dart';

/// What the army overview reminds the player of (its switches), kept on
/// the device across games.
final armyRemindersProvider = StateNotifierProvider<ArmyRemindersNotifier, ArmyReminders>((ref) => ArmyRemindersNotifier());

class ArmyRemindersNotifier extends StateNotifier<ArmyReminders> {
  ArmyRemindersNotifier({bool load = true}) : super(const ArmyReminders()) {
    if (load) _load();
  }

  static const String key = 'setting_army_reminders';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) state = ArmyReminders.decode(prefs.getString(key));
    } catch (_) {
      // No storage (tests): the defaults stay.
    }
  }

  Future<void> set(ArmyReminders value) async {
    state = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value.encode());
    } catch (_) {
      // Kept for this session only.
    }
  }
}
