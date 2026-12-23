import 'package:flutter/painting.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/render/scene.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_detail.dart';
import 'package:flutter_city_frontend/ui3d/render/terrain_field.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// Zooming out the same map is seen with less on it: farms and mines go first, then the walls and the other buildings, the city centres
/// last; one after the other, never all at one zoom, and nothing comes back while the camera goes one way.
void main() {
  List<SceneObject> objects() {
    final field = TerrainField((x, y) => const Tile(position: Position(x: 0, y: 0), type: TileType.grass));
    var n = 0;
    Building at(BuildingType type) {
      n++;
      return Building.create(type, Position(x: n % 17, y: n ~/ 17), ownerID: 'p');
    }

    return SceneLayout.layout(
      field: field,
      units: [UnitFactory.createUnit(UnitType.settler, const Position(x: 3, y: 3), ownerID: 'p')],
      buildings: [
        for (var i = 0; i < 200; i++) at(BuildingType.farm),
        for (var i = 0; i < 100; i++) at(BuildingType.lumberCamp),
        for (var i = 0; i < 200; i++) at(BuildingType.wall),
        for (var i = 0; i < 20; i++) at(BuildingType.cityCenter),
      ],
    );
  }

  Map<BuildingType?, int> counted(List<SceneObject> all, double zoom) {
    final out = <BuildingType?, int>{};
    for (final o in SceneLayout.visible(all, null, detail: zoom)) {
      // (without a camera `visible` keeps all: the filter is asked directly)
      if (SceneDetail.shows(o, zoom)) out[o.building?.type] = (out[o.building?.type] ?? 0) + 1;
    }
    return out;
  }

  test('close up all of it shows; further out the outposts go first, then the walls; the city centres and the units stay', () {
    final all = objects();
    final near = counted(all, 1.0);
    expect(near[BuildingType.farm], 200);
    expect(near[BuildingType.wall], 200);
    expect(near[BuildingType.cityCenter], 20);

    final mid = counted(all, 0.4);
    expect(mid[BuildingType.wall], 200, reason: 'walls still all there');
    expect(mid[BuildingType.farm]!, inInclusiveRange(40, 160), reason: 'the outposts are thinning out, not all gone and not all there');

    final far = counted(all, 0.29);
    expect(far[BuildingType.farm] ?? 0, 0);
    expect(far[BuildingType.lumberCamp] ?? 0, 0);
    expect(far[BuildingType.wall]!, inInclusiveRange(20, 199), reason: 'the walls are thinning out');

    final farthest = counted(all, 0.2);
    expect(farthest.keys, unorderedEquals([BuildingType.cityCenter, null]), reason: 'the cities and the units (no building)');
    expect(farthest[BuildingType.cityCenter], 20);
    expect(farthest[null], 1);
    expect(counted(all, 0.05), isEmpty, reason: 'a few pixels wide, the cities and units are gone too');
  });

  test('thins out step by step: nothing comes back as the camera goes further out, and no step takes a third at once', () {
    final all = objects();
    Set<String> at(double zoom) => {for (final o in all) if (SceneDetail.shows(o, zoom)) o.id};
    var last = at(0.7);
    for (var zoom = 0.69; zoom > 0.15; zoom -= 0.01) {
      final now = at(zoom);
      expect(last.containsAll(now), isTrue, reason: 'at $zoom nothing is shown that was gone');
      expect(last.length - now.length, lessThan(all.length / 3), reason: 'no jump at $zoom');
      last = now;
    }
  });

  test('the camera leaves the hidden things out of what it draws and taps, and keeps what is selected', () {
    final all = objects();
    final farm = all.firstWhere((o) => o.building?.type == BuildingType.farm);
    final camera = IsoCamera.atTile(farm.position.x, farm.position.y, zoom: 0.2, viewport: const Size(800, 600));
    expect(SceneDetail.shows(farm, 0.2), isFalse);
    expect(SceneLayout.visible(all, camera, detail: 0.2).map((o) => o.id), isNot(contains(farm.id)));
    expect(SceneLayout.visible(all, camera, detail: 0.2, keep: {farm.id}).map((o) => o.id), contains(farm.id));
    expect(SceneLayout.visible(all, camera).map((o) => o.id), contains(farm.id), reason: 'without a zoom everything');
  });
}
