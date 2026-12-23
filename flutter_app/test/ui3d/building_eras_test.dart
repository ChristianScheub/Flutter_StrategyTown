import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_city_frontend/ui3d/render/building_eras.dart';
import 'package:flutter_city_frontend/ui3d/render/models.dart';
import 'package:flutter_city_frontend/ui3d/render/scene.dart';
import 'package:flutter_city_frontend/ui3d/render/sprite_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  const at = Position(x: 0, y: 0);
  Building building(BuildingType type, String owner) => Building.create(type, at, ownerID: owner);

  test('the style is the era of the owner, but not before the building can be built', () {
    const eras = BuildingEras({'old': 1, 'new': 6}, own: 3);
    expect(eras.styleOf(building(BuildingType.farm, 'old')), 1);
    expect(eras.styleOf(building(BuildingType.farm, 'new')), 6);
    // a captured airfield stays one of its own time
    expect(eras.styleOf(building(BuildingType.airfield, 'old')), 5);
    // what is planned has no owner yet
    expect(eras.styleOf(building(BuildingType.farm, '')), 3);
  });

  test('the unlock eras come from the research tree', () {
    expect(BuildingEras.unlockEra(BuildingType.farm), 1);
    expect(BuildingEras.unlockEra(BuildingType.market), 3);
    expect(BuildingEras.unlockEra(BuildingType.dataCentre), 6);
  });

  test('a new era makes a new sprite of the same building', () {
    final models = ModelPainter(spriteSettleMs: 0, spriteBudgetUs: 1 << 30);
    final b = building(BuildingType.farm, 'me');
    final object = SceneObject(
        kind: SceneKind.building,
        id: b.id,
        position: at,
        own: true,
        building: b,
        ground: const Offset(50, 80),
        hitBox: Rect.zero,
        order: 0);
    void frame() {
      final recorder = ui.PictureRecorder();
      models.beginFrame(sprites: const SpriteGrid(1, 1, 0, 0));
      models.cachedObject(Canvas(recorder), object, const Color(0xFF2F6FD6), 0);
      recorder.endRecording().dispose();
    }

    models.eras = const BuildingEras({'me': 1});
    frame();
    frame();
    expect(models.spriteCount, 1);
    models.eras = const BuildingEras({'me': 4});
    frame();
    expect(models.spriteCount, 2);
    models.dispose();
  });
}
