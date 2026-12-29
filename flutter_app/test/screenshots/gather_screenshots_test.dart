// Gathering units from several tiles on the real game screen (docs/pr-screenshots/gather/): one unit with its "+"
// marks, the group's bar, the attack and the march of the group, upright and sideways, with ordinary and large text.
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../ui3d/gather_ui_test.dart' show gatherScene;
import 'shot_tools.dart';
import 'unit_bar_scene.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');

/// Where the camera looks, so that the units stand above the panel.
const _look = {true: Position(x: 12, y: 12), false: Position(x: 13, y: 11)};

void main() {
  setUpAll(loadFonts);
  for (final lang in const ['de', 'en']) {
    for (final (shape, size, zoom) in const [('p', Size(360, 640), 0.8), ('l', Size(800, 330), 0.7)]) {
      for (final scale in const [1.0, 1.3, 2.0]) {
        final name = 'gather/$lang-$shape-${(scale * 10).round()}';
        testWidgets(name, (tester) async {
          tester.platformDispatcher.localesTestValue = [Locale(lang)];
          addTearDown(tester.platformDispatcher.clearLocalesTestValue);
          final base = gatherScene();
          final upright = shape == 'p';
          await openGame(tester, VideoScene(base.state, _look[upright]!, base.enemy, base.goal),
              size: size, scale: scale, select: false, zoom: zoom);
          GameMap3D map() => tester.widget<GameMap3D>(find.byType(GameMap3D));
          Future<void> tile(int x, int y) async {
            map().onTileTap(Position(x: x, y: y));
            await settle(tester, frames: 10);
          }

          map().onUnitTap('solo');
          await settle(tester, frames: 12);
          await shoot(tester, '$name-1-solo', ratio: 2);
          await tile(11, 12);
          await shoot(tester, '$name-2-group', ratio: 2);
          await tester.tap(find.byKey(const ValueKey('addAll')));
          await settle(tester, frames: 10);
          await shoot(tester, '$name-3-all', ratio: 2);
          await tile(13, 12);
          await shoot(tester, '$name-4-attack', ratio: 2);
          await tester.tap(find.text(lang == 'de' ? 'Abbrechen' : 'Cancel'));
          await settle(tester, frames: 6);
          await tile(4, 6);
          await shoot(tester, '$name-5-march', ratio: 2);
        }, skip: !_enabled);
      }
    }
    // A stack of one kind with "Add all" beside its stepper.
    for (final (shape, size, zoom) in const [('p', Size(360, 640), 0.8), ('l', Size(800, 330), 0.7)]) {
      testWidgets('gather/$lang-$shape-stack', (tester) async {
        tester.platformDispatcher.localesTestValue = [Locale(lang)];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        final base = gatherScene();
        await openGame(tester, VideoScene(base.state, _look[shape == 'p']!, base.enemy, base.goal),
            size: size, select: false, zoom: zoom);
        tester.widget<GameMap3D>(find.byType(GameMap3D)).onTroopTap!(const Position(x: 12, y: 11), UnitType.soldierTroop);
        await settle(tester, frames: 12);
        await shoot(tester, 'gather/$lang-$shape-stack', ratio: 2);
      }, skip: !_enabled);
    }
  }
}
