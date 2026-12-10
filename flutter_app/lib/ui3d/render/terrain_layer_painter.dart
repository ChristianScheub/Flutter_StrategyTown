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

  TerrainLayerPainter({
    required this.renderer,
    required this.camera,
    required this.devicePixelRatio,
    required this.tileAt,
    required this.seen,
    required this.mapVersion,
    required this.seenVersion,
    required this.tick,
    required this.onError,
  }) : super(repaint: tick);

  @override
  void paint(Canvas canvas, Size size) {
    try {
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
      );
      canvas.restore();
      if (renderer.hasPending) tick.requestFrame();
    } catch (e, s) {
      onError(e, s);
    }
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
