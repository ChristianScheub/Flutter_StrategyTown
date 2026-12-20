import 'package:game_core/game_core.dart';

import '../../ui3d/render/scene_painter.dart' show OwnerColors;
import '../../ui3d/render/territory_view.dart';
import 'ground_shapes.dart';
import 'overlay_plan.dart';
import 'overlay_style.dart';

/// The borders of the land on the ground (the realistic map): a light tint on the outermost tiles of every land and a line along
/// its edge in the colour of the owner; where two players meet the line has both colours. The same picture as the classic map
/// (`TerritoryView`), as data: equal plans draw the same.
class TerritoryPlan extends OverlayPlan {
  const TerritoryPlan(this.view, this.colors);

  final TerritoryView view;

  /// The colour of every owner in the view (0xAARRGGBB).
  final Map<String, int> colors;

  /// Null when there is nothing to draw.
  static TerritoryPlan? of(TerritoryView? view) {
    if (view == null || view.isEmpty) return null;
    final enemy = OwnerColors.of(view.others);
    return TerritoryPlan(view, {
      view.me: enemy.of(view.me, own: true).toARGB32(),
      for (final id in view.others) id: enemy.of(id, own: false).toARGB32(),
    });
  }

  @override
  bool operator ==(Object other) => other is TerritoryPlan && identical(other.view, view);

  @override
  int get hashCode => identityHashCode(view);

  @override
  Iterable<void> build(ShapeBuffer out, HeightFn h) sync* {
    final shadow = OverlayStyle.c(OverlayStyle.shadow, 0.4);
    var n = 0;
    for (final (p, owner) in view.band) {
      GroundShapes.tile(out, h, p.x, p.y, OverlayStyle.c(colors[owner] ?? OverlayStyle.ownColor, 0.13), lift: 0.012, sub: 1);
      if (++n % 200 == 0) yield null;
    }
    yield null;
    final byOwner = <String, List<(double, double, double, double)>>{};
    final inner = <String, List<(double, double, double, double)>>{};
    for (final e in view.edges) {
      final x = e.x.toDouble(), z = e.y.toDouble();
      final seg = switch ((e.dx, e.dy)) {
        (0, -1) => (x - 0.5, z - 0.5, x + 0.5, z - 0.5),
        (1, 0) => (x + 0.5, z - 0.5, x + 0.5, z + 0.5),
        (0, 1) => (x + 0.5, z + 0.5, x - 0.5, z + 0.5),
        _ => (x - 0.5, z + 0.5, x - 0.5, z - 0.5),
      };
      (byOwner[e.owner] ??= []).add(seg);
      final other = e.other;
      if (other != null) (inner[other] ??= []).add(seg);
    }
    for (final segs in byOwner.values) {
      GroundShapes.edges(out, h, segs, 0.14, shadow, lift: 0.02);
      yield null;
    }
    for (final entry in byOwner.entries) {
      GroundShapes.edges(out, h, entry.value, 0.08, OverlayStyle.c(colors[entry.key] ?? OverlayStyle.ownColor, 1), lift: 0.03);
      yield null;
    }
    for (final entry in inner.entries) {
      GroundShapes.edges(out, h, entry.value, 0.035, OverlayStyle.c(colors[entry.key] ?? OverlayStyle.ownColor, 1), lift: 0.04);
      yield null;
    }
  }
}
