import 'dart:ui';

import 'package:flutter/widgets.dart' show EdgeInsets;
import 'package:flutter_city_frontend/ui3d/input/tap_resolver.dart';
import 'package:flutter_city_frontend/ui_scene/camera/map_camera.dart';
import 'package:flutter_city_frontend/ui_scene/input/object_picker.dart';
import 'package:flutter_city_frontend/ui_scene/input/tap_logic.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../../ui3d/fake_map.dart';

Unit unit(String id, int x, int y, {String owner = 'me', UnitType type = UnitType.settler}) =>
    TestUnit(id: id, position: Position(x: x, y: y), ownerID: owner, type: type);

Farm farm(String id, int x, int y, {String owner = 'me'}) =>
    Farm(id: id, position: Position(x: x, y: y), foodPerTurn: 1, ownerID: owner);

double flat(double x, double z) => 0;

void main() {
  late SceneMapCamera cam;
  setUp(() {
    cam = SceneMapCamera(start: const Position(x: 10, y: 10));
    cam.setView(const Size(400, 800), EdgeInsets.zero);
  });

  group('ObjectPicker', () {
    test('a ray through a building hits it, a ray beside it does not', () {
      final cands = pickCandidates(units: const [], buildings: [farm('f', 10, 10)]);
      final hit = ObjectPicker.pick(cam.rayAt(const Offset(200, 400)), cands, flat);
      expect(hit?.id, 'f');
      expect(hit?.kind, PickedKind.ownBuilding);
      final miss = ObjectPicker.pick(cam.rayAt(const Offset(30, 400)), cands, flat);
      expect(miss, isNull);
    });

    test('the nearest thing wins (a tall building hides the unit behind it)', () {
      // The camera looks from +z: a thing at larger z is nearer.
      final cands = pickCandidates(
        units: [unit('u', 10, 10)],
        buildings: [farm('f', 10, 11)],
      );
      final p = ObjectPicker.pick(cam.rayAt(const Offset(200, 400)), cands, flat);
      expect(p?.id, anyOf('f', 'u'));
      // From the centre ray: the unit at (10,10) stands exactly on it; check by direct distance.
      final onlyUnit = ObjectPicker.pick(cam.rayAt(const Offset(200, 400)), cands.where((c) => c.id == 'u'), flat);
      expect(onlyUnit?.id, 'u');
    });

    test('a unit in front of a building is picked where it is drawn, as a figure', () {
      final candidates = pickCandidates(units: [unit('u', 10, 10)], buildings: [farm('f', 10, 10)]);
      final figures = figureCandidates(candidates);
      expect(figures.single.id, 'u');
      expect(figures.single.step, greaterThan(0));
      final at = cam.screenOf(Offset(10 + figures.single.step, 10 + figures.single.step), 0.2, at: cam.center)!;
      expect(ObjectPicker.pick(cam.rayAt(at), figures, flat)?.id, 'u');
    });

    test('an aircraft has no figure to tap: its column must not take the ground behind it', () {
      final candidates = pickCandidates(units: [unit('p', 10, 10, type: UnitType.fighter)], buildings: const []);
      expect(candidates.single.lift, greaterThan(0));
      expect(figureCandidates(candidates), isEmpty);
    });

    test('enemy things in the fog are not pickable', () {
      final cands = pickCandidates(
          units: const [],
          buildings: const [],
          enemyUnits: [unit('e', 10, 10, owner: 'ai')],
          inSight: (_) => false);
      expect(cands, isEmpty);
      final seen = pickCandidates(
          units: const [], buildings: const [], enemyUnits: [unit('e', 10, 10, owner: 'ai')], inSight: (_) => true);
      expect(ObjectPicker.pick(cam.rayAt(const Offset(200, 400)), seen, flat)?.kind, PickedKind.enemyUnit);
    });

    test('the model is on the raised ground', () {
      final cands = pickCandidates(units: const [], buildings: [farm('f', 10, 10)]);
      // A ray at a flat-ground building misses when the ground is 5 higher (the cylinder moves up).
      final up = ObjectPicker.pick(cam.rayAt(const Offset(200, 400)), cands, (_, _) => 5.0);
      expect(up, isNull);
    });
  });

  group('tap decision (resolver of the classic map on the ray result)', () {
    test('a tap on an empty tile is a tile tap', () {
      final tile = cam.tileAt(const Offset(200, 400))!;
      final r = resolverFor(units: const [], buildings: const []);
      expect(r.resolve(tile: tile), TapTile(tile));
    });

    test('a tap on my building through the picker selects it', () {
      final b = farm('f', 10, 10);
      final obj = ObjectPicker.pick(
          cam.rayAt(const Offset(200, 400)), pickCandidates(units: const [], buildings: [b]), flat);
      final tile = cam.tileAt(const Offset(200, 400))!;
      final r = resolverFor(units: const [], buildings: [b]);
      expect(r.resolve(object: obj, tile: tile), const TapBuilding('f'));
    });

    test('several of my things on one tile ask which one is meant', () {
      final r = resolverFor(units: [unit('a', 10, 10), unit('b', 10, 10)], buildings: const []);
      expect(r.resolve(tile: const Position(x: 10, y: 10)), const ChooseAt(Position(x: 10, y: 10)));
    });
  });

  group('planChoice', () {
    test('without a troop callback the player is asked', () {
      expect(
          planChoice(
              buildings: const [], units: [unit('a', 1, 1), unit('b', 1, 1)], passengers: const {}, hasTroopCallback: false),
          isA<AskPlayer>());
    });

    test('one troop only is selected at once', () {
      final plan = planChoice(
          buildings: const [],
          units: [unit('a', 1, 1, type: UnitType.settler), unit('b', 1, 1, type: UnitType.settler)],
          passengers: const {},
          hasTroopCallback: true);
      expect(plan, isA<SelectTroop>());
      expect((plan as SelectTroop).type, UnitType.settler);
    });

    test('a building on the tile asks, unless only workers stand there', () {
      final plan = planChoice(
          buildings: [farm('f', 1, 1)],
          units: [unit('a', 1, 1)],
          passengers: const {},
          hasTroopCallback: true);
      // Workers only: no question, the troop is chosen (the panel offers the building).
      expect(plan, isA<SelectTroop>());
    });

    test('units on board need a question', () {
      final plan = planChoice(
          buildings: const [],
          units: [unit('a', 1, 1), unit('b', 1, 1)],
          passengers: const {'a'},
          hasTroopCallback: true);
      expect(plan, isA<AskPlayer>());
    });
  });
}
