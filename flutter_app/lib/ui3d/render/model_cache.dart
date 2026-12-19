import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// A moving part of a model (a flag, a saw, sails), drawn anew in every
/// frame for the time t.
typedef ModelPart = void Function(Canvas canvas, double t);

/// A model as it was drawn once: pictures of its still parts and, between
/// them, its moving parts in the order they were drawn. Played back at the
/// same place, it gives the same picture as drawing the model again, for a
/// fraction of the work.
class CachedModel {
  final List<Object> parts;
  int used;
  bool disposed = false;

  CachedModel(this.parts, this.used);

  void play(Canvas canvas, double t) {
    for (final p in parts) {
      if (p is ui.Picture) {
        canvas.drawPicture(p);
      } else {
        (p as ModelPart)(canvas, t);
      }
    }
  }

  void dispose() {
    disposed = true;
    for (final p in parts) {
      if (p is ui.Picture) p.dispose();
    }
  }
}

/// The canvas a model is recorded on: still parts go into pictures, every
/// moving part ([cut]) ends the picture before it and starts a new one.
class ModelRecorder implements Canvas {
  final List<Object> _parts = [];

  /// With [trackBounds]: for each picture of the parts the box everything in
  /// it was drawn in (null where that cannot be told), and null for each
  /// moving part. Same order as the parts.
  final List<Rect?> partBounds = [];

  /// For each moving part, by how much its time is ahead per pixel the model
  /// stands to the right (a pennant's wave differs from one flag to the next:
  /// see [cut]); 0 for each picture. Same order as the parts.
  final List<double> partPhase = [];
  final bool trackBounds;
  Rect? _box;
  bool _unbounded = false;

  late ui.PictureRecorder _recorder;
  late Canvas _canvas;
  bool _drawn = false;

  ui.PictureRecorder? _scratchRecorder;
  Canvas? _scratch;

  /// Where a moving part is drawn while recording, so it leaves the same
  /// paint settings behind as when it is drawn on the screen.
  Canvas get scratch => _scratch ??= Canvas(_scratchRecorder = ui.PictureRecorder());

  ModelRecorder({this.trackBounds = false}) {
    _start();
  }

  void _start() {
    _recorder = ui.PictureRecorder();
    _canvas = Canvas(_recorder);
    _drawn = false;
    _box = null;
    _unbounded = false;
  }

  void _close() {
    final picture = _recorder.endRecording();
    if (_drawn) {
      _parts.add(picture);
      partPhase.add(0);
      if (trackBounds) partBounds.add(_unbounded ? null : _box);
    } else {
      picture.dispose();
    }
  }

  /// A moving part follows here. [phasePerX]: the part draws where it was
  /// recorded, but its time depends on where on the map that is (the time it
  /// is drawn for goes up by this much for each pixel further right).
  void cut(ModelPart part, {double phasePerX = 0}) {
    _close();
    _parts.add(part);
    partPhase.add(phasePerX);
    if (trackBounds) partBounds.add(null);
    _start();
  }

  // Where things are drawn ---------------------------------------------------

  /// Takes in [local] (in the current transform) with what its [paint] adds
  /// around it: half a stroke and more at corners, a hair for the edges.
  void _grow(Rect local, Paint paint, {bool stroked = false}) {
    if (!trackBounds || _unbounded) return;
    if (paint.maskFilter != null || paint.imageFilter != null) {
      _unbounded = true;
      return;
    }
    final r = local.inflate(stroked || paint.style == PaintingStyle.stroke ? paint.strokeWidth * 2 + 1 : 1);
    if (!r.isFinite) {
      _unbounded = true;
      return;
    }
    final m = _canvas.getTransform();
    if (m[3] != 0 || m[7] != 0 || m[15] != 1) {
      // Not a flat transform: where it ends up is not worked out here.
      _unbounded = true;
      return;
    }
    double x(double px, double py) => m[0] * px + m[4] * py + m[12];
    double y(double px, double py) => m[1] * px + m[5] * py + m[13];
    final xs = [x(r.left, r.top), x(r.right, r.top), x(r.left, r.bottom), x(r.right, r.bottom)];
    final ys = [y(r.left, r.top), y(r.right, r.top), y(r.left, r.bottom), y(r.right, r.bottom)];
    final box = Rect.fromLTRB(
      xs.reduce((a, b) => a < b ? a : b),
      ys.reduce((a, b) => a < b ? a : b),
      xs.reduce((a, b) => a > b ? a : b),
      ys.reduce((a, b) => a > b ? a : b),
    );
    _box = _box == null ? box : _box!.expandToInclude(box);
  }

  /// Something drawn whose extent is not worked out here.
  void _unknown() => _unbounded = true;

  /// The parts recorded; the recorder is used up.
  List<Object> finish() {
    _close();
    _scratchRecorder?.endRecording().dispose();
    return _parts;
  }

  Canvas get _d {
    _drawn = true;
    return _canvas;
  }

