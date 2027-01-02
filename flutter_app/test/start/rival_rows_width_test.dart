// The rival rows in a wide window with three columns, where the middle one is narrow: nothing leaves its row.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/start/game_setup_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screenshots/shot_tools.dart';
import '../store/fake_shop.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('on a tablet on its side the example rivals keep their locks', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await lockFullVersion();
    addTearDown(unlockFullVersion);
    useSize(tester, const Size(1024, 768));
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: GameSetupScreen(initial: GameSetup()))));
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
    for (var i = 1; i <= 2; i++) {
      final row = find.byKey(ValueKey('rival-example-$i'));
      final lock = find.descendant(of: row, matching: find.byIcon(Icons.lock_outline));
      expect(tester.getRect(lock).right, lessThanOrEqualTo(tester.getRect(row).right), reason: 'row $i');
    }
  });
}
