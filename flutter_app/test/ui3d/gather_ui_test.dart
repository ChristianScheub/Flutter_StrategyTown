// Gathering units from several tiles on the real game screen, and the one order given to them.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/ui3d/hud/gather_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/troop_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';
import '../screenshots/shot_tools.dart';
import '../screenshots/unit_bar_scene.dart';

const _solo = Position(x: 12, y: 12);
const _archers = Position(x: 11, y: 12);
const _troops = Position(x: 12, y: 11);
const _knights = Position(x: 11, y: 13);
const _foe = Position(x: 13, y: 12);

/// A soldier, and beside it 2 Archers, 3 Soldier Troops and 2 Knights; 4 enemy Soldier Troops on the other side.
VideoScene gatherScene() {
  Unit u(UnitType t, Position at, String id, {String owner = 'player'}) => unitAt(t, at.x, at.y, id: id, owner: owner);
  final s = world(testMap(), [
    u(UnitType.soldierTroop, _solo, 'solo'),
    for (var i = 0; i < 2; i++) u(UnitType.archer, _archers, 'b$i'),
    for (var i = 0; i < 3; i++) u(UnitType.soldierTroop, _troops, 'c$i'),
    for (var i = 0; i < 2; i++) u(UnitType.knight, _knights, 'd$i'),
    for (var i = 0; i < 4; i++) u(UnitType.soldierTroop, _foe, 'foe$i', owner: 'ai_player'),
  ], buildings: [
    Building.create(BuildingType.cityCenter, const Position(x: 7, y: 8), ownerID: 'player'),
    Building.create(BuildingType.cityCenter, const Position(x: 19, y: 17), ownerID: 'ai_player'),
  ], war: true);
  return VideoScene(s, _solo, _foe, _foe);
}

GameMap3D _map(WidgetTester tester) => tester.widget<GameMap3D>(find.byType(GameMap3D));

Future<void> _tapTile(WidgetTester tester, Position p) async {
  _map(tester).onTileTap(p);
  await settle(tester, frames: 8);
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(ValueKey(key)));
  await settle(tester, frames: 8);
}

Future<ProviderContainer> _open(WidgetTester tester, {Size size = portrait, double scale = 1.0}) async {
  final scene = gatherScene();
  final c = await openGame(tester, scene, size: size, scale: scale, zoom: 0.8, select: false);
  _map(tester).onUnitTap('solo');
  await settle(tester, frames: 10);
  return c;
}

String _title(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('gatherTitle'))).data!;

void main() {
  setUpAll(loadFonts);

  testWidgets('one unit: the others standing with it show "+", tapping adds and takes out', (tester) async {
    await _open(tester);
    expect(_map(tester).gather, {_solo: true, _archers: false, _troops: false, _knights: false});
    expect(find.byKey(const ValueKey('gatherHint')), findsOneWidget);
    expect(find.text('Add all (+7)'), findsOneWidget);

    await _tapTile(tester, _archers);
    expect(_title(tester), '3 units selected');
    expect(_map(tester).gather[_archers], isTrue);
    expect(find.text('Add all (+5)'), findsOneWidget);
    expect(find.byKey(const ValueKey('gatherMove')), findsOneWidget);

    // The same tile again takes them out: the one soldier is selected as before.
    await _tapTile(tester, _archers);
    expect(find.byKey(const ValueKey('gatherBar')), findsNothing);
    expect(find.byKey(const ValueKey('gatherHint')), findsOneWidget);
  });

  testWidgets('"Add all" takes everyone who is free; the attack of them asks first and can be left', (tester) async {
    final c = await _open(tester);
    await _tapKey(tester, 'addAll');
    expect(_title(tester), '8 units selected');
    expect(find.byKey(const ValueKey('gatherMove')), findsNothing);
    expect(find.byKey(const ValueKey('addAll')), findsNothing);

    await _tapTile(tester, _foe);
    expect(find.byType(TroopAttackCard), findsOneWidget);

    // "Cancel" and Back go back to the group, which stays.
    await tester.tap(find.text('Cancel'));
    await settle(tester, frames: 6);
    expect(_title(tester), '8 units selected');
    await _tapTile(tester, _foe);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester, frames: 6);
    expect(find.byType(TroopAttackCard), findsNothing);
    expect(_title(tester), '8 units selected');

    int enemyHealth() => c
        .read(gameStateProvider)
        .units
        .where((u) => u.ownerID == 'ai_player')
        .fold(0, (sum, u) => sum + u.currentHealth);
    final before = enemyHealth();
    await _tapTile(tester, _foe);
    await tester.tap(find.textContaining('Attack ·'));
    await settle(tester, frames: 20);
    expect(enemyHealth(), lessThan(before));
    expect(find.byKey(const ValueKey('gatherBar')), findsNothing);
  });

  testWidgets('a tile they can all reach asks, then moves them there', (tester) async {
    final c = await _open(tester);
    await _tapTile(tester, _troops);
    expect(_title(tester), '4 units selected');
    const to = Position(x: 11, y: 11);
    await _tapTile(tester, to);
    expect(find.byType(TroopMoveCard), findsOneWidget);
    await tester.tap(find.text('Move (4)'));
    await settle(tester, frames: 12);
    final state = c.read(gameStateProvider);
    expect(state.units.where((u) => u.position == to).length, 4);
    expect(find.byKey(const ValueKey('gatherBar')), findsNothing);
  });

  testWidgets('a tile out of reach: a march of the whole group', (tester) async {
    final c = await _open(tester);
    await _tapKey(tester, 'addAll');
    await _tapTile(tester, const Position(x: 3, y: 3));
    expect(find.byKey(const Key('marchCard')), findsOneWidget);
    expect(find.text('March 8 units'), findsOneWidget);
    await tester.tap(find.byKey(const Key('marchGo')));
    await settle(tester, frames: 12);
    final runner = c.read(autoHarvestProvider);
    final marching = c.read(gameStateProvider).units.where((u) => u.ownerID == 'player' && runner.hasOrder(u.id));
    expect(marching.length, 8);
    expect(find.byKey(const ValueKey('gatherBar')), findsNothing);
  });

  testWidgets('sideways and with large text "Add all" stands in the unit\'s own bar', (tester) async {
    await _open(tester, size: landscape);
    expect(find.byKey(const ValueKey('gatherHint')), findsNothing);
    expect(find.byKey(const ValueKey('addAll')), findsOneWidget);
  });

  for (final size in const [Size(360, 640), Size(800, 330)]) {
    for (final scale in const [1.0, 1.3, 2.0]) {
      testWidgets('nothing overflows at ${size.width.toInt()}×${size.height.toInt()}, text $scale', (tester) async {
        await _open(tester, size: size, scale: scale);
        expect(find.byType(GatherHintRow), size.height > size.width && scale <= 1.3 ? findsOneWidget : findsNothing);
        await _tapTile(tester, _archers);
        expect(find.byType(GatherBar), findsOneWidget);
        await _tapKey(tester, 'addAll');
        await _tapTile(tester, _foe);
        expect(find.byType(TroopAttackCard), findsOneWidget);
        // The button of the attack is on the screen.
        final go = tester.getRect(find.byIcon(Icons.gps_fixed).last);
        expect(go.bottom, lessThanOrEqualTo(size.height));
        await tester.tap(find.text('Cancel'));
        await settle(tester, frames: 6);
        await _tapTile(tester, const Position(x: 11, y: 11));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
