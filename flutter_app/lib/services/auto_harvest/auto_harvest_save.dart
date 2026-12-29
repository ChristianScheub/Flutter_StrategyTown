import 'dart:convert';

import '../storage/save_store.dart';
import '../auto_upgrade/auto_upgrade_settings.dart';
import '../autopilot/hub_settings.dart';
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

  /// The worker autopilot of a save goes under its own key.
  static const String workersKeyPrefix = 'auto_workers_';

  static String workersKeyFor(String saveKey) => '$workersKeyPrefix$saveKey';

  /// The autopilot's bookkeeping to save with the next game saved (set by the
  /// game screen); null: it is off.
  static Map<String, dynamic>? Function()? workersToSave;

  /// The autopilot of the game loaded last, until the game screen takes it
  /// over (null: not loaded; a save without one gives an empty map).
  static Map<String, dynamic>? pendingWorkers;

  /// The autopilot hub's settings (pause, order of the money) go under their own key.
  static const String hubKeyPrefix = 'auto_hub_';

  static String hubKeyFor(String saveKey) => '$hubKeyPrefix$saveKey';

  /// The hub settings to save with the next game saved (set by the game screen).
  static HubSettings Function()? hubToSave;

  /// The hub settings of the game loaded last, until the game screen takes them over.
  static HubSettings? pendingHub;

  /// More autopilot areas (research, architects, training) each keep one JSON
  /// under `auto_<name>_<saveKey>`: what to save with the next game (null: the
  /// area is at its default, nothing is stored) and what a loaded game brought.
  static final Map<String, Object? Function()> areaToSave = {};
  static Map<String, Object?>? pendingAreas;

  /// The blueprints of the game loaded last, until the game screen takes them over.
  static Object? pendingBlueprint;
  static bool blueprintPending = false;

  /// Takes the blueprints a load brought (null: none, or a game that was started).
  static Object? takeBlueprint() {
    final saved = pendingBlueprint;
    pendingBlueprint = null;
    blueprintPending = false;
    return saved;
  }

  static const List<String> areaNames = ['research', 'architects', 'training', 'repair', 'rotation', 'combat', 'settlers', 'rally', 'blueprint'];

  static String areaKeyFor(String name, String saveKey) => 'auto_${name}_$saveKey';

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
    final workers = workersToSave?.call();
    if (workers != null) {
      await store.write(workersKeyFor(saveKey), jsonEncode(workers));
    } else {
      await store.remove(workersKeyFor(saveKey));
    }
    final hub = hubToSave?.call() ?? HubSettings.standard;
    if (hub.isDefault) {
      await store.remove(hubKeyFor(saveKey));
    } else {
      await store.write(hubKeyFor(saveKey), jsonEncode(hub.toJson()));
    }
    for (final name in areaNames) {
      final json = areaToSave[name]?.call();
      if (json == null) {
        await store.remove(areaKeyFor(name, saveKey));
      } else {
        await store.write(areaKeyFor(name, saveKey), jsonEncode(json));
      }
    }
    final orders = ordersToSave?.call() ?? const <String, AutoOrder>{};
    if (orders.isEmpty) {
      await store.remove(keyFor(saveKey));
      return;
    }
    await store.write(keyFor(saveKey), jsonEncode(AutoOrder.encodeAll(orders)));
  }

  /// What [saveFor] would write now, as one text: blueprints, orders and autopilots are not part of the game state, so
  /// this is how a change of theirs is told.
  static String fingerprint() {
    final orders = ordersToSave?.call() ?? const <String, AutoOrder>{};
    final upgrade = upgradeToSave?.call() ?? AutoUpgradeSettings.off;
    final hub = hubToSave?.call() ?? HubSettings.standard;
    return jsonEncode([
      if (upgrade.isOn) upgrade.toJson() else null,
      workersToSave?.call(),
      if (!hub.isDefault) hub.toJson() else null,
      for (final name in areaNames) areaToSave[name]?.call(),
      AutoOrder.encodeAll(orders),
    ]);
  }

  /// Forgets what a load laid aside: the game it was read for does not enter.
  static void dropPending() {
    pendingOrders = null;
    pendingUpgrade = null;
    pendingWorkers = null;
    pendingHub = null;
    pendingAreas = null;
    takeBlueprint();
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
    // The worker autopilot: an old save has none (off).
    Map<String, dynamic> workers = {};
    final workersText = await store.read(workersKeyFor(saveKey));
    if (workersText != null) {
      try {
        final decoded = jsonDecode(workersText);
        if (decoded is Map<String, dynamic>) workers = decoded;
      } catch (_) {
        workers = {};
      }
    }
    pendingWorkers = workers;
    // The hub: an old save has the standard.
    var hub = HubSettings.standard;
    final hubText = await store.read(hubKeyFor(saveKey));
    if (hubText != null) {
      try {
        hub = HubSettings.fromJson(jsonDecode(hubText));
      } catch (_) {
        hub = HubSettings.standard;
      }
    }
    pendingHub = hub;
    final areas = <String, Object?>{};
    for (final name in areaNames) {
      final text = await store.read(areaKeyFor(name, saveKey));
      if (text == null) continue;
      try {
        areas[name] = jsonDecode(text);
      } catch (_) {}
    }
    pendingBlueprint = areas.remove('blueprint');
    blueprintPending = true;
    pendingAreas = areas;
  }

  static Future<void> deleteFor(SaveStore store, String saveKey) async {
    await store.remove(keyFor(saveKey));
    await store.remove(upgradeKeyFor(saveKey));
    await store.remove(workersKeyFor(saveKey));
    await store.remove(hubKeyFor(saveKey));
    for (final name in areaNames) {
      await store.remove(areaKeyFor(name, saveKey));
    }
  }
}
