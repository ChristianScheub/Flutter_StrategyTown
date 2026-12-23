import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_city_frontend/ui3d/render/model_cache.dart';
import 'package:flutter_city_frontend/ui3d/render/models.dart';
import 'package:flutter_city_frontend/ui3d/render/scene.dart';
import 'package:flutter_city_frontend/ui3d/render/sprite_cache.dart';
import 'package:flutter_city_frontend/ui3d/theme/ui3d_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

/// A 2x screen; the zoom varies.
const double _dpr = 2.0;

SceneObject _building(Building b, Offset ground, {bool own = true, List<WallLink> links = const []}) => SceneObject(
      kind: SceneKind.building,
      id: b.id,
      position: b.position,
      own: own,
      building: b,
      ground: ground,
      hitBox: Rect.fromCenter(center: ground.translate(0, -30), width: 60, height: 70),
      order: ground.dy,
      links: links,
    );

SceneObject _unit(Unit u, Offset ground, {bool own = true}) => SceneObject(
      kind: SceneKind.unit,
      id: u.id,
      position: u.position,
      own: own,
      unit: u,
      ground: ground,
      hitBox: Rect.fromCenter(center: ground.translate(0, -12), width: 24, height: 34),
      order: ground.dy,
    );

/// A grid of every building (two levels) and every land unit, standing on
/// whole device pixels (a sprite then draws exactly what the shapes draw).
///
/// Close up (above zoom 1) the models are big: every third one only, in six
/// columns, far enough apart not to overlap (see [_size]).
List<(SceneObject, Color)> _objects(double zoom, {Offset nudge = Offset.zero}) {
  final px = 1 / (zoom * _dpr);
  final shift = Offset(nudge.dx * px, nudge.dy * px);
  final big = zoom > 1;
  // A point (base pixels) moved to a whole device pixel.
  Offset whole(double x, double y) => Offset((x / px).roundToDouble() * px, (y / px).roundToDouble() * px);
  final out = <(SceneObject, Color)>[];
  var i = 0, n = 0;
  for (final type in BuildingType.values) {
    for (final level in [1, 4]) {
      if (big && i++ % 3 != 0) continue;
      var b = Building.create(type, const Position(x: 0, y: 0), ownerID: 'me');
      b = b.copyWith(level: level, currentHealth: level == 4 ? (b.maxHealth * 0.6).round() : null);
      final at = (big ? whole(70.0 + (n % 6) * 120, 110.0 + (n ~/ 6) * 130) : Offset(px * (60 + (i % 10) * 100), px * (110 + (i ~/ 10) * 90))) + shift;
      n++;
      final links = type == BuildingType.wall && level == 4
          ? const [WallLink(1, 0, 0.5, 0), WallLink(0, 1, 0.72, 3.5)]
          : const <WallLink>[];
      out.add((_building(b, at, links: links), level == 1 ? Ui3dTheme.ownColor : Ui3dTheme.enemyColors.first));
      if (!big) i++;
    }
  }
  var k = 0, m = 0;
  final unitTop = 110.0 + ((n + 5) ~/ 6) * 130 + 20;
  for (final type in UnitType.values) {
    final u = TestUnit(
        id: 'u$k', position: const Position(x: 0, y: 0), ownerID: 'me', type: type, actionsLeft: k % 2,
        hp: k % 3 == 0 ? 3 : null);
    if (u.isAir || u.isNaval || type == UnitType.virtualTower) continue;
    if (big && k++ % 2 != 0) continue;
    final at = (big ? whole(50.0 + (m % 8) * 80, unitTop + (m ~/ 8) * 80) : Offset(px * (40 + (k % 16) * 50), px * (620 + (k ~/ 16) * 60))) + shift;
    out.add((_unit(u, at), (big ? m : k).isEven ? Ui3dTheme.ownColor : Ui3dTheme.enemyColors[1]));
    m++;
    if (!big) k++;
  }
  return out;
}

