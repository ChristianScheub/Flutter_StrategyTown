// The realistic map keeps what is selected free of the panels, by the rules of the classic one.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/widgets/free_view.dart';
import 'package:flutter_city_frontend/ui_scene/camera/camera_handover.dart';
import 'package:flutter_city_frontend/ui_scene/camera/map_camera.dart';
import 'package:flutter_city_frontend/ui_scene/camera/scene_reveal.dart';
import 'package:flutter_city_frontend/ui_scene/map_render_input.dart';
import 'package:flutter_city_frontend/ui_scene/models/objects_layer.dart';
import 'package:flutter_city_frontend/widgets/map_controller.dart';
import 'package:flutter_city_frontend/widgets/map_description.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../../auto_harvest/test_world.dart';

const at = Position(x: 20, y: 20);

void main() {
  for (final (label, size, top, sheet) in const [
    ('upright 390x844', Size(390, 844), 110.0, 420.0),
    ('sideways 844x390', Size(844, 390), 70.0, 180.0),
  ]) {
    group(label, () {
      final unit = unitAt(UnitType.farmer, at.x, at.y, id: 'f');
      final covered = ValueNotifier<List<Rect>>([Rect.fromLTRB(8, sheet, size.width - 8, size.height)]);
      final hold = ValueNotifier(false);
      late SceneMapCamera cam;
      late SceneReveal reveal;
      String? selected;
      var woken = 0;
      Position? target;

      List<Rect> blocked() => [Rect.fromLTRB(0, 0, size.width, top), ...covered.value];

      MapRenderInput input() => MapRenderInput(
          map: MapDescription(
              map: testMap(size: 40),
              units: [unit],
              buildings: const [],
              cameraPosition: at,
              selectedUnitId: selected,
              onTileTap: (_) {},
              onUnitTap: (_) {},
              onBuildingTap: (_) {}),
          covered: covered,
          holdView: hold,
          focusTarget: target,
          blocked: BlockedAreas()..measure = blocked);

      setUp(() {
        covered.value = [Rect.fromLTRB(8, sheet, size.width - 8, size.height)];
        hold.value = false;
        selected = null;
        target = null;
        woken = 0;
        cam = SceneMapCamera(start: at)
          ..setView(size, EdgeInsets.zero)
          ..setControllerZoom(1);
        reveal = SceneReveal(camera: cam, input: input, wake: () => woken++);
      });

      /// Lets the panels "slide in" and the flight end.
      Future<void> settle(WidgetTester tester) async {
        await tester.pump(const Duration(milliseconds: 250));
        for (var i = 0; i < 60; i++) {
          cam.tick(1 / 60);
        }
      }

      void select(WidgetTester tester) {
        selected = 'f';
        reveal.selectionChanged();
      }

      void expectFree() {
        final ground = cam.heightAt?.call(at.x.toDouble(), at.y.toDouble()) ?? 0;
        final foot = cam.screenOf(const Offset(20, 20), ground, at: cam.center)!;
        final head = cam.screenOf(const Offset(20, 20), ground + 0.62, at: cam.center)!;
        // (held sideways there may be no room for a unit high up with its badge: then its tile)
        final room = sheet - top > 140 || ground == 0;
        for (final r in blocked()) {
          expect(Rect.fromLTRB(foot.dx - 10, room ? head.dy - 18 : foot.dy - 10, foot.dx + 10, foot.dy).overlaps(r), isFalse,
              reason: 'figure from ${head.dy} to ${foot.dy} under $r');
        }
        expect((Offset.zero & size).contains(foot), isTrue);
      }

      testWidgets('a selected city with an aircraft on it is revealed as without', (tester) async {
        final city = CityCenter(id: 'c', position: at, unitCosts: const {}, ownerID: 'me');
        Future<Offset> revealed(List<Unit> units) async {
          final view = SceneMapCamera(start: at)
            ..setView(size, EdgeInsets.zero)
            ..setControllerZoom(1);
          final r = SceneReveal(
              camera: view,
              input: () => MapRenderInput(
                  map: MapDescription(
                      map: testMap(size: 40),
                      units: units,
                      buildings: [city],
                      cameraPosition: at,
                      selectedBuildingId: 'c',
                      onTileTap: (_) {},
                      onUnitTap: (_) {},
                      onBuildingTap: (_) {}),
                  covered: covered,
                  blocked: BlockedAreas()..measure = blocked),
              wake: () {});
          r.selectionChanged();
          await tester.pump(const Duration(milliseconds: 250));
          for (var i = 0; i < 60; i++) {
            view.tick(1 / 60);
          }
          return view.center;
        }

        final without = await revealed(const []);
        expect(await revealed([unitAt(UnitType.fighter, at.x, at.y, id: 'p')]), without);
      });

      testWidgets('a plane with units on board is revealed as without them', (tester) async {
        final field = Building.create(BuildingType.airfield, at, ownerID: 'me');
        final plane = unitAt(UnitType.transportPlane, at.x, at.y, id: 'p');
        Future<Offset> revealed(List<Unit> units, Set<String> passengers) async {
          final view = SceneMapCamera(start: at)
            ..setView(size, EdgeInsets.zero)
            ..setControllerZoom(1);
          // (the plane stands just under the top bar, so the view has to move)
          final foot = view.screenOf(const Offset(20, 20), 0, at: view.center)!;
          view.center = view.movedBy(view.center, foot, Offset(0, top + 30 - foot.dy));
          final r = SceneReveal(
              camera: view,
              input: () => MapRenderInput(
                  map: MapDescription(
                      map: testMap(size: 40),
                      units: units,
                      buildings: [field],
                      cameraPosition: at,
                      selectedUnitId: 'p',
                      onTileTap: (_) {},
                      onUnitTap: (_) {},
                      onBuildingTap: (_) {}),
                  passengers: passengers,
                  blocked: BlockedAreas()..measure = blocked),
              wake: () {});
          r.selectionChanged();
          await tester.pump(const Duration(milliseconds: 250));
          for (var i = 0; i < 60; i++) {
            view.tick(1 / 60);
          }
          r.dispose();
          return view.center;
        }

        final alone = await revealed([plane], const {});
        expect(await revealed([plane, unitAt(UnitType.tank, at.x, at.y, id: 't')], const {'t'}), alone);
        reveal.dispose();
      });

      for (final (where, height) in const [('flat ground', 0.0), ('a mountain', 2.5)]) {
        testWidgets('a covered unit on $where comes into free view, once', (tester) async {
          cam.heightAt = (_, _) => height;
          // Stand so that the unit lies under the sheet.
          final foot = cam.screenOf(const Offset(20, 20), height, at: cam.center)!;
          cam.center = cam.movedBy(cam.center, foot, Offset(0, sheet + 40 - foot.dy), height);
          select(tester);
          expect(cam.moving, isFalse, reason: 'the panels are measured first');
          await tester.pump(const Duration(milliseconds: 250));
          expect(cam.moving, isTrue);
          expect(woken, 1);
          await settle(tester);
          expectFree();
          reveal.dispose();
        });
      }

      testWidgets('a free unit does not move the view', (tester) async {
        final foot = cam.screenOf(const Offset(20, 20), 0, at: cam.center)!;
        cam.center = cam.movedBy(cam.center, foot, Offset(0, (top + sheet) / 2 + 20 - foot.dy));
        final before = cam.center;
        select(tester);
        await settle(tester);
        expect(cam.center, before);
        reveal.dispose();
      });

      testWidgets('the player\'s own move is not taken back, and a resting finger holds the view', (tester) async {
        cam.center = const Offset(2, 2);
        select(tester);
        reveal.playerMoved();
        await settle(tester);
        expect(cam.center, const Offset(2, 2));

        select(tester);
        reveal.queue.pointerDown(1);
        await settle(tester);
        expect(cam.center, const Offset(2, 2), reason: 'still under the finger');
        reveal.queue.pointerGone(1);
        await settle(tester);
        expectFree();

        // Panned away: a changed panel does not bring it back.
        cam.center = const Offset(2, 2);
        covered.value = [Rect.fromLTRB(8, sheet - 10, size.width - 8, size.height)];
        reveal.coveredChanged();
        await settle(tester);
        expect(cam.center, const Offset(2, 2));
        reveal.dispose();
      });

      testWidgets('a jump flies once, from where the view was, when the panels are there', (tester) async {
        final controller = GameMapController();
        CameraHandover(controller, cam, reveal: reveal);
        cam.center = const Offset(10, 10);
        selected = 'f';
        controller.show!(at);
        // The screen sends the view there as well: the jump that waits does it.
        controller.jumpToPosition!(at);
        expect(cam.center, const Offset(10, 10));
        await tester.pump(const Duration(milliseconds: 250));
        var last = cam.center;
        final steps = <double>[];
        for (var i = 0; i < 40; i++) {
          cam.tick(1 / 60);
          steps.add((cam.center - last).distance);
          last = cam.center;
        }
        final end = steps.lastIndexWhere((s) => s > 0);
        expect(steps.sublist(2, end - 2).every((s) => s > 0.01), isTrue, reason: '$steps');
        expectFree();
        reveal.dispose();
      });

      testWidgets('a jump right after a swipe is not lost, "next unit" neither', (tester) async {
        final controller = GameMapController();
        CameraHandover(controller, cam, reveal: reveal);
        selected = 'f';
        for (final jump in [controller.show!, controller.reveal!]) {
          cam.center = const Offset(2, 2);
          cam.fling(const Offset(900, 0));
          jump(at);
          await settle(tester);
          expectFree();
        }
        reveal.dispose();
      });

      testWidgets('the card of an attack: unit and target come out from under it, upright', (tester) async {
        selected = 'f';
        final foot = cam.screenOf(const Offset(20, 20), 0, at: cam.center)!;
        cam.center = cam.movedBy(cam.center, foot, Offset(0, sheet + 40 - foot.dy));
        target = const Position(x: 21, y: 20);
        // (also while the map still glides after a swipe)
        final before = cam.center;
        cam.fling(const Offset(900, 0));
        expect(cam.gliding, isTrue);
        reveal.attackChanged();
        await settle(tester);
        if (size.height >= 560) {
          void clear() {
            for (final p in const [Offset(20, 20), Offset(21, 20)]) {
              // (with its ring below the tile's middle, and the gap the classic map keeps)
              expect(cam.screenOf(p, 0, at: cam.center)!.dy + 22, lessThanOrEqualTo(sheet - 20));
            }
          }

          clear();
          // Moved by the player: a card that changes its size does not take the view back; another target does.
          final foot = cam.screenOf(const Offset(20, 20), 0, at: cam.center)!;
          cam.center = cam.movedBy(cam.center, foot, Offset(0, sheet + 40 - foot.dy));
          final panned = cam.center;
          reveal.playerMoved();
          reveal.coveredChanged();
          await settle(tester);
          expect(cam.center, panned);
          target = const Position(x: 20, y: 21);
          reveal.attackChanged();
          await settle(tester);
          expect(cam.center, isNot(panned));
        } else {
          expect(cam.center, before, reason: 'held sideways the card stands beside the unit');
        }
        reveal.dispose();
      });

      testWidgets('while a tile is chosen a changed panel moves nothing', (tester) async {
        selected = 'f';
        final foot = cam.screenOf(const Offset(20, 20), 0, at: cam.center)!;
        cam.center = cam.movedBy(cam.center, foot, Offset(0, sheet + 40 - foot.dy));
        final before = cam.center;
        hold.value = true;
        reveal.coveredChanged();
        await settle(tester);
        expect(cam.center, before);
        reveal.dispose();
      });

      testWidgets('with reduced motion a jump from a list or the minimap stands there at once', (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
        final controller = GameMapController();
        CameraHandover(controller, cam, reveal: reveal);
        // (after the first moments, in which every jump is one anyway)
        await tester.runAsync(() => Future<void>.delayed(CameraHandover.settle));
        for (final go in <void Function()>[
          () => controller.jumpToPosition!(at), // a list
          () => cam.flyTo(at), // the minimap
          () => controller.flyToView!(at, zoom: 1, duration: const Duration(seconds: 1)), // the end of a game
        ]) {
          cam.center = const Offset(2, 2);
          go();
          expect(cam.moving, isFalse);
          expect((cam.center - const Offset(20, 20)).distance, lessThan(1e-9));
        }
        reveal.dispose();
      });

      testWidgets('an aircraft comes out from under a panel with its badge, which it wears higher', (tester) async {
        final plane = unitAt(UnitType.fighter, at.x, at.y, id: 'p');
        final air = SceneReveal(
            camera: cam,
            input: () => MapRenderInput(
                map: MapDescription(
                    map: testMap(size: 40),
                    units: [plane],
                    buildings: const [],
                    cameraPosition: at,
                    selectedUnitId: 'p',
                    onTileTap: (_) {},
                    onUnitTap: (_) {},
                    onBuildingTap: (_) {}),
                blocked: BlockedAreas()..measure = blocked),
            wake: () {});
        // The plane stands just under the top bar.
        final foot = cam.screenOf(const Offset(20, 20), 0, at: cam.center)!;
        cam.center = cam.movedBy(cam.center, foot, Offset(0, top + 30 - foot.dy));
        air.selectionChanged();
        await settle(tester);
        final badge = cam.screenOf(const Offset(20, 20), ObjectsLayer.badgeLift + ObjectsLayer.airLift(modelled: true),
            at: cam.center)!;
        // (the badge is drawn above its place, at most 20 px high; the gap to a panel is 4, a little less after the move: a figure looks another size from there)
        expect(badge.dy - 22, greaterThanOrEqualTo(top + 2));
        air.dispose();
        reveal.dispose();
      });

      testWidgets('with reduced motion there is no flight', (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
        cam.center = const Offset(2, 2);
        select(tester);
        await tester.pump(const Duration(milliseconds: 250));
        expect(cam.moving, isFalse);
        expectFree();
        reveal.dispose();
      });
    });
  }
}
