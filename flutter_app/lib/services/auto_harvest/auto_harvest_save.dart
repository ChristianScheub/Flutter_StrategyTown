import 'dart:convert';

import '../storage/save_store.dart';
import '../auto_upgrade/auto_upgrade_settings.dart';
import 'auto_order.dart';

/// Keeps the auto-harvest orders of a saved game next to it: under their own
/// key, tied to the save slot's key. The saved game itself is not changed, so
/// a save without orders looks (and loads) exactly as before.
class AutoHarvestSave {
  AutoHarvestSave._();

  static const String keyPrefix = 'auto_harvest_';

  /// The auto-upgrade settings of a save go under their own key.
  static const String upgradeKeyPrefix = 'auto_upgrade_';

  /// Where the auto-upgrade settings of the save [saveKey] are kept.
  static String upgradeKeyFor(String saveKey) => '$upgradeKeyPrefix$saveKey';

  /// The auto-upgrade settings to save with the next game saved (set by the
  /// game screen).
  static AutoUpgradeSettings Function()? upgradeToSave;

  /// The auto-upgrade settings of the game loaded last (the default, off,
  /// for a save without any), until the game screen takes them over.
  static AutoUpgradeSettings? pendingUpgrade;

  /// Where the orders of the save [saveKey] are kept.
  static String keyFor(String saveKey) => '$keyPrefix$saveKey';

  /// The orders to save with the next game saved (set by the game screen).
  static Map<String, AutoOrder> Function()? ordersToSave;

  /// The orders of the game loaded last (an empty map for a save without
  /// any), until the game screen takes them over.
  static Map<String, AutoOrder>? pendingOrders;

  /// Saves the current orders for [saveKey]; none: nothing is stored.
  static Future<void> saveFor(SaveStore store, String saveKey) async {
    final upgrade = upgradeToSave?.call() ?? AutoUpgradeSettings.off;
    if (upgrade.isOn) {
      await store.write(upgradeKeyFor(saveKey), jsonEncode(upgrade.toJson()));
    } else {
      await store.remove(upgradeKeyFor(saveKey));
    }
    final orders = ordersToSave?.call() ?? const <String, AutoOrder>{};
    if (orders.isEmpty) {
      await store.remove(keyFor(saveKey));
      return;
    }
    await store.write(keyFor(saveKey), jsonEncode(AutoOrder.encodeAll(orders)));
  }

  /// Reads the orders saved for [saveKey] into [pendingOrders].
  static Future<void> loadFor(SaveStore store, String saveKey) async {
    final text = await store.read(keyFor(saveKey));
    Map<String, AutoOrder> orders = {};
    if (text != null) {
      try {
        orders = AutoOrder.decodeAll(jsonDecode(text));
      } catch (_) {
        orders = {}; // unreadable orders are dropped; the game still loads
      }
    }
    pendingOrders = orders;
    // Settings of the auto-upgrade: an old save has none (off).
    final upgradeText = await store.read(upgradeKeyFor(saveKey));
    var upgrade = AutoUpgradeSettings.off;
    if (upgradeText != null) {
      try {
        upgrade = AutoUpgradeSettings.fromJson(jsonDecode(upgradeText));
      } catch (_) {
        upgrade = AutoUpgradeSettings.off;
      }
    }
    pendingUpgrade = upgrade;
  }

  static Future<void> deleteFor(SaveStore store, String saveKey) async {
    await store.remove(keyFor(saveKey));
    await store.remove(upgradeKeyFor(saveKey));
  }
}
