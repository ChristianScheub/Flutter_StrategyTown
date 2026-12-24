// The chips and the tiles on a very flat screen with safe areas and large text (docs/pr-screenshots/unit-bar-flat/).
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'shot_tools.dart';
import 'unit_bar_scene.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');

void main() {
  late VideoScene scene;
  setUpAll(() async {
    await loadFonts();
    scene = videoScene();
  });
  testWidgets('architect on an own farm, 800x330, text 1.3, safe areas', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.padding = const FakeViewPadding(left: 47, right: 47, bottom: 21);
    try {
      final s = scene.state.copyWith(units: [
        for (final u in scene.state.units)
          if (u.id != unitId && u.position != scene.enemy) u,
        UnitFactory.createUnit(UnitType.architect, scene.unit, ownerID: 'ai_player_1').copyWith(id: unitId),
      ], buildings: [
        ...scene.state.buildings,
        Building.create(BuildingType.farm, scene.unit, ownerID: 'ai_player_1'),
      ]);
      await openGame(tester, VideoScene(s, scene.unit, scene.enemy, scene.goal), size: landscape, scale: 1.3, zoom: 0.75);
      await tester.pump(const Duration(seconds: 12));
      await settle(tester, frames: 5);
      await shoot(tester, '1-start');
      await tester.tap(find.byKey(const ValueKey('panelFold')));
      await settle(tester, frames: 6);
      await shoot(tester, '2-actions');
      final press = await tester.press(find.byKey(const ValueKey('action:build:defensiveTower')));
      await settle(tester, frames: 3);
      await shoot(tester, '3-tower-pressed');
      await press.cancel();
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }, skip: !_enabled);
}
