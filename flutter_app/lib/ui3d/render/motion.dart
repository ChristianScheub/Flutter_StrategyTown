import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:game_core/game_core.dart';

import '../camera/iso_camera.dart';
import 'list_match.dart';
import 'models.dart';
import 'scene.dart';
import 'terrain_field.dart';

/// Short animations of the things on the map, worked out from what changed
/// between two looks at the game:
///
/// - a unit that moved glides (with a small hop) to its new tile;
/// - a unit or building that appeared grows out of the ground (a city or
///   building with a golden ring and sparks, a unit with a puff of dust);
/// - a unit or building that lost health shows the damage as a rising
///   number, shakes and sparks; the unit that hit it (one of yours or
///   theirs next to it that just used an action) lunges at it;
/// - a unit that is gone sinks into the ground in a cloud of dust;
/// - a unit that harvested where it stands swings at its work, chips of
///   wood, stone or grain fly and the amount rises as "+n" (with a puff
///   when the tile is used up).
///
/// Only looks: the game state already has the result, so taps and rules
/// are not affected. Times are seconds of one clock the caller owns.
class SceneMotion {
  /// Moves of more tiles than this jump (a loaded game, a teleport).
  static const int maxTiles = 4;
  static const double appearTime = 0.38;
  static const double textTime = 1.0;
  static const double hitTime = 0.32;
  static const double lungeTime = 0.36;
  static const double deathTime = 0.6;
  static const double ringTime = 0.75;

  /// How long the flash under a finger lasts.
  static const double tapTime = 0.32;
  static const double workTime = 0.7;

  /// A small puff of dust (feet setting off and landing, something new).
  static const double puffTime = 0.45;

  static double moveTime(int tiles) => math.min(0.55, 0.2 + 0.1 * tiles);

  final Map<String, Position> _last = {};
  final Map<String, int> _hp = {};
  final Map<String, int> _actions = {};
  final Map<String, (Unit, bool)> _lastUnits = {};

  /// The buildings of the last look (their health is in [_hp] by their id, as that of the units).
  List<Building> _buildings = const [];
  final Map<String, _Move> _moves = {};
  final Map<String, double> _born = {};
  final Map<String, double> _hit = {};
  final Map<String, _Lunge> _lunges = {};
  final Map<String, double> _work = {};

  /// What lay on the tiles units stood on at the last look.
  final Map<Position, (ResourceType?, int)> _ground0 = {};
  final List<_Effect> _effects = [];
  bool _first = true;

