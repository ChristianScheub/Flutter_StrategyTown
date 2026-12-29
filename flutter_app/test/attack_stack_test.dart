// A stack sent against an enemy building by real taps, large text: the card says it attacks, and the stack shows that it waits,
// with "Go anyway" and "Stop".

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'auto_harvest/test_world.dart';
import 'screenshots/shot_tools.dart';
import 'screenshots/unit_bar_scene.dart';

const _from = Position(x: 8, y: 12);
const _at = Position(x: 14, y: 12);

VideoScene _scene() {
  final soldiers = [
    for (var i = 0; i < 3; i++)
      unitAt(UnitType.soldierTroop, _from.x, _from.y, id: 's$i'),
  ];
  final weak = [for (final u in soldiers) u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: 1))];
  final s = world(testMap(), weak, buildings: [
    Building.create(BuildingType.defensiveTower, _at, ownerID: 'ai_player'),
    Building.create(BuildingType.cityCenter, const Position(x: 3, y: 3), ownerID: 'player'),
    Building.create(BuildingType.cityCenter, const Position(x: 20, y: 20), ownerID: 'ai_player'),
  ], war: true);
  return VideoScene(s, _from, _at, _at);
}

void main() {
  setUpAll(loadFonts);
  for (final (name, size) in const [('portrait', Size(390, 844)), ('landscape', Size(844, 390)), ('flat', Size(800, 330))]) {
    testWidgets('attack with a stack $name', (tester) async {
      await openGame(tester, _scene(), size: size, scale: 2.0, select: false, zoom: 0.6);
      GameMap3D map() => tester.widget<GameMap3D>(find.byType(GameMap3D));
      map().onTroopTap!(_from, UnitType.soldierTroop);
      await settle(tester, frames: 6);
      map().onTileTap(_at);
      await settle(tester, frames: 10);
      expect(find.text('Attack (3)'), findsOneWidget);
      expect(find.byKey(const Key('marchGo')).hitTestable(), findsOneWidget);
      await tester.tap(find.byKey(const Key('marchGo')));
      await tester.pump(const Duration(seconds: 6));
      await settle(tester, frames: 8);
      map().onTroopTap!(_from, UnitType.soldierTroop);
      await settle(tester, frames: 8);
      // (the short notice over the map is gone)
      tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).last).removeCurrentSnackBar();
      await settle(tester, frames: 4);
      expect(find.byKey(const ValueKey('travel-waits')).hitTestable(at: Alignment.topLeft), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('troop-stop')));
      await settle(tester, frames: 4);
      expect(find.byKey(const ValueKey('travel-waits')), findsNothing);
      expect(find.byKey(const ValueKey('troop-stop')), findsNothing);
    });
  }
}
