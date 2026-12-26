// Aircraft and submarines over sea and land on the real game screen (docs/pr-screenshots/stealth-visible/).
@Tags(['screenshots'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'package:flutter_city_frontend/ui3d/hud/model_icon.dart';
import 'package:flutter_city_frontend/ui3d/theme/ui3d_theme.dart';

import '../auto_harvest/test_world.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart';

import 'shot_tools.dart';
import 'unit_bar_scene.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');
const _name = String.fromEnvironment('SHOT_NAME', defaultValue: 'after');
const _centre = Position(x: 12, y: 12);

/// West of x = 12 sea, east of it land; the same units on both sides.
VideoScene _scene() {
  final map = testMap(tiles: [
    for (var x = 0; x < 12; x++)
      for (var y = 0; y < 24; y++) water(x, y),
  ]);
  final units = [
    unitAt(UnitType.jetFighter, 11, 12),
    unitAt(UnitType.destroyer, 10, 9),
    unitAt(UnitType.missileSubmarine, 9, 10),
    unitAt(UnitType.stealthBomber, 10, 11),
    unitAt(UnitType.submarine, 11, 10),
    unitAt(UnitType.stealthFighter, 11, 11, id: 'sea-stealth'),
    unitAt(UnitType.stealthFighter, 13, 13, id: 'land-stealth'),
    unitAt(UnitType.stealthBomber, 14, 13),
    unitAt(UnitType.jetFighter, 13, 14),
    unitAt(UnitType.destroyer, 10, 12, owner: 'ai_player'),
  ];

  return VideoScene(world(map, units).copyWith(cameraPosition: _centre), _centre, _centre, _centre);
}

void main() {
  setUpAll(loadFonts);
  for (final (name, size) in const [('portrait', Size(390, 844)), ('landscape', Size(844, 390))]) {
    for (final zoom in const [1.0, 1.8]) {
      testWidgets('stealth over sea and land $name $zoom', (tester) async {
        tester.platformDispatcher.localesTestValue = [const Locale('de')];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        final c = await openGame(tester, _scene(), size: size, select: false, zoom: zoom);
        // (a change of the state after the screen stands: only then it shows the whole world)
        c.read(gameStateProvider.notifier).loadGameState(c.read(gameStateProvider).copyWith(turn: 4));
        await settle(tester, frames: 8);
        // (and a new zoom step, so the kept picture of the ground is drawn again without the fog of the first frame)
        for (final step in const [1.15, 1.0]) {
          c.read(gameMapControllerProvider)!.setZoom?.call(zoom * step);
          await settle(tester, frames: 12);
        }
        await shoot(tester, 'stealth-visible/$_name-$name-${zoom == 1.0 ? 'far' : 'near'}');
      }, skip: !_enabled);
    }
  }

  // The owners' colours on the colour of the sea: mine, a red enemy and the darkest colours a country can get.
  testWidgets('stealth owner colours over sea', (tester) async {
    await loadFonts();
    useSize(tester, const Size(920, 520));
    await tester.pumpWidget(shootable(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: ColoredBox(
        color: const Color(0xFF2C4A62),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final owner in [Ui3dTheme.ownColor, const Color(0xFFE53935), const Color(0xFF8B0000),
              const Color(0xFF4A148C), const Color(0xFF3A2A35)])
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final t in const [UnitType.stealthFighter, UnitType.stealthBomber, UnitType.combatDrone, UnitType.submarine]) ...[
                ModelIcon.unit(t, owner: owner, size: 100),
                ModelIcon.unit(t, owner: owner, size: 44),
                const SizedBox(width: 24),
              ],
            ]),
        ]),
      ),
    )));
    await settle(tester, frames: 3);
    await shoot(tester, 'stealth-visible/$_name-owners-sea');
  }, skip: !_enabled);
}
