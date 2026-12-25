// The map keeps its own controls clear of the notch of a phone held sideways.
// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  for (final (name, size) in [('a phone held sideways', const Size(844, 390)), ('a big screen', const Size(1280, 720))]) {
    testWidgets('the map controls stay inside the safe area on $name', (tester) async {
      late EdgeInsets insets;
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: size, padding: const EdgeInsets.only(left: 47, right: 34)),
          child: Builder(builder: (context) {
            insets = GameHud3D.mapInsetsFor(context, GameState.empty());
            return const SizedBox();
          }),
        ),
      ));
      expect(insets.left, greaterThanOrEqualTo(47));
      expect(insets.right, 34);
    });
  }
}
