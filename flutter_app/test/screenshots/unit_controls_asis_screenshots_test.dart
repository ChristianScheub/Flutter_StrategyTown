// The unit controls as they are today, at the sizes of the owner's video (docs/design/unit-controls/).
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_tools.dart';
import 'unit_controls_common.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');

void main() {
  late VideoScene scene;
  setUpAll(() async {
    await loadFonts();
    scene = videoScene();
  });

  for (final (name, size, scale) in [
    ('landscape', landscape, 1.0),
    ('portrait', portrait, 1.0),
    ('landscape-text13', landscape, 1.3),
    ('portrait-text13', portrait, 1.3),
  ]) {
    testWidgets('as is $name', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      final onError = FlutterError.onError;
      final overflows = <String>[];
      FlutterError.onError = (d) {
        final s = d.exceptionAsString();
        s.contains('overflowed') ? overflows.add(s.split('\n').first) : onError?.call(d);
      };
      try {
        await openGame(tester, scene, size: size, scale: scale, select: false);
        await shoot(tester, 'asis-$name-0-map', ratio: 2);
        await openGame(tester, scene, size: size, scale: scale);
        await shoot(tester, 'asis-$name-1-selected', ratio: 2);
        final send = find.byKey(const ValueKey('travel'));
        if (send.evaluate().isNotEmpty) {
          await tester.ensureVisible(send);
          await settle(tester, frames: 3);
          await shoot(tester, 'asis-$name-2-scrolled-to-send', ratio: 2);
          await tester.tap(send, warnIfMissed: false);
          await settle(tester, frames: 8);
          await shoot(tester, 'asis-$name-3-picking', ratio: 2);
        }
        await openGame(tester, scene, size: size, scale: scale, travel: true);
        await shoot(tester, 'asis-$name-4-waiting', ratio: 2);
        final go = find.byKey(const ValueKey('travel-anyway'));
        if (go.evaluate().isNotEmpty) {
          await tester.ensureVisible(go);
          await settle(tester, frames: 3);
          await shoot(tester, 'asis-$name-5-waiting-scrolled', ratio: 2);
        }
        // ignore: avoid_print
        print('$name overflows: ${overflows.toSet().toList()}');
        await tester.pump(const Duration(seconds: 12));
      } finally {
        FlutterError.onError = onError;
        debugDefaultTargetPlatformOverride = null;
      }
    }, skip: !_enabled);
  }
}
