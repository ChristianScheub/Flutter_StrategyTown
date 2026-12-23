import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_city_frontend/ui3d/hud/model_icon.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// The units and buildings with drawings of their own must not look like each
/// other, nor like the plane, ship or hall they were drawn as before.
void main() {
  Future<String> picture({UnitType? unit, BuildingType? building}) async {
    final recorder = ui.PictureRecorder();
    debugDrawModelIcon(Canvas(recorder), const Size(64, 64), unit: unit, building: building);
    final drawn = recorder.endRecording();
    final image = await drawn.toImage(64, 64);
    final bytes = (await image.toByteData())!.buffer.asUint8List();
    image.dispose();
    drawn.dispose();
    return String.fromCharCodes(bytes);
  }

  Future<void> expectAllDifferent(Map<String, String> pictures) async {
    final seen = <String, String>{};
    for (final e in pictures.entries) {
      expect(seen[e.value], isNull, reason: '${e.key} looks like ${seen[e.value]}');
      seen[e.value] = e.key;
    }
  }

  test('helicopters, the airship, missiles and the warhead look like no plane and not alike', () async {
    await expectAllDifferent({
      for (final t in const [
        UnitType.fighter,
        UnitType.attackHelicopter,
        UnitType.aswHelicopter,
        UnitType.transportHelicopter,
        UnitType.airship,
        UnitType.v2Rocket,
        UnitType.cruiseMissile,
        UnitType.ballisticMissile,
        UnitType.icbm,
        UnitType.nuclearWarhead,
      ])
        t.name: await picture(unit: t),
    });
  });

  test('submarines and the carrier look like no surface ship and not alike', () async {
    await expectAllDifferent({
      for (final t in const [
        UnitType.destroyer,
        UnitType.submarine,
        UnitType.nuclearSubmarine,
        UnitType.missileSubmarine,
        UnitType.unmannedSubmarine,
        UnitType.carrier,
      ])
        t.name: await picture(unit: t),
    });
  });

  test('the five special buildings look different from each other', () async {
    await expectAllDifferent({
      for (final b in const [
        BuildingType.missileSilo,
        BuildingType.manhattanProject,
        BuildingType.missileDefence,
        BuildingType.dataCentre,
        BuildingType.spaceCentre,
      ])
        b.name: await picture(building: b),
    });
  });
}
