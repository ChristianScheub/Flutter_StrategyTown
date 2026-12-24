import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ways into the diplomacy window for the tests: the tabs, unfolding a country and what is behind "More about …".
Future<void> tapShown(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// Shows the countries and unfolds [id] (nothing to do when it is unfolded already).
Future<void> unfold(WidgetTester tester, String id) async {
  if (find.byKey(ValueKey('country-card-$id')).evaluate().isNotEmpty) return;
  if (find.byKey(const ValueKey('diplomacy-search')).evaluate().isEmpty) {
    await tapShown(tester, 'diplomacy-tab-countries');
  }
  if (find.byKey(ValueKey('country-card-$id')).evaluate().isEmpty) await tapShown(tester, 'country-$id');
}

/// Unfolds [id], opens "More about …" and chooses [part] (era, deals, reasons, offers, history).
Future<void> about(WidgetTester tester, String id, String part) async {
  await unfold(tester, id);
  if (find.byKey(ValueKey('tab-$id-era')).evaluate().isEmpty) await tapShown(tester, 'details-$id');
  await tapShown(tester, 'tab-$id-$part');
}
