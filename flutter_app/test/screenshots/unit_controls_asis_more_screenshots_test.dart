// Today's controls for a full tile, a civil unit and a building (docs/design/unit-controls/asis/).
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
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

  for (final (name, size) in [('landscape', landscape), ('portrait', portrait)]) {
    testWidgets('as is, more selections, $name', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      try {
        for (final (what, s, building) in [
          ('multi', multiScene(scene), null),
          ('civil', civilScene(scene), null),
          ('building', buildingScene(scene), barracksId),
        ]) {
          await openGame(tester, s, size: size, buildingId: building);
          await tester.pump(const Duration(seconds: 12));
          await settle(tester, frames: 6);
          await shoot(tester, 'asis-$name-$what', ratio: 2);
        }
      } finally {
        FlutterError.onError = onError;
        debugDefaultTargetPlatformOverride = null;
      }
    }, skip: !_enabled);
  }
}
