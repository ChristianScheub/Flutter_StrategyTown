// "Send to" onto an enemy building on the real game screen, in German (docs/pr-screenshots/attack-order/): the message
// at the order, the chip with the flag, and the wait where the towers would destroy the unit. The notices name no font
// family, so the test engine draws them as boxes: for the pictures give `HudStyle.notices` the family 'Roboto' while
// taking them.
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';
import 'shot_tools.dart';
import 'unit_bar_scene.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');
const _from = Position(x: 8, y: 12);
const _at = Position(x: 14, y: 12);

VideoScene _scene(BuildingType type, {int health = 0}) {
  var rider = unitAt(UnitType.rider, _from.x, _from.y, id: 'u');
  if (health > 0) rider = rider.copyWith(combatCapability: rider.combatCapability!.copyWith(currentHealth: health));
  final s = world(testMap(), [rider], buildings: [
    Building.create(type, _at, ownerID: 'ai_player'),
    Building.create(BuildingType.cityCenter, const Position(x: 3, y: 3), ownerID: 'player'),
    Building.create(BuildingType.cityCenter, const Position(x: 20, y: 20), ownerID: 'ai_player'),
  ], war: true);
  return VideoScene(s, _from, _at, _at);
}

void main() {
  setUpAll(loadFonts);
  for (final (name, size, scale) in const [
    ('portrait-13', Size(390, 844), 1.3),
    ('portrait-20', Size(390, 844), 2.0),
    ('landscape-13', Size(844, 390), 1.3),
    ('landscape-20', Size(844, 390), 2.0),
    ('flat-20', Size(800, 330), 2.0),
  ]) {
    for (final (kind, type, health) in const [('farm', BuildingType.farm, 0), ('risky', BuildingType.defensiveTower, 1)]) {
      testWidgets('attack order $kind $name', (tester) async {
        tester.platformDispatcher.localesTestValue = [const Locale('de')];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        final c = await openGame(tester, _scene(type, health: health), size: size, scale: scale, select: false, zoom: 0.6);
        c.read(gameControllerProvider).selectUnit('u');
        await settle(tester, frames: 8);
        await tester.tap(find.byKey(const ValueKey('travel')));
        await settle(tester, frames: 4);
        tester.widget<GameMap3D>(find.byType(GameMap3D)).onTileTap(_at);
        await settle(tester, frames: 8);
        await shoot(tester, 'attack-order/$kind-$name-1-order');
        await tester.pump(const Duration(seconds: 5));
        await settle(tester, frames: 8);
        await shoot(tester, 'attack-order/$kind-$name-2-chip');
        expect(c.read(autoHarvestProvider).hasOrder('u'), isTrue);
      }, skip: !_enabled);
    }
  }
}
