import '../../ui3d/render/scene_painter.dart' show OwnerColors;
import '../../ui3d/render/territory_view.dart';
import 'package:flutter/foundation.dart' show mapEquals;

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

  /// Null when there is nothing to draw. [palette]: the colours of the other players, as the models on the map have them (the
  /// same ids, so that a border has the colour of the buildings of its owner).
  static TerritoryPlan? of(TerritoryView? view, OwnerColors palette) {
    if (view == null || view.isEmpty) return null;
    return TerritoryPlan(view, {
      view.me: palette.of(view.me, own: true).toARGB32(),
      for (final id in view.others) id: palette.of(id, own: false).toARGB32(),
    });
  }

  @override
  bool operator ==(Object other) => other is TerritoryPlan && identical(other.view, view) && mapEquals(other.colors, colors);

  @override
  int get hashCode => Object.hash(identityHashCode(view), colors.length);

  @override
  Iterable<void> build(ShapeBuffer out, HeightFn h) sync* {
    final shadow = OverlayStyle.c(OverlayStyle.shadow, 0.3);
    int tone(String owner) => OverlayStyle.muted(colors[owner] ?? OverlayStyle.ownColor);
    var n = 0;
    for (final (p, owner) in view.band) {
      GroundShapes.tile(out, h, p.x, p.y, OverlayStyle.c(tone(owner), 0.06), lift: 0.02);
      if (++n % 200 == 0) yield null;
    }
    yield null;
    final byOwner = <String, List<(double, double, double, double)>>{};
    final inner = <String, List<(double, double, double, double)>>{};
    for (final e in view.edges) {
      final seg = edgeSegment(e.x, e.y, e.dx, e.dy);
      (byOwner[e.owner] ??= []).add(seg);
      final other = e.other;
      if (other != null) (inner[other] ??= []).add(seg);
    }
    for (final segs in byOwner.values) {
      GroundShapes.edges(out, h, segs, 0.075, shadow, lift: 0.02);
      yield null;
    }
    for (final entry in byOwner.entries) {
      GroundShapes.edges(out, h, entry.value, 0.045, OverlayStyle.c(tone(entry.key), 0.85), lift: 0.03);
      yield null;
    }
    for (final entry in inner.entries) {
      GroundShapes.edges(out, h, entry.value, 0.022, OverlayStyle.c(tone(entry.key), 0.85), lift: 0.04);
      yield null;
    }
  }
}