  /// Takes the current units and buildings at [now]. [own] tells whose they
  /// are (the player's own are drawn in the own colour).
  void update({
    required Iterable<Unit> units,
    required Iterable<Building> buildings,
    required double now,
    bool Function(String ownerId)? own,
    Tile Function(int x, int y)? tileAt,
  }) {
    final ground = <Position, (ResourceType?, int)>{};
    final seen = <String>{};
    final damaged = <(Position, int)>[];
    final acted = <Unit>[];
    for (final u in units) {
      seen.add(u.id);
      final prev = _last[u.id];
      if (prev == null) {
        if (!_first) {
          _born[u.id] = now;
          _effects.add(_Effect.dust(u.position, now, small: true));
        }
      } else if (prev != u.position) {
        final tiles = _dist(prev, u.position);
        if (tiles <= maxTiles) {
          final move = _Move(prev, u.position, now, moveTime(tiles));
          _moves[u.id] = move;
          // Feet on the ground: a puff where it sets off and where it lands.
          if (!u.isNaval && !u.isAir) {
            _effects
              ..add(_Effect.dust(prev, now, small: true))
              ..add(_Effect.dust(u.position, move.end - 0.05, small: true));
          }
        } else {
          _moves.remove(u.id);
        }
      } else if ((_actions[u.id] ?? 0) > u.actionsLeft) {
        acted.add(u);
      }
      _hpChange(u.id, u.position, u.currentHealth, now, damaged);
      if (tileAt != null) {
        final t = tileAt(u.position.x, u.position.y);
        final here = (t.resourceType, t.resourceAmount);
        ground[u.position] = here;
        final before = _ground0[u.position];
        if (!_first && prev == u.position && before != null && before.$1 != null && here.$2 < before.$2) {
          _harvested(u, before.$1!, before.$2 - here.$2, here.$2 <= 0, now);
        }
      }
      _actions[u.id] = u.actionsLeft;
      _last[u.id] = u.position;
      _lastUnits[u.id] = (u, own?.call(u.ownerID) ?? true);
    }
    // A building that is the very object it was has nothing to tell (a game has thousands): only the new and the changed
    // ones are looked at, and those that are gone are forgotten.
    final list = List.of(buildings);
    final match = ListMatch(_buildings);
    final same = Uint8List(_buildings.length);
    final changed = <String>{};
    for (final b in list) {
      final at = match.find(b);
      if (at >= 0) {
        same[at] = 1;
        continue;
      }
      changed.add(b.id);
      if (!_hp.containsKey(b.id) && !_first) {
        _born[b.id] = now;
        _effects.add(_Effect.ring(b.position, now, big: b.type == BuildingType.cityCenter));
      }
      _hpChange(b.id, b.position, b.currentHealth, now, damaged);
    }
    final gone = <String>[
      for (var i = 0; i < same.length; i++)
        if (same[i] == 0 && !changed.contains(_buildings[i].id)) _buildings[i].id,
    ];
    for (final id in gone) {
      _hp.remove(id);
      _born.remove(id);
    }
    _buildings = list;
    // Units that are gone sink away where they stood.
    for (final e in _lastUnits.entries.toList()) {
      if (seen.contains(e.key)) continue;
      final (u, mine) = e.value;
      if (!_first) {
        _effects.add(_Effect.death(u, mine, now));
        _effects.add(_Effect.dust(u.position, now));
        final hp = _hp[e.key];
        if (hp != null && hp > 0) {
          _effects.add(_Effect.text(u.position, '-$hp', const Color(0xFFFF6B5B), now));
          damaged.add((u.position, hp));
        }
      }
      _lastUnits.remove(e.key);
    }
    // Who hit whom: a unit that used an action without moving, near the
    // damage.
    for (final (target, _) in damaged) {
      Unit? best;
      var bestD = 1 << 30;
      for (final u in acted) {
        final d = _dist(u.position, target);
        if (d >= 1 && d <= 3 && d < bestD) {
          best = u;
          bestD = d;
        }
      }
      if (best != null) {
        _lunges[best.id] = _Lunge(best.position, target, now);
        acted.remove(best);
      }
    }
    // Only units are in [_last]; what is kept of the buildings that are gone went above.
    for (final id in _last.keys) {
      if (seen.contains(id)) continue;
      _hp.remove(id);
      _born.remove(id);
    }
    _last.removeWhere((id, _) => !seen.contains(id));
    _actions.removeWhere((id, _) => !seen.contains(id));
    _moves.removeWhere((id, m) => !seen.contains(id) || now >= m.end);
    _born.removeWhere((id, t) => now >= t + appearTime);
    _hit.removeWhere((id, t) => now >= t + hitTime);
    _lunges.removeWhere((id, l) => now >= l.start + lungeTime);
    _work.removeWhere((id, t) => !seen.contains(id) || now >= t + workTime);
    if (tileAt != null) {
      _ground0
        ..clear()
        ..addAll(ground);
    }
    _effects.removeWhere((e) => now >= e.start + e.duration);
    _first = false;
  }

