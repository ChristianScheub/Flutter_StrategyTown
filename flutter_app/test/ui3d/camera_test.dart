import 'dart:ui';

import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('IsoProjection', () {
    test('toWorld undoes toBase on the ground', () {
      for (final (x, y) in [(0.0, 0.0), (3.25, -7.5), (-120.5, 44.125), (999.0, 999.0)]) {
        final (wx, wy) = IsoProjection.toWorld(IsoProjection.toBase(x, y));
        expect(wx, closeTo(x, 1e-9));
        expect(wy, closeTo(y, 1e-9));
      }
    });

    test('toWorldAt undoes toBase at a height', () {
      final b = IsoProjection.toBase(4.5, 2.25, 1.3);
      final (wx, wy) = IsoProjection.toWorldAt(b, 1.3);
      expect(wx, closeTo(4.5, 1e-9));
      expect(wy, closeTo(2.25, 1e-9));
    });

    test('x runs down-right, y down-left, height up', () {
      final o = IsoProjection.toBase(0, 0);
      expect(IsoProjection.toBase(1, 0).dx, greaterThan(o.dx));
      expect(IsoProjection.toBase(1, 0).dy, greaterThan(o.dy));
      expect(IsoProjection.toBase(0, 1).dx, lessThan(o.dx));
      expect(IsoProjection.toBase(0, 1).dy, greaterThan(o.dy));
      expect(IsoProjection.toBase(0, 0, 1).dy, lessThan(o.dy));
    });
  });

  group('IsoCamera', () {
    IsoCamera cam() => IsoCamera(centerX: 10.5, centerY: -3.5, zoom: 1.5, viewport: const Size(800, 600));

    test('the centre of the screen shows the camera centre', () {
      final c = cam();
      final (x, y) = c.screenToGround(const Offset(400, 300));
      expect(x, closeTo(10.5, 1e-9));
      expect(y, closeTo(-3.5, 1e-9));
    });

    test('worldToScreen and screenToGround agree', () {
      final c = cam();
      final s = c.worldToScreen(13.25, -1.75);
      final (x, y) = c.screenToGround(s);
      expect(x, closeTo(13.25, 1e-9));
      expect(y, closeTo(-1.75, 1e-9));
    });

    test('panning moves the world with the finger', () {
      final c = cam();
      final before = c.worldToScreen(12, 0);
      c.panBy(const Offset(37, -21));
      final after = c.worldToScreen(12, 0);
      expect(after.dx - before.dx, closeTo(37, 1e-9));
      expect(after.dy - before.dy, closeTo(-21, 1e-9));
    });

    test('zooming keeps the point under the focus', () {
      final c = cam();
      const focus = Offset(123, 456);
      final (x0, y0) = c.screenToGround(focus);
      c.zoomAt(focus, 1.7);
      final (x1, y1) = c.screenToGround(focus);
      expect(c.zoom, closeTo(2.55, 1e-9));
      expect(x1, closeTo(x0, 1e-9));
      expect(y1, closeTo(y0, 1e-9));
    });

    test('zoom stays within its limits', () {
      final c = cam();
      c.zoomAt(Offset.zero, 100);
      expect(c.zoom, IsoCamera.maxZoom);
      c.zoomAt(Offset.zero, 0.0001);
      expect(c.zoom, IsoCamera.minZoom);
    });

    test('visibleTiles holds every tile whose centre is on screen', () {
      final c = cam();
      final r = c.visibleTiles();
      for (var sy = 0.0; sy <= 600; sy += 50) {
        for (var sx = 0.0; sx <= 800; sx += 50) {
          final (x, y) = c.screenToGround(Offset(sx, sy));
          expect(r.contains(x.floor(), y.floor()), isTrue, reason: 'screen ($sx, $sy)');
        }
      }
    });

    test('raised land in front of the screen bottom counts as visible', () {
      final c = cam();
      final flat = c.visibleTiles(maxZ: 0, above: 0);
      final high = c.visibleTiles(maxZ: 2, above: 0);
      expect(high.maxX + high.maxY, greaterThan(flat.maxX + flat.maxY));
    });

    test('viewTiles covers the screen area', () {
      final c = cam();
      final (across, down) = c.viewTiles;
      final tilePixels = 2 * IsoProjection.halfW * IsoProjection.halfH * c.zoom * c.zoom;
      expect(across * down * tilePixels, closeTo(800 * 600, 1e-6));
    });
  });
}
