import 'package:flutter/foundation.dart' show listEquals;
import 'package:game_core/game_core.dart';

import '../../ui3d/render/event_marks.dart' show EventMarks;
import 'ground_shapes.dart';
import 'overlay_plan.dart';
import 'overlay_style.dart';

/// Sky and terrain events on the ground: mud, fallen-dry seabed, the land a flood
/// reaches and the flood water, the rings of meteorites (with posts for the
/// rounds left on the middle tile), a plague with the units that fell ill, the
/// reach of the magic sword and the ground of the ruins (their models are drawn
/// by the marks layer).
class EventPlan extends OverlayPlan {
  final List<Position> mud, seabed, zone, flooded, plague, sick, aura;
  final List<(Position, int, bool)> rings; // tile, rounds left, centre
  final List<(Position, bool)> ruins; // tile, sword
  final Position? bearer;

  /// A great battle: the enemy general and the place a tapped goal points at.
  final Position? general, spot;

  const EventPlan({
    this.general,
    this.spot,
    this.mud = const [],
    this.seabed = const [],
    this.zone = const [],
    this.flooded = const [],
    this.plague = const [],
    this.sick = const [],
    this.aura = const [],
    this.rings = const [],
    this.ruins = const [],
    this.bearer,
  });

  /// Null when there is nothing to draw.
  static EventPlan? of(EventMarks? e) {
    if (e == null || e.isEmpty) return null;
    return EventPlan(
      mud: e.mud,
      seabed: e.seabed,
      zone: e.zone,
      flooded: e.flooded,
      plague: e.plague,
      sick: e.sick,
      aura: e.aura,
      rings: [for (final r in e.rings) (r.at, r.rounds, r.centre)],
      ruins: [for (final r in e.ruins) (r.at, r.sword)],
      bearer: e.bearer,
      general: e.general,
      spot: e.spot,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EventPlan &&
      other.bearer == bearer &&
      other.general == general &&
      other.spot == spot &&
      listEquals(other.mud, mud) &&
      listEquals(other.seabed, seabed) &&
      listEquals(other.zone, zone) &&
      listEquals(other.flooded, flooded) &&
      listEquals(other.plague, plague) &&
      listEquals(other.sick, sick) &&
      listEquals(other.aura, aura) &&
      listEquals(other.rings, rings) &&
      listEquals(other.ruins, ruins);

  @override
  int get hashCode => Object.hash(mud.length, seabed.length, zone.length, flooded.length, plague.length, aura.length, rings.length);

  void _fill(ShapeBuffer out, HeightFn h, Iterable<Position> tiles, int color, double alpha,
      {double inset = 0.02, int? edge, double edgeAlpha = 0.8, double width = 0.06, double lift = 0.03}) {
    for (final p in capTiles(tiles)) {
      if (alpha > 0) GroundShapes.tile(out, h, p.x, p.y, OverlayStyle.c(color, alpha), inset: inset, lift: lift);
      if (edge != null) {
        GroundShapes.tileOutline(out, h, p.x, p.y, width, OverlayStyle.c(edge, edgeAlpha), inset: inset, lift: lift + 0.01);
      }
    }
  }

  @override
  Iterable<void> build(ShapeBuffer out, HeightFn h) sync* {
    _fill(out, h, mud, 0xFF7A5230, 0.42);
    yield null;
    _fill(out, h, seabed, 0xFFD9C48E, 0.5);
    yield null;
    _fill(out, h, zone, 0xFF4FA3E0, 0.18, inset: 0.06, edge: 0xFF8FD0FF, edgeAlpha: 0.75);
    yield null;
    _fill(out, h, flooded, 0xFF000000, 0, inset: 0.04, edge: 0xFF9AD8FF, edgeAlpha: 0.6);
    yield null;
    for (final (at, rounds, centre) in rings) {
      _fill(out, h, [at], 0xFFFF7A59, rounds <= 1 ? 0.36 : 0.26,
          inset: 0.05, edge: 0xFFFFB199, edgeAlpha: 1, width: centre ? 0.1 : 0.07);
      if (centre) {
        for (var i = 0; i < rounds; i++) {
          GroundShapes.box(out, h, at.x + (i - (rounds - 1) / 2) * 0.25, at.y.toDouble(), 0.14, 0.45, 0.14,
              OverlayStyle.c(0xFFFFE3D9, 0.95));
        }
      }
    }
    yield null;
    _fill(out, h, plague, 0xFFB07CF0, 0.3, inset: 0.05);
    yield null;
    _fill(out, h, sick, 0xFF000000, 0, inset: 0.14, edge: 0xFFD9B3F5, edgeAlpha: 1, width: 0.08);
    yield null;
    _fill(out, h, aura, 0xFF7EC8F0, 0.15, inset: 0.08, edge: 0xFF7EC8F0, edgeAlpha: 0.55);
    yield null;
    if (bearer != null) _fill(out, h, [bearer!], 0xFF000000, 0, inset: 0.02, edge: 0xFFBFE8FF, edgeAlpha: 1, width: 0.09);
    // The enemy general: a gold rim and a small crown of three points behind him.
    if (general case final g?) {
      _fill(out, h, [g], 0xFF000000, 0, inset: 0.02, edge: 0xFFE3C27E, edgeAlpha: 1, width: 0.09);
      for (final (dx, tall) in const [(-0.18, 0.2), (0.0, 0.32), (0.18, 0.2)]) {
        GroundShapes.box(out, h, g.x + dx, g.y - 0.3, 0.12, tall, 0.1, OverlayStyle.c(0xFFE3C27E, 1), up: 1.1);
      }
    }
    if (spot case final s?) _fill(out, h, [s], 0xFFE3C27E, 0.3, inset: 0.0, edge: 0xFFE3C27E, edgeAlpha: 1, width: 0.14);
    for (final (at, sword) in ruins) {
      final c = sword ? 0xFF7EC8F0 : 0xFFE3C27E;
      _fill(out, h, [at], 0xFF141A24, 0.4, inset: 0.1, edge: c, edgeAlpha: 0.9, width: 0.08);
    }
  }
}
