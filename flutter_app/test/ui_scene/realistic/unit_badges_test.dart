import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_city_frontend/ui3d/render/general_badge.dart';
import 'package:flutter_city_frontend/ui_scene/camera/map_camera.dart';

import 'package:flutter_city_frontend/ui_scene/camera/view_geometry.dart';
import 'package:flutter_city_frontend/ui_scene/models/objects/badge_plan.dart';
import 'package:flutter_city_frontend/ui_scene/realistic/unit_badges_painter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  Unit unit(String id, String owner, {int x = 1, int actions = 1}) =>
      UnitFactory.createUnit(UnitType.knight, Position(x: x, y: 1), ownerID: owner).copyWith(id: id, actionsLeft: actions);

  test('one badge per owner and tile, with the counts of the classic map', () {
    final mine = [unit('a', 'me', actions: 0), unit('b', 'me'), unit('c', 'me', x: 2)];
    final theirs = [unit('d', 'you')];
    final groups = badgeGroups(mine, theirs, shown: {'a', 'b', 'c', 'd'}, selectedUnitId: 'b');
    expect([for (final g in groups) (g.lead.id, g.own, g.count, g.ready)],
        [('b', true, 2, 1), ('c', true, 1, 1), ('d', false, 1, 1)]);
  });

  test('units the map does not draw (fog of war) and passengers get no badge', () {
    final groups = badgeGroups([unit('a', 'me'), unit('b', 'me')], [unit('d', 'you')],
        shown: {'a', 'b'}, passengers: {'b'});
    expect([for (final g in groups) (g.lead.id, g.count)], [('a', 1)]);
  });

  test('projecting a point and casting a ray through it agree', () {
    const size = Size(800, 600);
    for (final zoom in [ViewGeometry.minZoom, 1.0, ViewGeometry.maxZoom]) {
      for (final screen in const [Offset(400, 300), Offset(20, 40), Offset(750, 560)]) {
        final ray = ViewGeometry.ray(screen, size, 3, 4, zoom);
        final back = ViewGeometry.project(ray.at(12), size, 3, 4, zoom)!;
        expect((back - screen).distance, lessThan(0.01));
      }
    }
  });

  test('the enemy general of a great battle carries a crown above his badge, the others none', () {
    const size = Size(800, 600);
    final camera = SceneMapCamera(start: const Position(x: 1, y: 1), heightAt: (_, _) => 0)
      ..setView(size, EdgeInsets.zero);
    final general = unit('g', 'you');
    final badges = ValueNotifier([
      PlacedBadge(
          unit: general, own: false, faded: false, selected: false, count: 1, ready: 1, color: const Color(0xFFFF0000),
          x: camera.aim.dx, y: 1, z: camera.aim.dy),
    ]);
    bool crowned(Position? at) {
      final canvas = TestRecordingCanvas();
      UnitBadgesPainter(camera: camera, badges: badges, general: at).paint(canvas, size);
      return canvas.invocations.any((i) =>
          i.invocation.memberName == #drawCircle && i.invocation.positionalArguments[1] == GeneralBadge.radius);
    }

    expect(crowned(general.position), isTrue);
    expect(crowned(const Position(x: 2, y: 1)), isFalse);
    expect(crowned(null), isFalse);
  });
}
