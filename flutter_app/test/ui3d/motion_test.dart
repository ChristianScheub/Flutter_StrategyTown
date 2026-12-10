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
    // The landing puff of dust is the last thing.
    expect(m.busy(1 + SceneMotion.moveTime(1) + SceneMotion.puffTime), isFalse);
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

  test('a hit shows, the attacker lunges, the dead sink away', () {
    final m = SceneMotion();
    final me = TestUnit(id: 'a', position: const Position(x: 0, y: 0), ownerID: 'me', type: UnitType.knight);
    final them = TestUnit(id: 'b', position: const Position(x: 1, y: 0), ownerID: 'ai', type: UnitType.knight, hp: 30);
    m.update(units: [me, them], buildings: const [], now: 0);
    expect(m.busy(0), isFalse);
    // My knight attacks: it used an action, theirs lost health.
    final hitMe = TestUnit(
        id: 'a', position: const Position(x: 0, y: 0), ownerID: 'me', type: UnitType.knight, actionsLeft: 1);
    final hurt = TestUnit(id: 'b', position: const Position(x: 1, y: 0), ownerID: 'ai', type: UnitType.knight, hp: 12);
    m.update(units: [hitMe, hurt], buildings: const [], now: 1);
    expect(m.busy(1), isTrue);
    final at = placed(hitMe);
    final lunged = m.place(at, 1 + SceneMotion.lungeTime * 0.33, field);
    final toward = IsoProjection.toBase(1.5, 0.5, field.standHeight(1, 0)) - at.ground;
    final moved = lunged.ground - at.ground;
    expect(moved.distance, greaterThan(5));
    expect(moved.dx * toward.dx + moved.dy * toward.dy, greaterThan(0), reason: 'towards the target');
    expect(m.place(at, 1 + SceneMotion.lungeTime, field).ground, at.ground);
    // Theirs is gone: it sinks away for a while.
    m.update(units: [hitMe], buildings: const [], now: 3);
    expect(m.busy(3), isTrue);
    expect(m.busy(3 + SceneMotion.textTime), isFalse);
  });

  test('harvesting where a unit stands plays the work and leaves when done', () {
    final m = SceneMotion();
    var amount = 25;
    Tile tileAt(int x, int y) => Tile(
          position: Position(x: x, y: y),
          type: TileType.forest,
          resourceType: amount > 0 ? ResourceType.wood : null,
          resourceAmount: amount,
        );
    m.update(units: [unit(2, 2)], buildings: const [], now: 0, tileAt: tileAt);
    m.update(units: [unit(2, 2)], buildings: const [], now: 0.5, tileAt: tileAt);
    expect(m.busy(0.5), isFalse, reason: 'nothing changed');
    amount = 15;
    m.update(units: [unit(2, 2)], buildings: const [], now: 1, tileAt: tileAt);
    expect(m.busy(1), isTrue);
    final at = placed(unit(2, 2));
    expect(m.place(at, 1 + SceneMotion.workTime / 8, field).ground, isNot(at.ground), reason: 'the unit swings');
    expect(m.busy(1 + SceneMotion.textTime + 0.2), isFalse);

    // Walking onto a tile with less on it is no harvest.
    amount = 25;
    m.update(units: [unit(3, 2)], buildings: const [], now: 5, tileAt: tileAt);
    amount = 10;
    m.update(units: [unit(2, 2)], buildings: const [], now: 6, tileAt: tileAt);
    expect(m.place(at, 6 + SceneMotion.workTime / 8, field).ground, isNot(at.ground), reason: 'that is the glide');
    expect(m.busy(6 + SceneMotion.moveTime(1) + SceneMotion.puffTime), isFalse);
  });
}
