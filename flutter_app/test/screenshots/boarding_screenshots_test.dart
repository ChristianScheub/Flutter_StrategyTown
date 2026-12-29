// A stack and a single unit boarding their own ship on the real game screen, in German, portrait and landscape
// (docs/pr-screenshots/boarding/). The notices name no font family, so the test engine draws them as boxes: for the
// pictures give `HudStyle.notices` the family 'Roboto' while taking them.
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';
import 'shot_tools.dart';
import 'unit_bar_scene.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');
const _sea = Position(x: 12, y: 12);
const _shore = Position(x: 11, y: 12);

VideoScene _scene(int soldiers, {UnitType carrier = UnitType.galley, Position at = _sea}) {
  final map = testMap(tiles: [for (var x = 12; x < 24; x++) for (var y = 0; y < 24; y++) water(x, y)]);
  final s = world(map, [
    unitAt(carrier, at.x, at.y, id: 'boat'),
    if (carrier == UnitType.galley) unitAt(UnitType.archer, at.x, at.y, id: 'archer'),
    for (var i = 0; i < soldiers; i++) unitAt(UnitType.soldierTroop, _shore.x, _shore.y, id: 's$i'),
  ], buildings: [
    Building.create(BuildingType.cityCenter, const Position(x: 4, y: 4), ownerID: 'player'),
    Building.create(BuildingType.cityCenter, const Position(x: 4, y: 20), ownerID: 'ai_player'),
    if (carrier == UnitType.transportPlane) Building.create(BuildingType.airfield, at, ownerID: 'player'),
  ]);
  return VideoScene(carrier == UnitType.galley ? s.copyWith(cargo: {'boat': ['archer']}) : s, _shore, _sea, _sea);
}

void main() {
  setUpAll(loadFonts);
  farShip();
  for (final (name, size, scale) in const [
    ('portrait-13', Size(390, 844), 1.3),
    ('portrait-20', Size(390, 844), 2.0),
    ('landscape-13', Size(844, 390), 1.3),
    ('landscape-20', Size(844, 390), 2.0),
  ]) {
    for (final (kind, soldiers, carrier, at) in const [
      ('all', 2, UnitType.galley, _sea),
      ('some', 3, UnitType.galley, _sea),
      ('plane', 5, UnitType.transportPlane, Position(x: 11, y: 11)),
    ]) {
      testWidgets('boarding $kind $name', (tester) async {
        tester.platformDispatcher.localesTestValue = [const Locale('de')];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        final c = await openGame(tester, _scene(soldiers, carrier: carrier, at: at), size: size, scale: scale, select: false, zoom: 0.8);
        GameMap3D map() => tester.widget<GameMap3D>(find.byType(GameMap3D));
        map().onTroopTap!(_shore, UnitType.soldierTroop);
        await settle(tester, frames: 4);
        map().onTileTap(at);
        await settle(tester, frames: 8);
        await shoot(tester, 'boarding/$kind-$name-1-card');
        await tester.tap(find.byType(FilledButton).last);
        await settle(tester, frames: 6);
        await shoot(tester, 'boarding/$kind-$name-2-notice');
        final room = carrier == UnitType.galley ? 2 : 4;
        expect(c.read(gameStateProvider).cargo['boat']!.where((id) => id.startsWith('s')), hasLength(soldiers < room ? soldiers : room));
      }, skip: !_enabled);
    }
  }
  testWidgets('"Send to" onto a ship with a passenger: no question, the unit boards', (tester) async {
    final c = await openGame(tester, _scene(1), size: const Size(390, 844), select: false);
    c.read(gameControllerProvider).selectUnit('s0');
    await settle(tester, frames: 8);
    await tester.tap(find.byKey(const ValueKey('travel')));
    await settle(tester, frames: 4);
    final state = tester.state<GameMap3DState>(find.byType(GameMap3D));
    await tester.tapAt(tileOnScreen(tester, _sea));
    await settle(tester, frames: 8);
    expect(state.mounted, isTrue);
    expect(find.byType(AlertDialog), findsNothing);
    expect(c.read(gameStateProvider).cargo['boat'], contains('s0'));
  }, skip: !_enabled);
}

/// The card for a ship farther off (it says how long the way takes).
void farShip() {
  for (final (name, size, scale) in const [
    ('portrait-13', Size(390, 844), 1.3),
    ('portrait-20', Size(390, 844), 2.0),
    ('landscape-13', Size(844, 390), 1.3),
    ('landscape-20', Size(844, 390), 2.0),
  ]) {
    testWidgets('boarding a ship farther off $name', (tester) async {
      tester.platformDispatcher.localesTestValue = [const Locale('de')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final scene = _scene(2);
      const from = Position(x: 9, y: 12);
      final state = scene.state.copyWith(
          units: [for (final u in scene.state.units) u.id.startsWith('s') && u.position == _shore ? u.copyWith(position: from) : u]);
      await openGame(tester, VideoScene(state, from, scene.enemy, scene.goal), size: size, scale: scale, select: false, zoom: 0.7);
      GameMap3D map() => tester.widget<GameMap3D>(find.byType(GameMap3D));
      map().onTroopTap!(from, UnitType.soldierTroop);
      await settle(tester, frames: 4);
      map().onTileTap(_sea);
      await settle(tester, frames: 8);
      await shoot(tester, 'boarding/far-$name-card');
    }, skip: !_enabled);
  }
}
