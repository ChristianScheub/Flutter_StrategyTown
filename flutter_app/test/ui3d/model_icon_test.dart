import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/model_icon.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  testWidgets('every unit, building and resource has a drawn icon', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Wrap(children: [
        for (final t in UnitType.values) ModelIcon.unit(t, size: 30),
        for (final t in BuildingType.values) ModelIcon.building(t, size: 30),
        for (final t in ResourceType.values) ResourceIcon(t),
      ]),
    ));
    expect(tester.takeException(), isNull);
    expect(find.byType(ModelIcon), findsNWidgets(UnitType.values.length + BuildingType.values.length));
    expect(find.byType(ResourceIcon), findsNWidgets(ResourceType.values.length));
  });

  test('every unit and building type can be drawn without error', () {
    const size = Size(40, 40);
    var drawn = 0;
    for (final t in UnitType.values) {
      try {
        UnitFactory.createUnit(t, const Position(x: 0, y: 0), ownerID: '');
      } on UnsupportedError {
        continue; // the game cannot make it either (virtual units)
      }
      final r = ui.PictureRecorder();
      debugDrawModelIcon(Canvas(r), size, unit: t);
      r.endRecording().dispose();
      drawn++;
    }
    expect(drawn, greaterThan(UnitType.values.length ~/ 2));
    for (final t in BuildingType.values) {
      final r = ui.PictureRecorder();
      debugDrawModelIcon(Canvas(r), size, building: t);
      r.endRecording().dispose();
    }
  });
}