/// The size of the sheet that [objects] stand on, in device pixels.
(int, int) _size(double zoom, List<(SceneObject, Color)> objects) {
  if (zoom <= 1) return (_w, _h);
  var right = 0.0, bottom = 0.0;
  for (final (o, _) in objects) {
    right = right > o.ground.dx ? right : o.ground.dx;
    bottom = bottom > o.ground.dy ? bottom : o.ground.dy;
  }
  return (((right + 70) * zoom * _dpr).ceil(), ((bottom + 40) * zoom * _dpr).ceil());
}

const int _w = 900, _h = 760;

/// The objects as pixels (device pixels): drawn by [draw] on the grass, in
/// the scene's transform for [zoom].
Future<List<int>> _sheet(double zoom, void Function(Canvas canvas) draw,
    {double tx = 0, double ty = 0, int w = _w, int h = _h}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = Ui3dTheme.grass);
  canvas.scale(_dpr);
  canvas.translate(tx, ty);
  canvas.scale(zoom);
  draw(canvas);
  final picture = recorder.endRecording();
  final image = await picture.toImage(w, h);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  picture.dispose();
  image.dispose();
  return bytes!.buffer.asUint8List();
}

/// A model painter whose sprites are on at once, whatever the frame costs.
ModelPainter _spritePainter() =>
    ModelPainter(spriteSettleMs: 0, spriteBudgetUs: 1 << 30, spriteMaxPerFrame: 1 << 20, spriteMaxPixelsPerFrame: 1 << 30);

/// How many values (of the four per pixel) differ by more than [by], and the
/// largest difference.
(int, int) _compare(List<int> a, List<int> b, {int by = 24}) {
  var off = 0, worst = 0;
  for (var i = 0; i < a.length; i++) {
    final d = (a[i] - b[i]).abs();
    if (d > by) off++;
    if (d > worst) worst = d;
  }
  return (off, worst);
}

