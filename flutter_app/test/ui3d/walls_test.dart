import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_city_frontend/ui3d/render/models.dart';
import 'package:flutter_city_frontend/ui3d/render/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

void main() {
  final field = FakeMap().field;
  Building at(int x, int y, {BuildingType type = BuildingType.wall, String owner = 'me'}) =>
      Building.create(type, Position(x: x, y: y), ownerID: owner);
  Set<(int, int)> links(List<Building> mine, Position p, [List<Building> theirs = const []]) {
    final scene = SceneLayout.build(field: field, units: const [], buildings: mine, enemyBuildings: theirs);
    return {for (final l in scene.firstWhere((o) => o.position == p).links) (l.dx, l.dy)};
  }

  test('walls next to each other join, also to towers, not to other owners', () {
    final row = [at(0, 0), at(1, 0), at(2, 0), at(3, 0, type: BuildingType.defensiveTower)];
    expect(links(row, const Position(x: 1, y: 0)), {(1, 0), (-1, 0)});
    expect(links(row, const Position(x: 2, y: 0)), {(1, 0), (-1, 0)});
    expect(links([at(0, 0)], const Position(x: 0, y: 0)), isEmpty);
    expect(links([at(0, 0)], const Position(x: 0, y: 0), [at(1, 0, owner: 'ai')]), isEmpty);
  });

  test('a corner joins across only where the sides do not', () {
    expect(links([at(0, 0), at(1, 1)], const Position(x: 0, y: 0)), {(1, 1)});
    expect(links([at(0, 0), at(1, 0), at(1, 1)], const Position(x: 0, y: 0)), {(1, 0)});
  });

  test('joined walls draw', () async {
    final scene = SceneLayout.build(
        field: field, units: const [], buildings: [at(0, 0), at(1, 0), at(0, 1), at(1, 1), at(2, 2)]);
    final models = ModelPainter();
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    for (final o in scene) {
      models.building(c, o.building!, o.ground, const Color(0xFF2F6FD6), 0, links: o.links);
    }
    rec.endRecording().dispose();
  });
}
