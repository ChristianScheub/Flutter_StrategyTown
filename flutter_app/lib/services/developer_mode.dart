import 'package:flutter/foundation.dart';

import 'settings_service.dart';

/// Whether the developer mode is on: the recording of games and the players in "More". Ten taps on "English" in the legal
/// notice switch it; it has to be named in Apple's review notes (docs/store/app-store.md).
class DeveloperMode extends ValueNotifier<bool> {
  DeveloperMode([super.on = false]);

  static DeveloperMode instance = DeveloperMode();

  /// Reads what was kept. Called before the app starts.
  static Future<void> load() async => instance.value = await SettingsService.loadDeveloperMode();

  Future<void> toggle() {
    value = !value;
    return SettingsService.saveDeveloperMode(value);
  }
}
