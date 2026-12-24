import 'dart:ui';

import 'package:flutter/widgets.dart' show EdgeInsets;
import 'package:flutter_city_frontend/ui_scene/camera/map_camera.dart';
import 'package:flutter_city_frontend/ui_scene/camera/view_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const sizes = {'portrait': Size(390, 844), 'landscape': Size(844, 390)};
  const zooms = [ViewGeometry.minZoom, 1.0, ViewGeometry.maxZoom];

  for (final entry in sizes.entries) {
    for (final zoom in zooms) {
      final size = entry.value;
      final camera = SceneMapCamera(zoom: zoom)..setView(size, const EdgeInsets.only(top: 60, bottom: 90));
      final view = camera.viewVolume!;
      Offset ground(Offset screen) => ViewGeometry.onPlane(screen, size, camera.aim.dx, camera.aim.dy, zoom)!;
      bool sees(Offset screen, [double radius = 0.01]) {
        final p = ground(screen);
        return view.sees(p.dx, 0, p.dy, radius);
      }

      group('${entry.key} at zoom $zoom', () {
        final w = size.width, h = size.height;
        // Points of the screen edges, and the step that leads out of the screen from them.
        final edges = {
          Offset(0, h / 2): const Offset(-1, 0),
          Offset(w, h / 2): const Offset(1, 0),
          Offset(w / 2, 0): const Offset(0, -1),
          Offset(w / 2, h): const Offset(0, 1),
        };

        test('sees what is just inside each edge, also under the HUD', () {
          for (final e in edges.entries) {
            expect(sees(e.key - e.value * 2), isTrue, reason: '${e.key}');
          }
          expect(sees(Offset(w / 2, 10)), isTrue);
          expect(sees(Offset(w / 2, h - 10)), isTrue);
        });

        test('does not see a point just outside each edge', () {
          for (final e in edges.entries) {
            expect(sees(e.key + e.value * 12), isFalse, reason: '${e.key}');
          }
        });

        test('a ball that reaches over the edge is seen', () {
          for (final e in edges.entries) {
            expect(sees(e.key + e.value * 12, 3), isTrue, reason: '${e.key}');
          }
        });

        test('something high above ground below the screen is seen (an aircraft, a mill on a hill)', () {
          // Where the ray through the bottom edge is at height 2, its foot lies outside the view.
          final ray = ViewGeometry.ray(Offset(w / 2, h - 2), size, camera.aim.dx, camera.aim.dy, zoom);
          final p = ray.at(ray.tAtHeight(2)!);
          expect(view.sees(p.x, p.y, p.z, 0.01), isTrue);
        });
      });
    }
  }

  test('no view before the layout: everything counts', () {
    expect(SceneMapCamera().viewVolume, isNull);
  });

  test('follows a pan and a turned device', () {
    final camera = SceneMapCamera()..setView(const Size(390, 844), EdgeInsets.zero);
    bool sees(double x, double z) => camera.viewVolume!.sees(x, 0, z, 0.01);
    expect(sees(8, -8), isFalse, reason: 'right of the narrow screen');
    camera.setView(const Size(844, 390), EdgeInsets.zero);
    expect(sees(8, -8), isTrue);
    camera.panByScreen(const Offset(2000, 0));
    expect(sees(8, -8), isFalse);
  });
}
