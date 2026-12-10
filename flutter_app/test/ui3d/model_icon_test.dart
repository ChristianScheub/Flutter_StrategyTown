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
}