  @override
  void save() => _canvas.save();
  @override
  void saveLayer(Rect? bounds, Paint paint) {
    // A filter on a layer reaches beyond what is drawn in it.
    if (paint.imageFilter != null || paint.maskFilter != null) _unknown();
    _d.saveLayer(bounds, paint);
  }
  @override
  void restore() => _canvas.restore();
  @override
  void restoreToCount(int count) => _canvas.restoreToCount(count);
  @override
  int getSaveCount() => _canvas.getSaveCount();
  @override
  void translate(double dx, double dy) => _canvas.translate(dx, dy);
  @override
  void scale(double sx, [double? sy]) => _canvas.scale(sx, sy);
  @override
  void rotate(double radians) => _canvas.rotate(radians);
  @override
  void skew(double sx, double sy) => _canvas.skew(sx, sy);
  @override
  void transform(Float64List matrix4) => _canvas.transform(matrix4);
  @override
  Float64List getTransform() => _canvas.getTransform();
  @override
  void clipRect(Rect rect, {ui.ClipOp clipOp = ui.ClipOp.intersect, bool doAntiAlias = true}) =>
      _canvas.clipRect(rect, clipOp: clipOp, doAntiAlias: doAntiAlias);
  @override
  void clipRRect(RRect rrect, {bool doAntiAlias = true}) => _canvas.clipRRect(rrect, doAntiAlias: doAntiAlias);
  @override
  void clipRSuperellipse(ui.RSuperellipse rsuperellipse, {bool doAntiAlias = true}) =>
      _canvas.clipRSuperellipse(rsuperellipse, doAntiAlias: doAntiAlias);
  @override
  void clipPath(Path path, {bool doAntiAlias = true}) => _canvas.clipPath(path, doAntiAlias: doAntiAlias);
  @override
  Rect getLocalClipBounds() => _canvas.getLocalClipBounds();
  @override
  Rect getDestinationClipBounds() => _canvas.getDestinationClipBounds();
  @override
  void drawColor(Color color, BlendMode blendMode) {
    _unknown();
    _d.drawColor(color, blendMode);
  }
  @override
  void drawLine(Offset p1, Offset p2, Paint paint) {
    _grow(Rect.fromPoints(p1, p2), paint, stroked: true);
    _d.drawLine(p1, p2, paint);
  }
  @override
  void drawPaint(Paint paint) {
    _unknown();
    _d.drawPaint(paint);
  }
  @override
  void drawRect(Rect rect, Paint paint) {
    _grow(rect, paint);
    _d.drawRect(rect, paint);
  }
  @override
  void drawRRect(RRect rrect, Paint paint) {
    _grow(rrect.outerRect, paint);
    _d.drawRRect(rrect, paint);
  }
  @override
  void drawDRRect(RRect outer, RRect inner, Paint paint) {
    _grow(outer.outerRect, paint);
    _d.drawDRRect(outer, inner, paint);
  }
  @override
  void drawRSuperellipse(ui.RSuperellipse rsuperellipse, Paint paint) {
    _unknown();
    _d.drawRSuperellipse(rsuperellipse, paint);
  }
  @override
  void drawOval(Rect rect, Paint paint) {
    _grow(rect, paint);
    _d.drawOval(rect, paint);
  }
  @override
  void drawCircle(Offset c, double radius, Paint paint) {
    _grow(Rect.fromCircle(center: c, radius: radius), paint);
    _d.drawCircle(c, radius, paint);
  }
  @override
  void drawArc(Rect rect, double startAngle, double sweepAngle, bool useCenter, Paint paint) {
    _grow(rect, paint);
    _d.drawArc(rect, startAngle, sweepAngle, useCenter, paint);
  }
  @override
  void drawPath(Path path, Paint paint) {
    if (trackBounds) _grow(path.getBounds(), paint);
    _d.drawPath(path, paint);
  }
  @override
  void drawImage(ui.Image image, Offset offset, Paint paint) {
    _grow(offset & Size(image.width.toDouble(), image.height.toDouble()), paint);
    _d.drawImage(image, offset, paint);
  }
  @override
  void drawImageRect(ui.Image image, Rect src, Rect dst, Paint paint) {
    _grow(dst, paint);
    _d.drawImageRect(image, src, dst, paint);
  }
  @override
  void drawImageNine(ui.Image image, Rect center, Rect dst, Paint paint) {
    _grow(dst, paint);
    _d.drawImageNine(image, center, dst, paint);
  }
  @override
  void drawPicture(ui.Picture picture) {
    _unknown();
    _d.drawPicture(picture);
  }
  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) {
    if (trackBounds) {
      // The longest line, not the width the text was laid out in (which may
      // be unlimited).
      // A little more around: glyphs reach past the line they sit on.
      _grow((offset & Size(paragraph.longestLine, paragraph.height)).inflate(2), Paint());
    }
    _d.drawParagraph(paragraph, offset);
  }
  @override
  void drawPoints(ui.PointMode pointMode, List<Offset> points, Paint paint) {
    _unknown();
    _d.drawPoints(pointMode, points, paint);
  }
  @override
  void drawRawPoints(ui.PointMode pointMode, Float32List points, Paint paint) {
    _unknown();
    _d.drawRawPoints(pointMode, points, paint);
  }
  @override
  void drawVertices(ui.Vertices vertices, BlendMode blendMode, Paint paint) {
    _unknown();
    _d.drawVertices(vertices, blendMode, paint);
  }
  @override
  void drawAtlas(ui.Image atlas, List<RSTransform> transforms, List<Rect> rects, List<Color>? colors,
      BlendMode? blendMode, Rect? cullRect, Paint paint) {
    _unknown();
    _d.drawAtlas(atlas, transforms, rects, colors, blendMode, cullRect, paint);
  }
  @override
  void drawRawAtlas(ui.Image atlas, Float32List rstTransforms, Float32List rects, Int32List? colors,
      BlendMode? blendMode, Rect? cullRect, Paint paint) {
    _unknown();
    _d.drawRawAtlas(atlas, rstTransforms, rects, colors, blendMode, cullRect, paint);
  }
  @override
  void drawShadow(Path path, Color color, double elevation, bool transparentOccluder) {
    _unknown();
    _d.drawShadow(path, color, elevation, transparentOccluder);
  }
}
