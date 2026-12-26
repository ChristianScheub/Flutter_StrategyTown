// The selection bar on the real game screen: phone upright (390 and 360 wide), sideways, and with large text. A layout
// overflow fails the test. Pictures go to docs/pr-screenshots/unit-bar/ (--dart-define=SCREENSHOTS=true).
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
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

  for (final (name, size, scale) in [
    ('upright', portrait, 1.0),
    ('upright13', portrait, 1.3),
    ('narrow', const Size(360, 740), 1.0),
    ('narrow13', const Size(360, 740), 1.3),
    ('sideways', landscape, 1.0),
    ('sideways13', landscape, 1.3),
    ('short13', const Size(360, 640), 1.3),
    ('wide', const Size(844, 390), 1.0),
  ]) {
    testWidgets('selection bar $name', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      final onError = FlutterError.onError;
      final overflows = <String>[];
      var step = '';
      FlutterError.onError = (d) {
        final s = d.exceptionAsString();
        s.contains('overflowed') ? overflows.add('$step: ${s.split('\n').first}') : onError?.call(d);
      };
      try {
        Future<void> snap(String what) async {
          step = what;
          await settle(tester, frames: 5);
          await shoot(tester, '$name-$what', ratio: 2);
        }

        Future<void> tap(String key) async {
          final f = find.byKey(ValueKey(key));
          if (f.evaluate().isEmpty) {
            overflows.add('$step: nothing with key $key');
            return;
          }
          await tester.ensureVisible(f.first);
          await settle(tester, frames: 3);
          await tester.tap(f.first);
          await settle(tester, frames: 6);
        }

        step = '1-unit';
        await openGame(tester, scene, size: size, scale: scale, zoom: 0.75);
        await snap('1-unit');
        step = '2-card';
        await tap('verdictChip');
        await snap('2-card');
        await tap('verdictClose');
        step = '3-info';
        await tap('info');
        await snap('3-info');
        await tap('info');
        step = '4-send';
        await tap('travel');
        await snap('4-send');
        step = '5-waits';
        await openGame(tester, scene, size: size, scale: scale, zoom: 0.75, travel: true);
        await tester.pump(const Duration(seconds: 12));
        await snap('5-waits');
        step = '6-attacked';
        await openGame(tester, scene, size: size, scale: scale, zoom: 0.75);
        await tap('verdictChip');
        await tap('attackButton');
        await tester.pump(const Duration(seconds: 6));
        await snap('6-attacked');
        step = '7-tile';
        await openGame(tester, multiScene(scene), size: size, scale: scale, zoom: 0.75);
        await snap('7-tile');
        step = '8-troop';
        await tap('strip-soldierTroop');
        await snap('8-troop');
        step = '9-architect';
        await openGame(tester, civilScene(scene), size: size, scale: scale, zoom: 0.75);
        await snap('9-architect');
        step = '10-barracks';
        await openGame(tester, buildingScene(scene), size: size, scale: scale, zoom: 0.75, buildingId: barracksId);
        await snap('10-barracks');
        await tap('info');
        await snap('11-barracks-info');
        step = '15-folded';
        await openGame(tester, buildingScene(scene), size: size, scale: scale, zoom: 0.75, buildingId: barracksId);
        await tap('panelFold');
        await snap('15-folded');
        step = '16-targets';
        await openGame(tester, targetsScene(scene), size: size, scale: scale, zoom: 0.75);
        await snap('16-targets');
        await tap('verdictChip');
        await snap('17-targets-card');
        step = '12-settler';
        final c = await openGame(tester, scene, size: size, scale: scale, zoom: 0.75, select: false);
        final state = c.read(gameStateProvider);
        final settler = state.units.firstWhere((u) => u.ownerID == 'ai_player_1' && u.type == UnitType.settler,
            orElse: () => state.units.firstWhere((u) => u.ownerID == 'ai_player_1'));
        c.read(gameControllerProvider).selectUnit(settler.id);
        await snap('12-settler');
        step = '13-tile';
        c.read(gameControllerProvider).selectTile(Position(x: scene.unit.x, y: scene.unit.y + 2));
        await snap('13-tile');
        step = '14-enemy';
        c.read(gameControllerProvider).selectTile(scene.enemy);
        await snap('14-enemy');
        await tester.pump(const Duration(seconds: 12));
        expect(overflows, isEmpty);
      } finally {
        FlutterError.onError = onError;
        debugDefaultTargetPlatformOverride = null;
      }
    }, skip: !_enabled);
  }
}
