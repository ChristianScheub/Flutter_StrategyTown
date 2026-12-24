// The backgrounds of the unit-controls design (docs/design/unit-controls/): the real map and HUD without the
// selection's panels. Needs tooling/plates.patch applied and --dart-define=PLATE=bar (or nobar).
@Tags(['screenshots'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'shot_tools.dart';
import 'unit_controls_common.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');
const _plate = String.fromEnvironment('PLATE');

/// Size of the screen part the game keeps: the full screen, or what a side column leaves (landscape).
const _sizes = {'l': landscape, 'lcol': Size(552, 330), 'ltab': Size(752, 330), 'p': portrait};

void main() {
  late VideoScene scene;
  setUpAll(() async {
    await loadFonts();
    scene = videoScene();
  });

  for (final size in _sizes.entries) {
    for (final (suffix, scale) in [('', 1.0), ('13', 1.3)]) {
      final name = '${size.key}$suffix';
      testWidgets('plates $name $_plate', (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.linux;
        try {
          final at = <String, Object>{};
          Future<void> take(
            String what, {
            bool travel = false,
            bool select = true,
            bool attack = false,
            VideoScene? of,
            String? building,
          }) async {
            final c = await openGame(
              tester,
              of ?? scene,
              buildingId: building,
              size: size.value,
              scale: scale,
              zoom: 0.75,
              travel: travel,
              select: select,
            );
            if (attack) {
              c.read(gameControllerProvider).attackTarget(unitId, scene.enemy);
              await tester.pump(const Duration(seconds: 4));
              await settle(tester, frames: 8);
            }
            // Notices of the order go away by themselves.
            await tester.pump(const Duration(seconds: 12));
            await settle(tester, frames: 6);
            // Sideways the game keeps the chosen tile clear of the panels (GameHud3D.cover): look a tile further south.
            final low = size.key == 'l' ? 1 : 0;
            c
                .read(gameMapControllerProvider)!
                .jumpToPosition
                ?.call(Position(x: scene.unit.x + low, y: scene.unit.y + low));
            await settle(tester, frames: 8);
            for (final (key, Position p) in [('unit', scene.unit), ('enemy', scene.enemy), ('goal', scene.goal)]) {
              final o = tileOnScreen(tester, p);
              at['$what-$key'] = [o.dx, o.dy];
            }
            await shoot(tester, '$name-$_plate-$what', ratio: 2);
          }

          final more = size.key == 'l' || size.key == 'p';
          if (_plate == 'bar') {
            await take('map', select: false);
            await take('selected');
            await take('after', attack: true);
            await take('travel', travel: true);
            if (more) {
              await take('multi', of: multiScene(scene));
              await take('civil', of: civilScene(scene));
              await take('building', of: buildingScene(scene), building: barracksId);
            }
          } else {
            await take('pick');
            if (more) await take('targets', of: targetsScene(scene));
          }
          File('$outDir/$name-$_plate.json').writeAsStringSync(jsonEncode(at));
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      }, skip: !_enabled || _plate.isEmpty);
    }
  }
}
