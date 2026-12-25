import 'package:flutter/foundation.dart' show Listenable, ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:game_core/game_core.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../../ui3d/render/general_badge.dart';
import '../../ui3d/render/troop_badge.dart';
import '../camera/map_camera.dart';
import '../camera/view_geometry.dart';
import '../models/objects/badge_plan.dart';

/// The owner badges over the units of the realistic map, drawn flat over the 3D picture. It paints only when the camera
/// or a badge changes, and takes no taps.
class UnitBadgesPainter extends CustomPainter {
  final SceneMapCamera camera;
  final ValueListenable<List<PlacedBadge>> badges;

  /// The tile of the enemy general of a great battle (his badge carries a crown above it); null: none.
  final Position? general;

  UnitBadgesPainter({required this.camera, required this.badges, this.general})
      : super(repaint: Listenable.merge([camera, badges]));

  @override
  void paint(Canvas canvas, Size size) {
    if (!camera.hasView || badges.value.isEmpty) return;
    final zoom = camera.zoom;
    final k = TroopBadge.screenHeight(zoom) / TroopBadge.height;
    final aim = camera.aim;
    final onScreen = (Offset.zero & size).inflate(40);
    int rank(PlacedBadge b) => b.selected ? 0 : (b.own ? 1 : 2);
    final shown = <(PlacedBadge, TroopBadge, (Offset, Size))>[];
    for (final b in badges.value) {
      final p = ViewGeometry.project(vm.Vector3(b.x, b.y, b.z), size, aim.dx, aim.dy, zoom);
      if (p == null || !onScreen.contains(p)) continue;
      final badge = TroopBadge(count: b.count, ready: b.ready, own: b.own);
      final s = badge.size * k;
      shown.add((b, badge, (p.translate(0, -s.height / 2), s)));
    }
    shown.sort((a, b) => rank(a.$1).compareTo(rank(b.$1)));
    final at = TroopBadge.place([for (final e in shown) e.$3], k: k);
    // The most important on top.
    for (var i = shown.length - 1; i >= 0; i--) {
      final (b, badge, (home, _)) = shown[i];
      TroopBadge.paintStem(canvas, at[i], home, k);
      canvas.save();
      canvas.translate(at[i].dx, at[i].dy);
      canvas.scale(k);
      badge.paint(canvas, b.color, faded: b.faded);
      badge.paintRank(canvas, b.unit);
      canvas.restore();
    }
    // The crowns over all badges.
    for (var i = 0; i < shown.length; i++) {
      final (b, _, (_, s)) = shown[i];
      if (b.own || b.unit.position != general) continue;
      canvas.save();
      canvas.translate(at[i].dx, at[i].dy - s.height / 2 - GeneralBadge.radius - 2);
      GeneralBadge.paint(canvas);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(UnitBadgesPainter old) => old.camera != camera || old.badges != badges || old.general != general;
}