  void _hpChange(String id, Position p, int hp, double now, List<(Position, int)> damaged) {
    final prev = _hp[id];
    _hp[id] = hp;
    if (prev == null || _first || prev == hp) return;
    if (hp < prev) {
      _effects.add(_Effect.text(p, '-${prev - hp}', const Color(0xFFFF6B5B), now));
      _effects.add(_Effect.sparks(p, now));
      _hit[id] = now;
      damaged.add((p, prev - hp));
    } else {
      _effects.add(_Effect.text(p, '+${hp - prev}', const Color(0xFF7BD88F), now));
    }
  }

  void _harvested(Unit u, ResourceType type, int amount, bool emptied, double now) {
    _work[u.id] = now;
    _effects.add(_Effect.chips(u.position, type, now));
    _effects.add(_Effect.text(u.position, '+$amount', _resourceColor(type), now + 0.12));
    if (emptied) _effects.add(_Effect.dust(u.position, now + 0.3));
  }

  static Color _resourceColor(ResourceType type) => switch (type) {
        ResourceType.wood => const Color(0xFFE0B07A),
        ResourceType.stone => const Color(0xFFE4E1DA),
        ResourceType.iron => const Color(0xFFF0A070),
        ResourceType.food => const Color(0xFFF4D76A),
      };

  static int _dist(Position a, Position b) => math.max((a.x - b.x).abs(), (a.y - b.y).abs());

  /// Everything is where it ends up: what was gliding, growing, shaking or flying is over (for a map that stands still).
  void settle() {
    _moves.clear();
    _born.clear();
    _hit.clear();
    _lunges.clear();
    _work.clear();
    _effects.clear();
  }

  /// A short flash on the tile a tap landed on, so a finger sees what it hit.
  void tap(Position p, double now) {
    _effects.removeWhere((e) => e.kind == _Kind.tap);
    _effects.add(_Effect._(_Kind.tap, p, now, tapTime));
  }

  /// Something is still animating at [now].
  /// Forgets what has finished by [now] (every reader checks the time as
  /// well: this only keeps the look-ups short).
  void prune(double now) {
    if (_moves.isNotEmpty) _moves.removeWhere((id, m) => now >= m.end);
    if (_born.isNotEmpty) _born.removeWhere((id, t) => now >= t + appearTime);
    if (_hit.isNotEmpty) _hit.removeWhere((id, t) => now >= t + hitTime);
    if (_lunges.isNotEmpty) _lunges.removeWhere((id, l) => now >= l.start + lungeTime);
    if (_work.isNotEmpty) _work.removeWhere((id, t) => now >= t + workTime);
    if (_effects.isNotEmpty) _effects.removeWhere((e) => now >= e.start + e.duration);
  }

  bool busy(double now) =>
      _moves.values.any((m) => now < m.end) ||
      _born.values.any((t) => now < t + appearTime) ||
      _hit.values.any((t) => now < t + hitTime) ||
      _lunges.values.any((l) => now < l.start + lungeTime) ||
      _work.values.any((t) => now < t + workTime) ||
      _effects.any((e) => now < e.start + e.duration);

  static Offset _ground(Position p, TerrainField field) =>
      IsoProjection.toBase(p.x + 0.5, p.y + 0.5, field.standHeight(p.x, p.y));

