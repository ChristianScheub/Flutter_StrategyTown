// An attack order that waits, on a low screen with large text: the question is shown from its first line.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'auto_harvest/test_world.dart';
import 'screenshots/shot_tools.dart';
import 'screenshots/unit_bar_scene.dart';

void main() {
  // Real letters: what fits is what is asked here.
  setUpAll(loadFonts);
  for (final size in const [Size(844, 390), Size(800, 330)]) {
    testWidgets('the waiting warning and its button are on the screen at $size, text 2.0', (tester) async {
      const from = Position(x: 8, y: 12);
      const at = Position(x: 14, y: 12);
      final rider = unitAt(UnitType.rider, from.x, from.y, id: 'u');
      final s = world(testMap(), [rider.copyWith(combatCapability: rider.combatCapability!.copyWith(currentHealth: 1))], buildings: [
        Building.create(BuildingType.defensiveTower, at, ownerID: 'ai_player'),
        Building.create(BuildingType.cityCenter, const Position(x: 3, y: 3), ownerID: 'player'),
        Building.create(BuildingType.cityCenter, const Position(x: 20, y: 20), ownerID: 'ai_player'),
      ], war: true);
      final c = await openGame(tester, VideoScene(s, from, at, at), size: size, scale: 2.0, select: false);
      c.read(gameControllerProvider).selectUnit('u');
      await settle(tester, frames: 8);
      await tester.tap(find.byKey(const ValueKey('travel')));
      await settle(tester, frames: 4);
      tester.widget<GameMap3D>(find.byType(GameMap3D)).onTileTap(at);
      // (the short notice over the map is gone)
      tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).last).removeCurrentSnackBar();
      await settle(tester, frames: 8);
      final warning = find.byKey(const ValueKey('travel-waits'));
      expect(warning.hitTestable(at: Alignment.topLeft), findsOneWidget);
      expect(find.byKey(const ValueKey('travel-anyway')).hitTestable(), findsOneWidget);
    });
  }
}
