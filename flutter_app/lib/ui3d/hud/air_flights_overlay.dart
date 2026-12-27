import 'dart:math' as math;

// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../camera/iso_camera.dart';
import '../render/air_bases_view.dart';
import '../render/models.dart';
import 'hud_style.dart';

/// The flights of a moment over the map (concept air force 6.2): the aircraft flies from its base to the target and back,
/// the fire on the way shows as it is passed. All of them at once, in under a second and a half; a tap ends them.
class AirFlightsOverlay extends StatefulWidget {
  final List<AirFlightRecord> flights;

  /// The player.
  final String me;

  /// The colour an owner has on the map.
  final Color Function(String owner) colorOf;

  /// Where a tile is on the screen (null: the map cannot say).
  final Offset? Function(Position)? pointOf;
  final VoidCallback onDone;

  const AirFlightsOverlay(
      {super.key,
      required this.flights,
      required this.me,
      required this.colorOf,
      required this.pointOf,
      required this.onDone,
      this.friendly});

  /// The flights of [after] that were not flown in [before]; two alike are two flights. None from before [round]: what a
  /// player knows of an old flight can change (an alliance, sight of everything), which does not make it a new one.
  static List<AirFlightRecord> since(List<AirFlightRecord> before, List<AirFlightRecord> after, int round) {
    final old = <AirFlightRecord, int>{};
    for (final f in before) {
      old[f] = (old[f] ?? 0) + 1;
    }
    final fresh = <AirFlightRecord>[];
    for (final f in after) {
      if (f.round < round) continue;
      final left = old[f] ?? 0;
      if (left == 0) {
        fresh.add(f);
      } else {
        old[f] = left - 1;
      }
    }
    return fresh;
  }

  /// The flights flown between [before] and [after], as [me] knows them now. Which are new is told from what was really
  /// flown, not from what the player knew then.
  static List<AirFlightRecord> news(GameState before, GameState after, String me) {
    final fresh = since(before.events.airFlights, after.events.airFlights, before.turn);
    if (fresh.isEmpty) return const [];
    return Perception.of(after.copyWith(events: after.events.copyWith(airFlights: fresh)), me).events.airFlights;
  }

  /// Whether the flight of [owner] is drawn as one of [me]'s side.
  final bool Function(String owner)? friendly;

  static const Duration duration = Duration(milliseconds: 1400);

  @override
  State<AirFlightsOverlay> createState() => _AirFlightsOverlayState();
}

class _AirFlightsOverlayState extends State<AirFlightsOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: AirFlightsOverlay.duration)
    ..forward().whenComplete(_done);

  void _done() {
    if (mounted) widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        key: const ValueKey('airFlights'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onDone,
        child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final box = context.findRenderObject();
              final origin = box is RenderBox && box.hasSize ? box.localToGlobal(Offset.zero) : Offset.zero;
              return CustomPaint(
                  painter: _FlightPainter(widget, _c.value, origin, DefaultTextStyle.of(context).style), size: Size.infinite);
            }),
      );
}

class _FlightPainter extends CustomPainter {
  final AirFlightsOverlay overlay;
  final double t;

  /// Where this painter's own corner is on the screen.
  final Offset origin;

  /// The font of the screen, for the damage.
  final TextStyle font;

  const _FlightPainter(this.overlay, this.t, this.origin, this.font);

  @override
  void paint(Canvas canvas, Size size) {
    final pointOf = overlay.pointOf;
    if (pointOf == null) return;
    Offset? screenOf(Position p) {
      final at = pointOf(p);
      return at == null ? null : at - origin;
    }
    // Out in the first half, home in the second.
    final out = t < 0.5, way = out ? t * 2 : (1 - t) * 2;
    for (final flight in overlay.flights) {
      final from = screenOf(flight.from), to = screenOf(flight.to);
      if (from == null || to == null) continue;
      final at = Offset.lerp(from, to, Curves.easeInOut.transform(way))!;
      _plane(canvas, flight, at, out ? to - from : from - to, _scaleAt(flight.from, from),
          overlay.friendly?.call(flight.owner) ?? flight.owner == overlay.me);
      final length = (to - from).distanceSquared;
      for (final hit in flight.hits) {
        final where = screenOf(hit.at);
        if (where == null) continue;
        // How far out along the way it happened.
        final d = where - from, line = to - from;
        final passed = length == 0 ? 0.0 : ((d.dx * line.dx + d.dy * line.dy) / length).clamp(0.0, 1.0);
        if (!out || way >= passed) _text(canvas, '−${hit.damage}', where.translate(0, -24 - 10 * t));
      }
    }
  }

  /// The smallest and largest the models are drawn, whatever the zoom: at the smallest about as large as a symbol of
  /// 32 pixels; the largest holds back an aircraft that flies close to the eye of a map with depth.
  static const double _smallest = 1.4, _largest = 2.4;

  static final _models = ModelPainter();
  static final _units = <UnitType, Unit>{};

  /// The model of the type on its way, turned to where it flies, over a ring on the ground: solid for one's own side,
  /// broken for the others'.
  void _plane(Canvas canvas, AirFlightRecord flight, Offset at, Offset course, double scale, bool own) {
    final ring = Rect.fromCenter(center: at, width: 30 * scale, height: 15 * scale);
    canvas.drawOval(ring, Paint()..color = const Color(0x38000000));
    for (final (width, color) in [(3.6, const Color(0xCC000000)), (2.0, own ? AirBaseView.ownPatrol : HudStyle.bad)]) {
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color;
      for (var i = 0; i < (own ? 1 : 8); i++) {
        canvas.drawArc(ring, i * math.pi / 4, own ? 2 * math.pi : math.pi / 7, false, line);
      }
    }
    // The way on the ground that the way on the screen stands for.
    final across = course.dx / IsoProjection.halfW, down = course.dy / IsoProjection.halfH;
    final unit = _units[flight.unitType] ??=
        UnitFactory.createUnit(flight.unitType, const Position(x: 0, y: 0), ownerID: '');
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(scale);
    _models.unit(canvas, unit, Offset.zero, 12, overlay.colorOf(flight.owner), t * 1.4,
        marks: false, heading: math.atan2(down - across, down + across));
    canvas.restore();
  }

  /// How large the map draws a model at [tile]: its zoom, within [_smallest] and [_largest].
  double _scaleAt(Position tile, Offset at) {
    final next = overlay.pointOf!(Position(x: tile.x + 1, y: tile.y));
    if (next == null) return _smallest;
    const step = Offset(IsoProjection.halfW, IsoProjection.halfH);
    return ((next - origin - at).distance / step.distance).clamp(_smallest, _largest);
  }

  void _text(Canvas canvas, String text, Offset at) {
    final painter = TextPainter(
        text: TextSpan(
            text: text,
            style: font.copyWith(
                color: HudStyle.bad,
                fontSize: 15,
                fontWeight: FontWeight.w900,
                shadows: const [Shadow(color: Color(0xFF000000), blurRadius: 4), Shadow(color: Color(0xFF000000), blurRadius: 2)])),
        textDirection: TextDirection.ltr)
      ..layout();
    painter.paint(canvas, at - Offset(painter.width / 2, painter.height / 2));
    painter.dispose();
  }

  @override
  bool shouldRepaint(_FlightPainter old) => old.t != t || !identical(old.overlay.flights, overlay.flights);
}
