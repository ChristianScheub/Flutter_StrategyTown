import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/render/motion.dart';
import 'package:flutter_city_frontend/ui3d/render/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

void main() {
  final field = FakeMap().field;
  TestUnit unit(int x, int y) => TestUnit(id: 'u', position: Position(x: x, y: y), ownerID: 'p');
  SceneObject placed(TestUnit u) => SceneLayout.build(field: field, units: [u], buildings: const []).single;

  test('a unit that moved one tile glides there with a hop', () {
    final m = SceneMotion();
    m.update(units: [unit(0, 0)], buildings: const [], now: 0);
    expect(m.busy(0), isFalse, reason: 'nothing grows when the map first looks');
    m.update(units: [unit(1, 0)], buildings: const [], now: 1);
    expect(m.busy(1), isTrue);
    final target = placed(unit(1, 0));
    final start = m.place(target, 1, field);
    final from = IsoProjection.toBase(0.5, 0.5, field.standHeight(0, 0));
    expect((start.ground - from).distance, lessThan(1e-6));
    final half = m.place(target, 1 + SceneMotion.moveTime(1) / 2, field);
    expect(half.lift, greaterThan(target.lift));
    final end = m.place(target, 1 + SceneMotion.moveTime(1), field);
    expect(end.ground, target.ground);
    expect(m.busy(1 + SceneMotion.moveTime(1)), isFalse);
  });

  test('a long jump is not animated', () {
    final m = SceneMotion();
    m.update(units: [unit(0, 0)], buildings: const [], now: 0);
    m.update(units: [unit(20, 0)], buildings: const [], now: 1);
    final target = placed(unit(20, 0));
    expect(m.place(target, 1, field).ground, target.ground);
  });

  test('something new grows out of the ground', () {
    final m = SceneMotion();
    m.update(units: const [], buildings: const [], now: 0);
    m.update(units: [unit(2, 2)], buildings: const [], now: 1);
    expect(m.grow('u', 1), closeTo(0, 1e-9));
    expect(m.grow('u', 1 + SceneMotion.appearTime * 0.6), greaterThan(0.9));
    expect(m.grow('u', 1 + SceneMotion.appearTime), closeTo(1, 1e-9));
    expect(m.grow('other', 1), 1);
  });
}
