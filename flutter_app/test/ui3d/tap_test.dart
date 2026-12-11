import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/input/tap_resolver.dart';
import 'package:flutter_city_frontend/ui3d/render/scene.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart';
import 'package:flutter/painting.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

Unit settler(String id, int x, int y, {String owner = 'me'}) =>
    TestUnit(id: id, position: Position(x: x, y: y), ownerID: owner);

Farm farm(String id, int x, int y, {String owner = 'me'}) =>
    Farm(id: id, position: Position(x: x, y: y), foodPerTurn: 1, ownerID: owner);

void main() {
  const here = Position(x: 2, y: 3);

  group('TapResolver (the rules of the 2D map)', () {
    test('an empty tile is selected', () {
      const r = TapResolver(units: [], buildings: []);
      expect(r.resolve(tile: here), const TapTile(here));
    });

    test('my unit is selected, also by tapping its tile', () {
      final r = TapResolver(units: [settler('a', 2, 3)], buildings: const []);
      expect(r.resolve(tile: here), const TapUnit('a'));
      expect(r.resolve(object: const PickedObject(PickedKind.ownUnit, 'a', here), tile: const Position(x: 0, y: 0)),
          const TapUnit('a'));
    });

    test('my building is selected', () {
      final r = TapResolver(units: const [], buildings: [farm('f', 2, 3)]);
      expect(r.resolve(tile: here), const TapBuilding('f'));
    });

    test("the opponent's things are targets: a tile tap", () {
      final r = TapResolver(
        units: const [],
        buildings: const [],
        enemyUnits: [settler('e', 2, 3, owner: 'ai')],
        enemyBuildings: [farm('g', 5, 5, owner: 'ai')],
      );
      expect(r.resolve(tile: here), const TapTile(here));
      expect(r.resolve(object: const PickedObject(PickedKind.enemyBuilding, 'g', Position(x: 5, y: 5)), tile: here),
          const TapTile(Position(x: 5, y: 5)));
    });

    test('a selected unit that can go onto my building or boat goes there', () {
      final r = TapResolver(
        units: [settler('a', 0, 0), settler('boat', 2, 3)],
        buildings: [farm('f', 4, 4)],
        selectedUnitId: 'a',
        validMoves: const [here, Position(x: 4, y: 4)],
      );
      expect(r.resolve(object: const PickedObject(PickedKind.ownUnit, 'boat', here), tile: here), const TapTile(here));
      expect(
          r.resolve(
              object: const PickedObject(PickedKind.ownBuilding, 'f', Position(x: 4, y: 4)),
              tile: const Position(x: 4, y: 4)),
          const TapTile(Position(x: 4, y: 4)));
      // Tapping the selected unit itself still selects it.
      expect(r.resolve(object: const PickedObject(PickedKind.ownUnit, 'a', Position(x: 0, y: 0)), tile: here),
          const TapUnit('a'));
    });

    test('with a unit selected, the ground under the finger beats a tall model in front of it', () {
      const tower = Position(x: 4, y: 4), behind = Position(x: 3, y: 3);
      final r = TapResolver(
        units: [settler('a', 2, 2), settler('b', 5, 5)],
        buildings: [farm('t', 4, 4)],
        enemyUnits: [settler('e', 6, 6, owner: 'ai')],
        selectedUnitId: 'a',
        validMoves: const [behind, tower],
      );
      expect(r.resolve(object: const PickedObject(PickedKind.ownBuilding, 't', tower), tile: behind),
          const TapTile(behind));
      expect(r.resolve(object: const PickedObject(PickedKind.ownUnit, 'b', Position(x: 5, y: 5)), tile: behind),
          const TapTile(behind));
      // The foot of the tower is still the tower's tile.
      expect(
          r.resolve(object: const PickedObject(PickedKind.ownBuilding, 't', tower), tile: tower), const TapTile(tower));
      // The opponent's things stay targets; ground the unit cannot reach does not count.
      expect(r.resolve(object: const PickedObject(PickedKind.enemyBuilding, '', Position(x: 7, y: 7)), tile: behind),
          const TapTile(Position(x: 7, y: 7)));
      expect(r.resolve(object: const PickedObject(PickedKind.enemyUnit, '', Position(x: 6, y: 6)), tile: behind),
          const TapTile(Position(x: 6, y: 6)));
      expect(
          r.resolve(object: const PickedObject(PickedKind.ownBuilding, 't', tower), tile: const Position(x: 9, y: 9)),
          const TapTile(tower),
          reason: 'the tower itself is reachable, as before');
      // Without a selected unit the model is selected as before.
      final idle = TapResolver(units: const [], buildings: [farm('t', 4, 4)], validMoves: const [behind]);
      expect(idle.resolve(object: const PickedObject(PickedKind.ownBuilding, 't', tower), tile: behind),
          const TapBuilding('t'));
    });

    test('several of my things on one tile ask which one', () {
      final r = TapResolver(units: [settler('a', 2, 3)], buildings: [farm('f', 2, 3)]);
      expect(r.resolve(tile: here), const ChooseAt(here));
      expect(
          r.resolve(object: const PickedObject(PickedKind.ownBuilding, 'f', here), tile: here), const ChooseAt(here));
    });
  });

  group('SceneLayout', () {
    final field = FakeMap().field;

    test('objects are ordered back to front, units after buildings on a tile', () {
      final scene = SceneLayout.build(
        field: field,
        units: [settler('front', 5, 5), settler('back', 1, 1), settler('onfarm', 3, 3)],
        buildings: [farm('f', 3, 3)],
      );
      expect(scene.map((o) => o.id), ['back', 'f', 'onfarm', 'front']);
    });

    test('a tap on a model hits the front-most one', () {
      final scene = SceneLayout.build(field: field, units: [settler('u', 3, 3)], buildings: [farm('f', 2, 2)]);
      final unit = scene.firstWhere((o) => o.id == 'u');
      final hit = SceneLayout.hit(scene, unit.anchor.translate(0, -10));
      expect(hit?.id, 'u');
      expect(hit?.kind, PickedKind.ownUnit);
      final farmObj = scene.firstWhere((o) => o.id == 'f');
      expect(SceneLayout.hit(scene, farmObj.ground.translate(0, -40))?.id, 'f');
      expect(SceneLayout.hit(scene, IsoProjection.toBase(20.5, 20.5)), isNull);
    });

    test('enemy models are reported as enemies', () {
      final scene = SceneLayout.build(
          field: field, units: const [], buildings: const [], enemyUnits: [settler('e', 0, 0, owner: 'ai')]);
      expect(SceneLayout.hit(scene, scene.single.anchor.translate(0, -8))?.kind, PickedKind.enemyUnit);
    });

    test('units sharing a tile stand apart', () {
      final scene =
          SceneLayout.build(field: field, units: [settler('a', 0, 0), settler('b', 0, 0)], buildings: const []);
      expect(scene[0].ground.dx, isNot(scene[1].ground.dx));
    });

    test('things far outside the view are left out', () {
      final cam = IsoCamera(centerX: 0, centerY: 0, viewport: const Size(400, 300));
      final scene = SceneLayout.build(
          field: field, units: [settler('near', 0, 0), settler('far', 300, 300)], buildings: const [], camera: cam);
      expect(scene.map((o) => o.id), ['near']);
    });
  });

  group('target markers', () {
    final field = FakeMap().field;
    const there = Position(x: 4, y: 4);
    final scene = SceneLayout.build(
        field: field, units: const [], buildings: const [], enemyUnits: [settler('e', there.x, there.y, owner: 'ai')]);
    final top = ScenePainter.targetTops(scene, {there})[there]!;
    final marker = ScenePainter.targetMarkerCenter(top);

    test('a tap on the marker above a target means that target', () {
      expect(ScenePainter.targetMarkerAt(scene, {there}, marker, 1), there);
      // A finger wide around it, also when zoomed in or out.
      expect(ScenePainter.targetMarkerAt(scene, {there}, marker.translate(18, 0), 1), there);
      expect(ScenePainter.targetMarkerAt(scene, {there}, marker.translate(0, 30), 0.5), there);
    });

    test('only targets have a marker, and only near it', () {
      expect(ScenePainter.targetMarkerAt(scene, const {}, marker, 1), isNull);
      expect(ScenePainter.targetMarkerAt(scene, {there}, marker.translate(40, 0), 1), isNull);
    });
  });
}
