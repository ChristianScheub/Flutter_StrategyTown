import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'auto_order.dart';

/// Keeps the auto-harvest orders of a saved game next to it: under their own
/// key, tied to the save slot's key. The saved game itself is not changed, so
/// a save without orders looks (and loads) exactly as before.
class AutoHarvestSave {
  AutoHarvestSave._();

  static const String keyPrefix = 'auto_harvest_';

  /// Where the orders of the save [saveKey] are kept.
  static String keyFor(String saveKey) => '$keyPrefix$saveKey';

  /// The orders to save with the next game saved (set by the game screen).
  static Map<String, AutoOrder> Function()? ordersToSave;

  /// The orders of the game loaded last (an empty map for a save without
  /// any), until the game screen takes them over.
  static Map<String, AutoOrder>? pendingOrders;

  /// Saves the current orders for [saveKey]; none: nothing is stored.
  static Future<void> saveFor(SharedPreferences prefs, String saveKey) async {
    final orders = ordersToSave?.call() ?? const <String, AutoOrder>{};
    if (orders.isEmpty) {
      await prefs.remove(keyFor(saveKey));
      return;
    }
    await prefs.setString(keyFor(saveKey), jsonEncode(AutoOrder.encodeAll(orders)));
  }

  /// Reads the orders saved for [saveKey] into [pendingOrders].
  static void loadFor(SharedPreferences prefs, String saveKey) {
    final text = prefs.getString(keyFor(saveKey));
    Map<String, AutoOrder> orders = {};
    if (text != null) {
      try {
        orders = AutoOrder.decodeAll(jsonDecode(text));
      } catch (_) {
        orders = {}; // unreadable orders are dropped; the game still loads
      }
    }
    pendingOrders = orders;
  }

  static Future<void> deleteFor(SharedPreferences prefs, String saveKey) => prefs.remove(keyFor(saveKey));
}
