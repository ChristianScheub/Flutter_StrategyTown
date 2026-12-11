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
  late ui.PictureRecorder _recorder;
  late Canvas _canvas;
  bool _drawn = false;

  ui.PictureRecorder? _scratchRecorder;
  Canvas? _scratch;

  /// Where a moving part is drawn while recording, so it leaves the same
  /// paint settings behind as when it is drawn on the screen.
  Canvas get scratch => _scratch ??= Canvas(_scratchRecorder = ui.PictureRecorder());

  ModelRecorder() {
    _start();
  }

  void _start() {
    _recorder = ui.PictureRecorder();
    _canvas = Canvas(_recorder);
    _drawn = false;
  }

  void _close() {
    final picture = _recorder.endRecording();
    if (_drawn) {
      _parts.add(picture);
    } else {
      picture.dispose();
    }
  }

  /// A moving part follows here.
  void cut(ModelPart part) {
    _close();
    _parts.add(part);
    _start();
  }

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
  void saveLayer(Rect? bounds, Paint paint) => _d.saveLayer(bounds, paint);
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
  void drawColor(Color color, BlendMode blendMode) => _d.drawColor(color, blendMode);
  @override
  void drawLine(Offset p1, Offset p2, Paint paint) => _d.drawLine(p1, p2, paint);
  @override
  void drawPaint(Paint paint) => _d.drawPaint(paint);
  @override
  void drawRect(Rect rect, Paint paint) => _d.drawRect(rect, paint);
  @override
  void drawRRect(RRect rrect, Paint paint) => _d.drawRRect(rrect, paint);
  @override
  void drawDRRect(RRect outer, RRect inner, Paint paint) => _d.drawDRRect(outer, inner, paint);
  @override
  void drawRSuperellipse(ui.RSuperellipse rsuperellipse, Paint paint) => _d.drawRSuperellipse(rsuperellipse, paint);
  @override
  void drawOval(Rect rect, Paint paint) => _d.drawOval(rect, paint);
  @override
  void drawCircle(Offset c, double radius, Paint paint) => _d.drawCircle(c, radius, paint);
  @override
  void drawArc(Rect rect, double startAngle, double sweepAngle, bool useCenter, Paint paint) =>
      _d.drawArc(rect, startAngle, sweepAngle, useCenter, paint);
  @override
  void drawPath(Path path, Paint paint) => _d.drawPath(path, paint);
  @override
  void drawImage(ui.Image image, Offset offset, Paint paint) => _d.drawImage(image, offset, paint);
  @override
  void drawImageRect(ui.Image image, Rect src, Rect dst, Paint paint) => _d.drawImageRect(image, src, dst, paint);
  @override
  void drawImageNine(ui.Image image, Rect center, Rect dst, Paint paint) => _d.drawImageNine(image, center, dst, paint);
  @override
  void drawPicture(ui.Picture picture) => _d.drawPicture(picture);
  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) => _d.drawParagraph(paragraph, offset);
  @override
  void drawPoints(ui.PointMode pointMode, List<Offset> points, Paint paint) => _d.drawPoints(pointMode, points, paint);
  @override
  void drawRawPoints(ui.PointMode pointMode, Float32List points, Paint paint) =>
      _d.drawRawPoints(pointMode, points, paint);
  @override
  void drawVertices(ui.Vertices vertices, BlendMode blendMode, Paint paint) =>
      _d.drawVertices(vertices, blendMode, paint);
  @override
  void drawAtlas(ui.Image atlas, List<RSTransform> transforms, List<Rect> rects, List<Color>? colors,
          BlendMode? blendMode, Rect? cullRect, Paint paint) =>
      _d.drawAtlas(atlas, transforms, rects, colors, blendMode, cullRect, paint);
  @override
  void drawRawAtlas(ui.Image atlas, Float32List rstTransforms, Float32List rects, Int32List? colors,
          BlendMode? blendMode, Rect? cullRect, Paint paint) =>
      _d.drawRawAtlas(atlas, rstTransforms, rects, colors, blendMode, cullRect, paint);
  @override
  void drawShadow(Path path, Color color, double elevation, bool transparentOccluder) =>
      _d.drawShadow(path, color, elevation, transparentOccluder);
}