void main() {
  for (final zoom in [0.3, 0.4, 0.5, 1.0, 1.8]) {
    test('at zoom $zoom a sprite looks like its shapes: nothing cut off, flags wave alike', () async {
      final grid = SpriteGrid(zoom, _dpr, 0, 0);
      final objects = _objects(zoom);
      final size = _size(zoom, objects);
      final flat = ModelPainter();
      final sprites = _spritePainter();
      Future<List<int>> shapesAt(double t) => _sheet(zoom, w: size.$1, h: size.$2, (canvas) {
            flat.beginFrame(sprites: grid);
            for (final (o, owner) in objects) {
              if (o.building case final b?) {
                flat.building(canvas, b, o.ground, owner, t, links: o.links);
              } else {
                flat.unit(canvas, o.unit!, o.ground, o.lift, owner, t);
              }
            }
          });
      // The first frame makes the sprites (at t = 0.7) and plays them, the
      // later ones play them from the objects' slots, at other times too: the
      // moving parts move, nothing else does.
      for (final t in [0.7, 0.7, 2.9, 5.35]) {
        final shapes = await shapesAt(t);
        final fromSprites = await _sheet(zoom, w: size.$1, h: size.$2, (canvas) {
          sprites.beginFrame(sprites: grid);
          for (final (o, owner) in objects) {
            sprites.cachedObject(canvas, o, owner, t);
          }
        });
        // (Rounding where translucent shapes overlap differs by a step or two.)
        final by = zoom > 1 ? 28 : 24;
        final (off, worst) = _compare(shapes, fromSprites, by: by);
        expect(off, 0, reason: 'at t=$t $off values off by more than $by (worst $worst)');
        expect(worst, lessThan(32));
      }
      expect(sprites.spriteCount, greaterThan(zoom > 1 ? 20 : 30), reason: 'sprites made');
      flat.dispose();
      sprites.dispose();
    });
  }

  // Between pixels: the camera pans by fractions of pixels, and models stand
  // anywhere. The sprites go where the shapes would, give or take half a pixel.
  for (final zoom in [0.3, 0.5, 1.8]) {
    test('at zoom $zoom, off the pixel grid, panning or still, sprites look like their shapes', () async {
      const tx = 13.37, ty = -7.61;
      final objects = _objects(zoom, nudge: const Offset(0.43, 0.29));
      final size = _size(zoom, objects);
      final flat = ModelPainter();
      final sprites = _spritePainter();
      final grid = SpriteGrid(zoom, _dpr, tx, ty);
      for (final t in [0.7, 3.1]) {
        final shapes = await _sheet(zoom, tx: tx, ty: ty, w: size.$1, h: size.$2, (canvas) {
          flat.beginFrame(sprites: grid);
          for (final (o, owner) in objects) {
            if (o.building case final b?) {
              flat.building(canvas, b, o.ground, owner, t, links: o.links);
            } else {
              flat.unit(canvas, o.unit!, o.ground, o.lift, owner, t);
            }
          }
        });
        // Frame one: the camera has just moved (sprites unsnapped); frame two: it stands still (snapped).
        for (final still in [false, true]) {
          final played = await _sheet(zoom, tx: tx, ty: ty, w: size.$1, h: size.$2, (canvas) {
            sprites.beginFrame(sprites: grid);
            for (final (o, owner) in objects) {
              sprites.cachedObject(canvas, o, owner, t);
            }
          });
          // A place a fraction of a pixel off moves a hard edge by that much: some edge pixels
          // differ much. Everything else has to be the same (a clipped flag or a missing part is
          // far more than that).
          final (off, worst) = _compare(shapes, played, by: 80);
          expect(off / shapes.length, lessThan(0.001), reason: 'still=$still t=$t: $off values off by more than 80 (worst $worst)');
        }
      }
      expect(sprites.spriteCount, greaterThan(zoom > 1 ? 20 : 30), reason: 'sprites made');
      flat.dispose();
      sprites.dispose();
    });
  }

  test('an object whose owner colour changes is drawn in the new colour, far out, close up and (no sprites) very close', () async {
    final b = Building.create(BuildingType.farm, const Position(x: 0, y: 0), ownerID: 'me');
    for (final zoom in [0.4, 1.5, 5.0]) {
      final grid = SpriteGrid(zoom, _dpr, 0, 0);
      final px = 1 / (zoom * _dpr);
      final o = _building(b, Offset(px * 200, px * 300));
      final flat = ModelPainter();
      final models = _spritePainter();
      Future<List<int>> frame(Color owner, {required bool shapes}) => _sheet(zoom, (canvas) {
            if (shapes) {
              flat.beginFrame(sprites: grid);
              flat.building(canvas, b, o.ground, owner, 0);
            } else {
              models.beginFrame(sprites: grid);
              models.cachedObject(canvas, o, owner, 0);
            }
          });
      // Once in the one colour, then in the other: the slot on the object must not keep the first.
      await frame(Ui3dTheme.ownColor, shapes: false);
      await frame(Ui3dTheme.ownColor, shapes: false);
      for (final owner in [Ui3dTheme.enemyColors.first, Ui3dTheme.ownColor, Ui3dTheme.enemyColors.first]) {
        final want = await frame(owner, shapes: true);
        final got = await frame(owner, shapes: false);
        final (off, worst) = _compare(want, got, by: 40);
        expect(off / want.length, lessThan(0.004), reason: 'zoom $zoom: $off values off (worst $worst)');
      }
      flat.dispose();
      models.dispose();
    }
  });

  test('a zoom a hair off the scale of the sprites gets sprites of its own scale, which look like the shapes', () async {
    // Settled at one scale, then at one 1 % off (a pinch that ended there): the images of the first
    // would be drawn 1 % large or small, soft at the edges.
    final flat = ModelPainter();
    final sprites = _spritePainter();
    for (final zoom in [0.4, 0.404, 0.4]) {
      final objects = _objects(zoom);
      final grid = SpriteGrid(zoom, _dpr, 0, 0);
      const t = 0.7;
      final shapes = await _sheet(zoom, (canvas) {
        flat.beginFrame(sprites: grid);
        for (final (o, owner) in objects) {
          if (o.building case final b?) {
            flat.building(canvas, b, o.ground, owner, t, links: o.links);
          } else {
            flat.unit(canvas, o.unit!, o.ground, o.lift, owner, t);
          }
        }
      });
      // Two frames: the first makes the sprites of the scale, the second plays them.
      late List<int> played;
      for (var i = 0; i < 2; i++) {
        played = await _sheet(zoom, (canvas) {
          sprites.beginFrame(sprites: grid);
          for (final (o, owner) in objects) {
            sprites.cachedObject(canvas, o, owner, t);
          }
        });
      }
      final (off, worst) = _compare(shapes, played);
      expect(off, 0, reason: 'zoom $zoom: $off values off by more than 24 (worst $worst)');
    }
    flat.dispose();
    sprites.dispose();
  });

  test('objects drawn from sprites keep their shapes ready, a few a frame, so that a zoom can start without a stall', () {
    final objects = <SceneObject>[];
    for (var i = 0; i < 20; i++) {
      final b = Building.create(BuildingType.farm, const Position(x: 0, y: 0), ownerID: 'me');
      objects.add(_building(b, Offset(40.0 + i * 70, 100)));
    }
    final models = _spritePainter();
    void frame() {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      models.beginFrame(sprites: SpriteGrid(0.4, _dpr, 0, 0));
      for (final o in objects) {
        models.cachedObject(canvas, o, Ui3dTheme.ownColor, 0);
      }
      recorder.endRecording().dispose();
    }

    frame();
    expect(models.spriteCount, 1);
    // Six a frame (the first frame made the sprite, and its shapes for the first six).
    expect(models.shapeCount, 6);
    frame();
    expect(models.shapeCount, 12);
    for (var i = 0; i < 3; i++) {
      frame();
    }
    expect(models.shapeCount, 20);
    // Drawn from sprites for much longer than shapes are kept when not drawn: still all there.
    for (var i = 0; i < 200; i++) {
      frame();
    }
    expect(models.shapeCount, 20);
    models.dispose();
  });

  test('a scene made anew finds the shapes again for all its objects in one frame, and records nothing', () {
    List<SceneObject> scene() {
      final out = <SceneObject>[];
      for (var i = 0; i < 20; i++) {
        final b = Building.create(BuildingType.farm, const Position(x: 0, y: 0), ownerID: 'me');
        out.add(_building(b, Offset(40.0 + i * 70, 100)));
      }
      return out;
    }

    final models = _spritePainter();
    void frame(List<SceneObject> objects) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      models.beginFrame(sprites: SpriteGrid(0.4, _dpr, 0, 0));
      for (final o in objects) {
        models.cachedObject(canvas, o, Ui3dTheme.ownColor, 0);
      }
      recorder.endRecording().dispose();
    }

    final first = scene();
    for (var i = 0; i < 5; i++) {
      frame(first);
    }
    expect(models.shapeCount, 20);
    // The same buildings in new scene objects (as when the selection changes): nothing to record, so all get theirs now.
    final again = scene();
    expect(again.where(models.hasShapes), isEmpty);
    frame(again);
    expect(again.where(models.hasShapes).length, 20);
    expect(models.shapeCount, 20);
    models.dispose();
  });

  test('big sprites are made a few at a time (pixels a frame), and all of them in the end', () {
    final objects = _objects(1.8);
    final grid = SpriteGrid(1.8, _dpr, 0, 0);
    // 40000 pixels a frame: a model close up is 10000 to 60000.
    final models = ModelPainter(
        spriteSettleMs: 0, spriteBudgetUs: 1 << 30, spriteMaxPerFrame: 1 << 20, spriteMaxPixelsPerFrame: 40000);
    final counts = <int>[];
    for (var i = 0; i < 40; i++) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      models.beginFrame(sprites: grid);
      for (final (o, owner) in objects) {
        models.cachedObject(canvas, o, owner, 0);
      }
      recorder.endRecording().dispose();
      counts.add(models.spriteCount);
    }
    expect(counts.first, inInclusiveRange(1, 3));
    expect(counts.last, greaterThan(20));
    // Never more than the pixels allow (a model close up is 10000 pixels at least), plus the one
    // that may always be made; without the limit the first frame makes them all.
    for (var i = 1; i < counts.length; i++) {
      expect(counts[i] - counts[i - 1], lessThanOrEqualTo(6));
    }
    final free = _spritePainter();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    free.beginFrame(sprites: grid);
    // (New objects: the others remember the sprites they were drawn from.)
    for (final (o, owner) in _objects(1.8)) {
      free.cachedObject(canvas, o, owner, 0);
    }
    recorder.endRecording().dispose();
    expect(free.spriteCount, greaterThan(20));
    free.dispose();
    models.dispose();
  });

  test('only so many sprites are made in a frame; the others are drawn as shapes meanwhile and made later', () async {
    final objects = _objects(0.4);
    final grid = SpriteGrid(0.4, _dpr, 0, 0);
    final models = ModelPainter(spriteSettleMs: 0, spriteBudgetUs: 1 << 30, spriteMaxPerFrame: 10);
    final counts = <int>[];
    for (var i = 0; i < 3; i++) {
      await _sheet(0.4, (canvas) {
        models.beginFrame(sprites: grid);
        for (final (o, owner) in objects) {
          models.cachedObject(canvas, o, owner, 0);
        }
      });
      counts.add(models.spriteCount);
    }
    expect(counts, [10, 20, 30]);
    models.dispose();
  });

  test('sprites are made once the zoom has settled, up to a size; one serves all models that look alike', () async {
    final b = Building.create(BuildingType.farm, const Position(x: 0, y: 0), ownerID: 'me');
    final a = _building(b, const Offset(50, 80));
    final c = _building(b, const Offset(300, 120));
    Future<void> frame(ModelPainter models, SpriteGrid? grid, {bool sprites = true}) async {
      await _sheet(grid?.zoom ?? 1, (canvas) {
        models.beginFrame(sprites: grid);
        models.cachedObject(canvas, a, Ui3dTheme.ownColor, 0, sprites: sprites);
        models.cachedObject(canvas, c, Ui3dTheme.ownColor, 0, sprites: sprites);
      });
    }

    // Settled: one sprite for both.
    final models = _spritePainter();
    await frame(models, SpriteGrid(0.4, _dpr, 0, 0));
    expect(models.spriteCount, 1);
    // Close up: a sprite of that scale (the other stays a while for a zoom back).
    await frame(models, SpriteGrid(1.5, _dpr, 0, 0));
    expect(models.spriteCount, 2);
    // Very close (above 8 device pixels per base pixel): no more sprites, the pictures of the model are used.
    await frame(models, SpriteGrid(5, _dpr, 0, 0));
    expect(models.spriteCount, 2);
    // A scene drawn scaled around the model (a building growing) is not played from a sprite.
    final other = _spritePainter();
    await frame(other, SpriteGrid(0.4, _dpr, 0, 0), sprites: false);
    expect(other.spriteCount, 0);
    // The zoom has to stay put first.
    final waiting = ModelPainter(spriteSettleMs: 60000);
    await frame(waiting, SpriteGrid(0.4, _dpr, 0, 0));
    expect(waiting.spriteCount, 0);
    models.dispose();
    other.dispose();
    waiting.dispose();
  });

  test('a model that cannot be told where it is drawn stays a picture', () {
    final recorder = ModelRecorder(trackBounds: true);
    recorder.drawCircle(const Offset(10, 10), 5, Paint());
    recorder.drawPaint(Paint());
    final parts = recorder.finish();
    expect(recorder.partBounds, [null]);
    expect(SpriteModel.bake(parts, recorder.partBounds, recorder.partPhase, 1, 0), isNull);
  });

  test('the recorder tracks where a model is drawn (transforms, strokes)', () {
    final recorder = ModelRecorder(trackBounds: true);
    recorder.translate(100, 50);
    recorder.scale(2);
    recorder.drawRect(const Rect.fromLTWH(1, 2, 10, 20), Paint());
    recorder.drawLine(const Offset(0, 0), const Offset(0, -10), Paint()..strokeWidth = 4..style = PaintingStyle.stroke);
    final parts = recorder.finish();
    final box = recorder.partBounds.single!;
    // The rectangle at 102..122 x 54..94, the line up from (100, 50) to (100, 30).
    expect(box.left, lessThanOrEqualTo(100 - 4));
    expect(box.top, lessThanOrEqualTo(30 - 4));
    expect(box.right, greaterThanOrEqualTo(122));
    expect(box.bottom, greaterThanOrEqualTo(94));
    expect(box.width, lessThan(60));
    for (final p in parts) {
      (p as ui.Picture).dispose();
    }
  });
}
