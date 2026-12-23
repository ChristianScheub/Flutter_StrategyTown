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

  group('the far view', () {
    IsoCamera cam({double zoom = 1, double x = 100, double y = 80, Size size = const Size(1000, 700)}) =>
        IsoCamera(centerX: x, centerY: y, zoom: zoom, viewport: size);

    test('takes the far levels of the terrain only below the zoom of a small world, smoothly', () {
      expect(IsoCamera.coarseAmountAt(IsoCamera.minZoom), 0, reason: 'a world that fits the screen at the old limit is drawn as ever');
      expect(IsoCamera.coarseAmountAt(IsoCamera.detailStart), 0);
      expect(IsoCamera.coarseAmountAt(IsoCamera.detailEnd), 1);
      var last = 0.0;
      for (var z = 0.3; z > 0.02; z -= 0.005) {
        final coarse = IsoCamera.coarseAmountAt(z);
        expect(coarse, greaterThanOrEqualTo(last), reason: 'zoom $z');
        last = coarse;
      }
    });

    test('is the same map at every zoom: the same tilted projection close up and far out (no turning upright)', () {
      for (final z in [4.0, 1.0, 0.4, 0.25, 0.12, 0.05, 0.02]) {
        final c = cam(zoom: z);
        final p = c.worldToScreen(103.5, 77.25, 1.5);
        final base = IsoProjection.toBase(103.5, 77.25, 1.5);
        expect(p, (base - c.centerBase) * z + c.screenCenter, reason: 'zoom $z');
        expect(c.worldVector(3, -2), IsoProjection.vector(3, -2), reason: 'zoom $z');
      }
    });

    test('maps screen and world to each other at every zoom', () {
      for (final z in [1.0, 0.25, 0.2, 0.14, 0.11, 0.09, 0.07, 0.05, 0.03]) {
        final c = cam(zoom: z);
        for (final p in [Offset.zero, const Offset(500, 350), const Offset(999, 10), const Offset(40, 690)]) {
          final (x, y) = c.screenToGround(p);
          final back = c.worldToScreen(x, y);
          expect(back.dx, closeTo(p.dx, 1e-6), reason: 'zoom $z');
          expect(back.dy, closeTo(p.dy, 1e-6), reason: 'zoom $z');
          // The same through the base point, as the layers of the map ask it.
          final base = c.screenToBase(p);
          final again = c.baseToScreen(base);
          expect(again.dx, closeTo(p.dx, 1e-6), reason: 'zoom $z');
          expect(again.dy, closeTo(p.dy, 1e-6), reason: 'zoom $z');
        }
      }
    });

    test('zooming keeps the point under the focus, at every zoom', () {
      const focus = Offset(300, 200);
      for (final (from, factor) in [(0.3, 0.5), (0.2, 0.3), (0.13, 0.4), (0.1, 0.5), (0.05, 1.5), (0.04, 3.0)]) {
        final c = cam(zoom: from);
        c.zoomFloor = IsoCamera.farMinZoom;
        final (x0, y0) = c.screenToGround(focus);
        c.zoomAt(focus, factor);
        final (x1, y1) = c.screenToGround(focus);
        expect(c.zoom, closeTo(from * factor, 1e-9));
        expect(x1, closeTo(x0, 1e-6), reason: '$from x $factor');
        expect(y1, closeTo(y0, 1e-6), reason: '$from x $factor');
      }
    });

    test('dragging moves the world with the finger, at every zoom', () {
      for (final z in [0.3, 0.1, 0.07, 0.03]) {
        final c = cam(zoom: z);
        const from = Offset(400, 300), delta = Offset(-70, 45);
        final (x0, y0) = c.screenToGround(from);
        c.panBy(delta);
        final (x1, y1) = c.screenToGround(from + delta);
        expect(x1, closeTo(x0, 1e-6), reason: 'zoom $z');
        expect(y1, closeTo(y0, 1e-6), reason: 'zoom $z');
      }
    });

    test('zooms out to its floor: the old one until the map sets another', () {
      final c = cam(zoom: 1);
      expect(c.zoomFloor, IsoCamera.minZoom);
      c.zoomAt(Offset.zero, 0.0001);
      expect(c.zoom, IsoCamera.minZoom);
      c.zoomFloor = 0.04;
      c.zoomAt(Offset.zero, 0.0001);
      expect(c.zoom, 0.04);
      expect(c.copy().zoomFloor, 0.04);
    });

    test('the world fits the screen at the floor, and a small world keeps the old zoom range', () {
      final c = cam();
      // Europe of the scenario: 592 x 517 tiles.
      const europe = Rect.fromLTWH(-296, -258, 592, 517);
      final z = c.fitZoom(europe);
      expect(z, lessThan(0.032));
      expect(z, greaterThan(0.02));
      // The world, tilted as the map is, is inside the screen.
      final corners = [(europe.left, europe.top), (europe.right, europe.top), (europe.left, europe.bottom), (europe.right, europe.bottom)];
      final at = [for (final (x, y) in corners) c.worldVector(x, y)];
      double span(Iterable<double> v) => v.reduce((p, q) => p > q ? p : q) - v.reduce((p, q) => p < q ? p : q);
      expect(span([for (final v in at) v.dx]) * z, lessThanOrEqualTo(1000));
      expect(span([for (final v in at) v.dy]) * z, lessThanOrEqualTo(700));
      // And not much room to spare: one step further would not fit.
      expect(z, greaterThan(0.9 * c.fitZoom(europe, fill: 1.0) * 0.94));
      // A bigger screen goes less far.
      expect(cam(size: const Size(2000, 1400)).fitZoom(europe), greaterThan(z));
      // A world that fits at the old minimum needs no more range.
      expect(c.fitZoom(const Rect.fromLTWH(0, 0, 40, 40)), IsoCamera.minZoom);
      expect(c.fitZoom(Rect.zero), IsoCamera.minZoom);
      expect(IsoCamera(centerX: 0, centerY: 0).fitZoom(europe), IsoCamera.minZoom, reason: 'no screen yet');
      // An absurd world stops at the lowest zoom.
      expect(c.fitZoom(const Rect.fromLTWH(0, 0, 1e9, 1e9)), IsoCamera.worldMinZoom);
    });

    test('frames the largest world the engine holds, 32,767 tiles across (stage 6)', () {
      final c = cam();
      const world = Rect.fromLTWH(-16383, -16383, 32767, 32767);
      final z = c.fitZoom(world);
      expect(z, lessThan(IsoCamera.farMinZoom), reason: 'further out than the floor of Europe\'s size');
      expect(z, greaterThan(IsoCamera.worldMinZoom), reason: 'and it fits before the lowest zoom of all');
      final corners = [(world.left, world.top), (world.right, world.top), (world.left, world.bottom), (world.right, world.bottom)];
      final at = [for (final (x, y) in corners) c.worldVector(x, y)];
      double span(Iterable<double> v) => v.reduce((p, q) => p > q ? p : q) - v.reduce((p, q) => p < q ? p : q);
      expect(span([for (final v in at) v.dx]) * z, lessThanOrEqualTo(1000 * 0.94 + 1e-6));
      expect(span([for (final v in at) v.dy]) * z, lessThanOrEqualTo(700 * 0.94 + 1e-6));
      // The camera goes there and no further than the floor it was given.
      c.zoomFloor = z;
      c.zoom = 1;
      c.zoomAt(const Offset(500, 350), 1e-9);
      expect(c.zoom, z);
    });

    test('keeps the world in view: centred where it is smaller than the screen, not lost where it is larger', () {
      const world = Rect.fromLTWH(0, 0, 200, 200);
      // At zoom 0.04 the world (a diamond on the screen) is 512 px wide on a 1000 x 700 screen: it goes to the middle.
      final small = cam(zoom: 0.04, x: -500, y: 900);
      small.keepWorldInView(world);
      final mid = small.worldToScreen(100, 100);
      expect(mid.dx, closeTo(500, 1e-6));
      expect(mid.dy, closeTo(350, 1e-6));
      // A world larger than the screen may be moved, but not so far that one side is left empty.
      final big = cam(zoom: 0.05, x: 5000, y: 5000);
      big.keepWorldInView(const Rect.fromLTWH(0, 0, 1200, 1200));
      final corners = [big.worldToScreen(0, 0), big.worldToScreen(1200, 0), big.worldToScreen(0, 1200), big.worldToScreen(1200, 1200)];
      final left = corners.map((p) => p.dx).reduce((a, b) => a < b ? a : b), right = corners.map((p) => p.dx).reduce((a, b) => a > b ? a : b);
      final top = corners.map((p) => p.dy).reduce((a, b) => a < b ? a : b), bottom = corners.map((p) => p.dy).reduce((a, b) => a > b ? a : b);
      expect(left, lessThanOrEqualTo(150 + 1e-6), reason: 'at most 15 % of the width empty at the left');
      expect(top, lessThanOrEqualTo(105 + 1e-6), reason: 'and of the height at the top');
      expect(right, greaterThanOrEqualTo(850 - 1e-6));
      expect(bottom, greaterThanOrEqualTo(595 - 1e-6));
      // Where it is fine nothing moves.
      final ok = cam(zoom: 0.05, x: 600, y: 600);
      ok.keepWorldInView(const Rect.fromLTWH(0, 0, 1200, 1200));
      expect((ok.centerX, ok.centerY), (600, 600));
    });
  });
}