  /// [o] where it is drawn at [now]: on its way, lunging or shaking.
  SceneObject place(SceneObject o, double now, TerrainField field) {
    // Nothing moving at all (most frames): no look-ups per object.
    if (_moves.isEmpty && _lunges.isEmpty && _hit.isEmpty && _work.isEmpty) return o;
    var by = Offset.zero;
    var lift = 0.0;
    final m = _moves[o.id];
    if (m != null && o.kind == SceneKind.unit && now < m.end) {
      final t = ((now - m.start) / m.duration).clamp(0.0, 1.0);
      final e = t * t * (3 - 2 * t);
      by += (_ground(m.from, field) - _ground(m.to, field)) * (1 - e);
      if (!((o.unit?.isNaval ?? false) || o.isAir)) {
        // A low arc over the whole way plus a small hop per half tile:
        // it walks instead of sliding.
        final steps = 2 * _dist(m.from, m.to);
        lift += math.sin(t * math.pi) * 3 + (math.sin(t * math.pi * steps)).abs() * 2.2;
      }
    }
    final l = _lunges[o.id];
    if (l != null && now < l.start + lungeTime) {
      final t = (now - l.start) / lungeTime;
      // Out fast (a third), back slowly.
      final k = t < 0.33 ? math.pow(t / 0.33, 2).toDouble() : 1 - math.pow((t - 0.33) / 0.67, 0.6).toDouble();
      final d = _ground(l.target, field) - _ground(l.from, field);
      by += d * (0.35 * k);
    }
    final h = _hit[o.id];
    if (h != null && now < h + hitTime) {
      final t = (now - h) / hitTime;
      by += Offset(math.sin(t * math.pi * 6) * 2.2 * (1 - t), 0);
    }
    final w = _work[o.id];
    if (w != null && now < w + workTime) {
      // Two swings: a quick dip forward and back.
      final t = (now - w) / workTime;
      final swing = math.sin(t * math.pi * 4).abs() * (1 - t);
      by += Offset(2.2 * swing, 2.4 * swing);
    }
    if (by == Offset.zero && lift == 0) return o;
    return o.moved(by, lift: lift);
  }

  /// How far [id] has grown out of the ground at [now] (1: fully there).
  double grow(String id, double now) {
    if (_born.isEmpty) return 1;
    final born = _born[id];
    if (born == null) return 1;
    final t = ((now - born) / appearTime).clamp(0.0, 1.0);
    // Ease out with a slight overshoot.
    const c = 1.7;
    final u = t - 1;
    return 1 + (c + 1) * u * u * u + c * u * u;
  }

  /// Draws rings, sparks, dust, sinking units and numbers (on top of the
  /// scene, in base pixels).
  void paintEffects(
    Canvas canvas,
    double now,
    TerrainField field,
    ModelPainter models,
    Color Function(String ownerId, bool own) colorOf, {
    Rect? view,
  }) {
    for (final e in _effects) {
      final t = (now - e.start) / e.duration;
      if (t < 0 || t >= 1) continue;
      final g = _ground(e.at, field);
      // Off the screen ([view], in base pixels) nothing of it would show: the
      // largest effects stay well within this box around their spot.
      if (view != null &&
          (g.dx + _reachSide < view.left ||
              g.dx - _reachSide > view.right ||
              g.dy + _reachDown < view.top ||
              g.dy - _reachUp > view.bottom)) {
        continue;
      }
      switch (e.kind) {
        case _Kind.ring:
          _ring(canvas, g, t, e.big);
        case _Kind.sparks:
          _sparks(canvas, g.translate(0, -14), t, e.seed);
        case _Kind.dust:
          _dust(canvas, g, t, e.seed, e.big ? 1.0 : 0.6);
        case _Kind.death:
          final u = e.unit!;
          final alpha = (1 - t) * (1 - t);
          canvas.saveLayer(
            Rect.fromCenter(center: g.translate(0, -16), width: 60, height: 60),
            Paint()..color = Color.fromRGBO(0, 0, 0, alpha),
          );
          models.unit(canvas, u, g.translate(0, 8 * t), u.isAir ? 26 * (1 - t) : 0, colorOf(u.ownerID, e.big), e.start);
          canvas.restore();
        case _Kind.chips:
          _chips(canvas, g, t, e.resource!, e.seed);
        case _Kind.text:
          _text(canvas, g.translate(0, -34 - 28 * _Ease.easeOut(t)), e.text!, e.color, t);
        case _Kind.tap:
          _tapFlash(canvas, g, t);
      }
    }
  }

  /// How far an effect can reach from its spot, in base pixels: a city's
  /// ring and thrown chips to the side, falling chips below, a dying unit
  /// and a floating number above (generously).
  static const double _reachSide = 100, _reachDown = 150, _reachUp = 130;

