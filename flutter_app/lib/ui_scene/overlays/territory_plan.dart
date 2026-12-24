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
  const TerritoryPlan(this.view, this.colors, {this.far = false});

  final TerritoryView view;

  /// The colour of every owner in the view (0xAARRGGBB).
  final Map<String, int> colors;

  /// The view is zoomed far out: wider, fuller lines, so that the borders stay readable.
  final bool far;

  /// Whether the borders are drawn for a far view at [zoom], given whether they were ([was]): a margin keeps them from flipping.
  static bool farAt(double zoom, {required bool was}) => zoom < (was ? 0.85 : 0.75);

  /// Null when there is nothing to draw. [palette]: the colours of the other players, as the models on the map have them (the
  /// same ids, so that a border has the colour of the buildings of its owner).
  static TerritoryPlan? of(TerritoryView? view, OwnerColors palette, {bool far = false}) {
    if (view == null || view.isEmpty) return null;
    return TerritoryPlan(view, {
      view.me: palette.of(view.me, own: true).toARGB32(),
      for (final id in view.others) id: palette.of(id, own: false).toARGB32(),
    }, far: far);
  }

  @override
  bool operator ==(Object other) => other is TerritoryPlan && other.far == far && identical(other.view, view) && mapEquals(other.colors, colors);

  @override
  int get hashCode => Object.hash(identityHashCode(view), colors.length, far);

  @override
  Iterable<void> build(ShapeBuffer out, HeightFn h) sync* {
    final shadow = OverlayStyle.c(OverlayStyle.shadow, far ? 0.55 : 0.3);
    // Far out the colour keeps more of its strength: red and orange are lost on the green land otherwise.
    int tone(String owner) => OverlayStyle.muted(colors[owner] ?? OverlayStyle.ownColor, far ? 0.04 : 0.32);
    var n = 0;
    for (final (p, owner) in view.band) {
      GroundShapes.tile(out, h, p.x, p.y, OverlayStyle.c(tone(owner), far ? 0.12 : 0.06), lift: 0.02);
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
      GroundShapes.edges(out, h, segs, far ? 0.22 : 0.09, shadow, lift: 0.02);
      yield null;
    }
    for (final entry in byOwner.entries) {
      GroundShapes.edges(out, h, entry.value, far ? 0.13 : 0.055, OverlayStyle.c(tone(entry.key), 1), lift: 0.03);
      yield null;
    }
    for (final entry in inner.entries) {
      GroundShapes.edges(out, h, entry.value, far ? 0.065 : 0.027, OverlayStyle.c(tone(entry.key), 1), lift: 0.04);
      yield null;
    }
  }
}
