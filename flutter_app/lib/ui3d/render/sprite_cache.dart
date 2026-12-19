import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'model_cache.dart';

/// Where the scene lies on the screen, for putting sprites on device pixels:
/// a base pixel (x, y) is at ((x * zoom + tx), (y * zoom + ty)) logical
/// pixels, which are [dpr] device pixels each.
///
/// With [snap] a model's ground point goes to the nearest whole device pixel,
/// so that what a sprite shows falls on the pixels the shapes would fall on
/// (crisp, at most half a pixel from where the shapes would be). Without it
/// (while the camera moves, and the terrain moves by fractions of pixels) the
/// sprite goes exactly where the ground point is, filtered.
///
/// The device pixels are counted from the canvas origin: a map that stands at
/// a fraction of a device pixel on the screen gets its sprites filtered.
class SpriteGrid {
  final double zoom, dpr, tx, ty;
  final bool snap;

  const SpriteGrid(this.zoom, this.dpr, this.tx, this.ty, {this.snap = true});

  SpriteGrid withSnap(bool snap) => SpriteGrid(zoom, dpr, tx, ty, snap: snap);

  /// Device pixels per base pixel.
  double get pixelScale => zoom * dpr;

  /// Where a ground point (base pixels) is, in device pixels.
  (double, double) deviceOf(Offset ground) {
    final x = (ground.dx * zoom + tx) * dpr, y = (ground.dy * zoom + ty) * dpr;
    return snap ? (x.roundToDouble(), y.roundToDouble()) : (x, y);
  }

  /// The box of base pixels that is [w] x [h] device pixels at ([left], [top]) of them.
  Rect baseBox(double left, double top, double w, double h) =>
      Rect.fromLTWH((left / dpr - tx) / zoom, (top / dpr - ty) / zoom, w / pixelScale, h / pixelScale);
}

/// A still part of a model as an image of what it showed: [image] was made
/// at [scale] pixels per base pixel, its top left corner [dx], [dy] device
/// pixels (whole ones) from the model's ground point.
class SpritePart {
  final ui.Image image;
  final double dx, dy, scale;

  SpritePart(this.image, this.dx, this.dy, this.scale);
}

/// A moving part of a model drawn at its ground point (it was recorded at
/// the origin), with the time [phasePerX] (see [ModelRecorder.cut]).
class SpriteLive {
  final ModelPart draw;
  final double phasePerX;

  SpriteLive(this.draw, this.phasePerX);
}

/// A model as images (its still parts) and the moving parts between them: the
/// same picture as drawing the model, with one image to draw where there were
/// a dozen shapes. Made for one scale, and for no place in particular: it is
/// played at the ground point of whichever object looks like this.
class SpriteModel {
  final List<Object> parts;
  final double scale;
  final int bytes;
  int used;
  bool disposed = false;

  SpriteModel._(this.parts, this.scale, this.bytes, this.used);

  /// Pixels in an image at most, a side. A model with a part larger than this
  /// (close up, the biggest) stays a picture.
  static const int maxSide = 512;

  /// [parts] drawn at the origin by a [ModelRecorder] that tracked bounds
  /// ([bounds]; [phase]: see [ModelRecorder.partPhase]), as images of [scale]
  /// device pixels per base pixel; null if a part cannot be made one (it is
  /// drawn in a way the recorder cannot bound, or is too big). Disposes the
  /// pictures it takes. Throws where images cannot be made at all (what was
  /// made is disposed then).
  static SpriteModel? bake(List<Object> parts, List<Rect?> bounds, List<double> phase, double scale, int frame) {
    final made = <Object>[];
    var bytes = 0;
    var images = 0;
    var ok = true;
    var i = 0;
    try {
      for (; i < parts.length; i++) {
        final part = parts[i];
        if (part is! ui.Picture) {
          made.add(SpriteLive(part as ModelPart, phase[i]));
          continue;
        }
        final box = bounds[i];
        if (ok && box != null) {
          // The image starts on a whole device pixel from the ground point, so
          // what it shows falls on the pixels the shapes would fall on.
          final r = box.inflate(1);
          final dx = (r.left * scale).floorToDouble(), dy = (r.top * scale).floorToDouble();
          final w = (r.right * scale).ceil() - dx.toInt(), h = (r.bottom * scale).ceil() - dy.toInt();
          if (w >= 1 && h >= 1 && w <= maxSide && h <= maxSide) {
            final recorder = ui.PictureRecorder();
            final canvas = Canvas(recorder);
            canvas.translate(-dx, -dy);
            canvas.scale(scale);
            canvas.drawPicture(part);
            final flat = recorder.endRecording();
            try {
              made.add(SpritePart(flat.toImageSync(w, h), dx, dy, scale));
              bytes += w * h * 4;
              images++;
            } finally {
              flat.dispose();
            }
          } else {
            ok = false;
          }
        } else {
          ok = false;
        }
        part.dispose();
      }
    } catch (_) {
      for (final m in made) {
        if (m is SpritePart) m.image.dispose();
      }
      for (var j = i; j < parts.length; j++) {
        final p = parts[j];
        if (p is ui.Picture) p.dispose();
      }
      rethrow;
    }
    final model = SpriteModel._(made, scale, bytes, frame);
    if (!ok || images == 0) {
      model.dispose();
      return null;
    }
    return model;
  }

  /// Draws the model standing at [ground]. The scale of [grid] is within a
  /// hair of [scale].
  void play(Canvas canvas, Offset ground, double t, SpriteGrid grid, Paint paint) {
    final k = grid.pixelScale / scale;
    final (gx, gy) = grid.deviceOf(ground);
    // Where the ground point is drawn (the same spot for the moving parts as
    // for the images, so a pennant stays on its pole).
    final origin = grid.baseBox(gx, gy, 0, 0).topLeft;
    for (final p in parts) {
      if (p is SpritePart) {
        final w = p.image.width.toDouble(), h = p.image.height.toDouble();
        final dst = grid.baseBox(gx + p.dx * k, gy + p.dy * k, w * k, h * k);
        canvas.drawImageRect(p.image, Rect.fromLTWH(0, 0, w, h), dst, paint);
      } else {
        // A moving part, drawn at the origin: moved to the ground point.
        final live = p as SpriteLive;
        canvas.save();
        canvas.translate(origin.dx, origin.dy);
        live.draw(canvas, t + live.phasePerX * ground.dx);
        canvas.restore();
      }
    }
  }

  void dispose() {
    disposed = true;
    for (final p in parts) {
      if (p is SpritePart) p.image.dispose();
    }
  }
}