  void _tapFlash(Canvas canvas, Offset g, double t) {
    final k = 0.82 + 0.22 * _Ease.easeOut(t);
    const w = IsoProjection.halfW, h = IsoProjection.halfH;
    final path = Path()
      ..moveTo(g.dx, g.dy - h * k)
      ..lineTo(g.dx + w * k, g.dy)
      ..lineTo(g.dx, g.dy + h * k)
      ..lineTo(g.dx - w * k, g.dy)
      ..close();
    final a = (1 - t) * (1 - t);
    canvas.drawPath(path, Paint()..color = Color.fromRGBO(255, 255, 255, 0.22 * a));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Color.fromRGBO(255, 255, 255, 0.9 * a),
    );
  }

  void _ring(Canvas canvas, Offset g, double t, bool big) {
    final r = (big ? 1.4 : 0.9) * IsoProjection.halfW * (0.3 + _Ease.easeOut(t));
    final a = (1 - t);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 * (1 - t) + 0.6
      ..color = Color.fromRGBO(0xE8, 0xC2, 0x6A, a);
    canvas.drawOval(Rect.fromCenter(center: g, width: r * 2, height: r), paint);
    // Sparks rising around it.
    final p = Paint();
    for (var i = 0; i < 10; i++) {
      final ang = i / 10 * 2 * math.pi;
      final rise = 6 + 26 * t * (0.6 + 0.4 * ((i * 37) % 10) / 10);
      final o = g + Offset(math.cos(ang) * r * 0.8, math.sin(ang) * r * 0.4 - rise);
      p.color = Color.fromRGBO(0xFF, 0xE8, 0xA0, a);
      canvas.drawCircle(o, 1.4 * (1 - t) + 0.4, p);
    }
  }

  void _sparks(Canvas canvas, Offset c, double t, int seed) {
    final p = Paint()
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..color = Color.fromRGBO(0xFF, 0xF1, 0xB0, 1 - t);
    for (var i = 0; i < 7; i++) {
      final ang = (i / 7 + seed * 0.13) * 2 * math.pi;
      final dir = Offset(math.cos(ang), math.sin(ang) * 0.7);
      final r0 = 3 + 10 * t, r1 = r0 + 5 * (1 - t);
      canvas.drawLine(c + dir * r0, c + dir * r1, p);
    }
    canvas.drawCircle(c, 5 * (1 - t), Paint()..color = Color.fromRGBO(255, 255, 255, 0.7 * (1 - t)));
  }

  void _dust(Canvas canvas, Offset g, double t, int seed, double size) {
    final p = Paint()..color = Color.fromRGBO(0xCF, 0xC6, 0xB0, 0.55 * (1 - t));
    for (var i = 0; i < 6; i++) {
      final ang = (i / 6 + seed * 0.07) * 2 * math.pi;
      final d = (6 + 14 * _Ease.easeOut(t)) * size;
      final o = g + Offset(math.cos(ang) * d, math.sin(ang) * d * 0.45 - 3 * t);
      canvas.drawCircle(o, (3 + 6 * t) * size, p);
    }
  }

  /// Bits of what is harvested flying up and falling back: wood chips,
  /// stone splinters, grain.
  void _chips(Canvas canvas, Offset g, double t, ResourceType type, int seed) {
    final (a, b) = switch (type) {
      ResourceType.wood => (const Color(0xFFC89A5E), const Color(0xFF7A4E28)),
      ResourceType.stone => (const Color(0xFFD8D3CB), const Color(0xFF8D877E)),
      ResourceType.iron => (const Color(0xFFB0683F), const Color(0xFF6C6560)),
      ResourceType.food => (const Color(0xFFF2CF5B), const Color(0xFFB9922F)),
    };
    final p = Paint();
    final alpha = t < 0.75 ? 1.0 : 1 - (t - 0.75) / 0.25;
    for (var i = 0; i < 10; i++) {
      final k = (i * 7919 + seed * 31) % 1000 / 1000;
      final ang = -math.pi / 2 + (k - 0.5) * 2.4;
      final speed = 30 + 26 * ((i * 37 + seed) % 10) / 10;
      // A throw: out along the angle, pulled down by gravity.
      final x = math.cos(ang) * speed * t;
      final y = math.sin(ang) * speed * t + 70 * t * t;
      final c = g + Offset(x, y - 8);
      p.color = (i.isEven ? a : b).withValues(alpha: alpha);
      final s = 1.2 + (i % 3) * 0.5;
      if (type == ResourceType.wood || type == ResourceType.stone) {
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(t * 9 + i);
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: s * 2.2, height: s * 1.2), p);
        canvas.restore();
      } else {
        canvas.drawCircle(c, s * 0.8, p);
      }
    }
  }

  void _text(Canvas canvas, Offset at, String text, Color color, double t) {
    final alpha = t < 0.7 ? 1.0 : 1 - (t - 0.7) / 0.3;
    final scale = t < 0.12 ? 0.6 + 0.4 * (t / 0.12) * 1.15 : 1.0;
    final builder = ParagraphBuilder(ParagraphStyle(textAlign: TextAlign.center))
      ..pushStyle(TextStyle(
        color: color.withValues(alpha: alpha),
        fontSize: 13 * scale,
        fontWeight: FontWeight.w800,
        shadows: [Shadow(color: Color.fromRGBO(0, 0, 0, 0.85 * alpha), blurRadius: 2, offset: const Offset(0, 1))],
      ))
      ..addText(text);
    final para = builder.build()..layout(const ParagraphConstraints(width: 60));
    canvas.drawParagraph(para, at.translate(-30, -para.height / 2));
  }
}

