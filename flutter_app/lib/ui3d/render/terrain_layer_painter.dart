import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../camera/iso_camera.dart';
import '../theme/ui3d_theme.dart';
import 'terrain_chunk.dart';
import 'terrain_field.dart';
import 'terrain_renderer.dart';

/// Asks for another frame, for example while chunks are still being built.
class RepaintTick extends ChangeNotifier {
  bool _scheduled = false;

  /// Repaints the listeners in the next frame (once, however often asked).
  void requestFrame() {
    if (_scheduled) return;
    _scheduled = true;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _scheduled = false;
      notifyListeners();
    });
  }
}

/// Paints the terrain (cached chunks) for one camera.
class TerrainLayerPainter extends CustomPainter {
  final TerrainRenderer renderer;
  final IsoCamera camera;
  final double devicePixelRatio;
  final TileLookup tileAt;
  final SeenLookup? seen;
  final Object mapVersion;
  final int seenVersion;
  final RepaintTick tick;
  final void Function(Object error, StackTrace stack) onError;

  /// What the chunks that are not made yet show (null: a plain patch): the land at its far level.
  final ChunkStandIn? standIn;

  /// Whether the whole map is kept as an image already (see [FrozenMap]): then the terrain makes none of its own.
  final bool Function()? held;

  TerrainLayerPainter({
    this.held,
    required this.renderer,
    required this.camera,
    required this.devicePixelRatio,
    required this.tileAt,
    required this.seen,
    required this.mapVersion,
    required this.seenVersion,
    required this.tick,
    required this.onError,
    this.standIn,
  }) : super(repaint: tick);

  @override
  void paint(Canvas canvas, Size size) {
    try {
      final still = renderer.still;
      final key = [camera.centerX, camera.centerY, camera.zoom, size.width, size.height, devicePixelRatio, mapVersion, seenVersion];
      final image = still.imageFor(key);
      if (image != null) {
        // The same pixels as drawing the terrain anew (see [TerrainStill]).
        canvas.drawImageRect(image, Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
            Offset.zero & size, Paint()..filterQuality = FilterQuality.none);
        return;
      }
      _draw(canvas, size);
      if (renderer.hasPending) {
        tick.requestFrame();
      } else if (!(held?.call() ?? false)) {
        still.makeLater(key, size, devicePixelRatio, _draw, tick, pending: () => renderer.hasPending, onError: onError);
      }
    } catch (e, s) {
      onError(e, s);
    }
  }

  void _draw(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Ui3dTheme.background);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final cam = camera.copy()..viewport = size;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(cam.zoom);
    final c = cam.centerBase;
    canvas.translate(-c.dx, -c.dy);
    renderer.paint(
      canvas,
      cam,
      devicePixelRatio: devicePixelRatio,
      tileAt: tileAt,
      seen: seen,
      mapVersion: mapVersion,
      seenVersion: seenVersion,
      standIn: standIn,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant TerrainLayerPainter old) =>
      old.camera.centerX != camera.centerX ||
      old.camera.centerY != camera.centerY ||
      old.camera.zoom != camera.zoom ||
      old.mapVersion != mapVersion ||
      old.seenVersion != seenVersion ||
      old.devicePixelRatio != devicePixelRatio ||
      old.renderer != renderer;
}

/// The terrain of a camera that stands still, as one image of the screen's
/// pixels. Drawn at the same pixels it was made for, it gives exactly the
/// picture the terrain chunks would draw, for one image instead of all their
/// shapes in every frame (the map repaints for its small movements). Only
/// made where the screen's size in pixels is whole.
class TerrainStill {
  /// How long the camera stays before the image is made.
  static const Duration settle = Duration(milliseconds: 800);

  List<Object?>? _key;
  ui.Image? _image;
  Timer? _timer;

  /// The image for [key], if it is made.
  ui.Image? imageFor(List<Object?> key) {
    final image = _image;
    if (image == null) return null;
    if (_same(_key!, key)) return image;
    drop();
    return null;
  }

  /// Set when making an image failed: the terrain is then always drawn.
  bool _off = false;

  /// Makes the image of [draw] for [key] once the camera stayed there for
  /// [settle], and repaints then. Every paint of another camera comes here
  /// again and starts the wait anew, so the image shows what the last paint
  /// showed. Not made while chunks are [pending] (it would keep their
  /// placeholders). The map fills the screen from its corner, so the image's
  /// pixels fall on the screen's pixels.
  void makeLater(List<Object?> key, Size size, double pixelRatio,
      void Function(Canvas canvas, Size size) draw, RepaintTick tick,
      {required bool Function() pending, void Function(Object error, StackTrace stack)? onError}) {
    final w = size.width * pixelRatio, h = size.height * pixelRatio;
    if (_off || w <= 0 || h <= 0 || w != w.roundToDouble() || h != h.roundToDouble()) return;
    _timer?.cancel();
    _timer = Timer(settle, () {
      _timer = null;
      try {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.transform(Float64List.fromList(
            [pixelRatio, 0, 0, 0, 0, pixelRatio, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]));
        draw(canvas, size);
        final picture = recorder.endRecording();
        if (pending()) {
          picture.dispose();
          tick.requestFrame();
          return;
        }
        drop();
        _image = picture.toImageSync(w.round(), h.round());
        picture.dispose();
        _key = key;
        tick.requestFrame();
      } catch (e, s) {
        _off = true;
        drop();
        onError?.call(e, s);
      }
    });
  }

  static bool _same(List<Object?> a, List<Object?> b) {
    for (var i = 0; i < a.length; i++) {
      final x = a[i], y = b[i];
      if (x is num ? x != y : !identical(x, y)) return false;
    }
    return true;
  }

  /// Forgets the image (and an image about to be made).
  void drop() {
    _timer?.cancel();
    _timer = null;
    _image?.dispose();
    _image = null;
    _key = null;
  }

  void dispose() => drop();
}
