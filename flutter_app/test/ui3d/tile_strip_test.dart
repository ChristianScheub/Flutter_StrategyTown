// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/tile_strip_3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

void main() {
  const city = Position(x: 5, y: 5);
  GameState tile() => world(testMap(), [
        unitAt(UnitType.miner, 5, 5, id: 'm2'),
        unitAt(UnitType.miner, 5, 5, id: 'm1'),
        unitAt(UnitType.lumberjack, 5, 5, id: 'l1'),
        unitAt(UnitType.farmer, 9, 9, id: 'away'),
      ], buildings: [
        Farm.create(city, ownerID: 'player'),
      ]);

  List<TileStripItem> items(GameState s, Selection sel, List<String> log) =>
      tileStripItems(s, ResolvedSelection(sel, s),
          onUnit: (id) => log.add('unit $id'),
          onBuilding: (id) => log.add('building $id'),
          onKind: (at, type) => log.add('kind ${type.name}'));

  test('a worker on a busy tile: the building, its kind with 1 / 2, the other kinds', () {
    final s = tile();
    final log = <String>[];
    final strip = items(s, const Selection(unitId: 'm1'), log);
    expect(strip.map((i) => i.label), ['Farm', 'Miner', 'Lumberjack']);
    expect(strip[1].count, '1 / 2');
    expect(strip[1].selected, isTrue);
    strip[1].onTap!();
    strip[0].onTap!();
    strip[2].onTap!();
    expect(log, ['unit m2', 'building ${s.getBuildingAt(city)!.id}', 'kind lumberjack']);
    // From the second miner, the next is the first again.
    items(s, const Selection(unitId: 'm2'), log)[1].onTap!();
    expect(log.last, 'unit m1');
  });

  test('the building selected: the units there to choose from', () {
    final s = tile();
    final strip = items(s, Selection(buildingId: s.getBuildingAt(city)!.id), []);
    expect(strip.map((i) => i.label), ['Farm', '2 Miners', 'Lumberjack']);
    expect(strip.first.selected, isTrue);
  });

  test('nothing when the unit is alone on its tile', () {
    expect(items(tile(), const Selection(unitId: 'away'), []), isEmpty);
  });

  testWidgets('the chip of the selected kind steps on when tapped', (tester) async {
    final s = tile();
    final log = <String>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: TileStrip3D(items: items(s, const Selection(unitId: 'm1'), log)))));
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('strip-miner')));
    expect(log, ['unit m2']);
  });
}
