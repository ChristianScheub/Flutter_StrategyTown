// Marines in the water on the real game screen, in German, portrait and landscape (docs/pr-screenshots/marines-swim/):
// the tiles they can reach, the figure with its waterline, the unit's card and the way over the sea with its rounds.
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
const _far = Position(x: 17, y: 12);

VideoScene _scene(Position at) {
  final map = testMap(tiles: [for (var x = 12; x < 24; x++) for (var y = 0; y < 24; y++) water(x, y)]);
  final s = world(map, [
    unitAt(UnitType.marines, at.x, at.y, id: 'marine'),
  ], buildings: [
    Building.create(BuildingType.cityCenter, const Position(x: 4, y: 4), ownerID: 'player'),
    Building.create(BuildingType.cityCenter, const Position(x: 4, y: 20), ownerID: 'ai_player'),
  ]);
  return VideoScene(s, at, _sea, _sea);
}

void main() {
  setUpAll(loadFonts);
  for (final (name, size) in const [
    ('portrait', Size(390, 844)),
    ('landscape', Size(844, 390)),
    ('small', Size(360, 640)),
  ]) {
    Future<void> open(WidgetTester tester, Position at) async {
      tester.platformDispatcher.localesTestValue = [const Locale('de')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      await openGame(tester, _scene(at), size: size, scale: 1.3, select: false, zoom: 1.1);
    }

    testWidgets('marines on the shore $name', (tester) async {
      await open(tester, _shore);
      tester.widget<GameMap3D>(find.byType(GameMap3D)).onTileTap(_shore);
      await settle(tester, frames: 10);
      await shoot(tester, 'marines-swim/$name-1-green');
    }, skip: !_enabled);

    testWidgets('marines in the water $name', (tester) async {
      await open(tester, _sea);
      tester.widget<GameMap3D>(find.byType(GameMap3D)).onTileTap(_sea);
      await settle(tester, frames: 10);
      await shoot(tester, 'marines-swim/$name-2-swimming');
    }, skip: !_enabled);

    testWidgets('marines sent over the sea $name', (tester) async {
      await open(tester, _shore);
      tester.widget<GameMap3D>(find.byType(GameMap3D)).onTileTap(_shore);
      await settle(tester, frames: 8);
      await tester.tap(find.byKey(const ValueKey('travel')));
      await settle(tester, frames: 4);
      await tester.tapAt(tileOnScreen(tester, _far));
      await settle(tester, frames: 12);
      await shoot(tester, 'marines-swim/$name-3-way');
    }, skip: !_enabled);
  }
}