class _Move {
  final Position from;
  final Position to;
  final double start;
  final double duration;

  _Move(this.from, this.to, this.start, this.duration);

  double get end => start + duration;
}

class _Lunge {
  final Position from;
  final Position target;
  final double start;
  _Lunge(this.from, this.target, this.start);
}

enum _Kind { ring, sparks, dust, death, text, chips, tap }

class _Effect {
  final _Kind kind;
  final Position at;
  final double start;
  final double duration;
  final bool big;
  final int seed;
  final String? text;
  final Color color;
  final Unit? unit;
  final ResourceType? resource;

  _Effect._(this.kind, this.at, this.start, this.duration,
      {this.big = false, this.seed = 0, this.text, this.color = const Color(0xFFFFFFFF), this.unit, this.resource});

  factory _Effect.chips(Position p, ResourceType type, double now) =>
      _Effect._(_Kind.chips, p, now, SceneMotion.workTime, resource: type, seed: p.x * 13 + p.y * 5);

  factory _Effect.ring(Position p, double now, {bool big = false}) =>
      _Effect._(_Kind.ring, p, now, SceneMotion.ringTime, big: big);
  factory _Effect.sparks(Position p, double now) =>
      _Effect._(_Kind.sparks, p, now, SceneMotion.hitTime, seed: p.x * 7 + p.y);
  factory _Effect.dust(Position p, double now, {bool small = false}) =>
      _Effect._(_Kind.dust, p, now, small ? SceneMotion.puffTime : SceneMotion.deathTime,
          big: !small, seed: p.x + p.y * 3);
  factory _Effect.text(Position p, String text, Color color, double now) =>
      _Effect._(_Kind.text, p, now, SceneMotion.textTime, text: text, color: color);

  /// [mine]: the unit was the player's own (for its colour).
  factory _Effect.death(Unit u, bool mine, double now) =>
      _Effect._(_Kind.death, u.position, now, SceneMotion.deathTime, unit: u, big: mine);
}

/// The few easing curves used here (without importing the widgets library).
abstract final class _Ease {
  static double easeOut(double t) => 1 - (1 - t) * (1 - t);
}
