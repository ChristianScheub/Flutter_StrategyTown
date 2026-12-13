import 'package:game_core/game_core.dart';

/// A ruin on the map: a find (a technology) or the magic sword.
class RuinMark {
  final Position at;
  final bool sword;
  const RuinMark(this.at, {required this.sword});
}

/// What random events put on the map for one player: the ruins it knows of,
/// the reach of the magic sword round its bearer, and the region of a plague
/// with the units that fell ill. Null in a game without any of it.
class EventMarks {
  final List<RuinMark> ruins;

  /// Tiles within [EventRules.swordRadius] of the commander with the sword.
  final List<Position> aura;

  /// The bearer of the sword.
  final Position? bearer;

  /// Tiles of a running plague, and the player's units in them.
  final List<Position> plague;
  final List<Position> sick;

  const EventMarks({
    this.ruins = const [],
    this.aura = const [],
    this.bearer,
    this.plague = const [],
    this.sick = const [],
  });

  bool get isEmpty => ruins.isEmpty && aura.isEmpty && plague.isEmpty;

  static List<Position> _diamond(Position c, int r) => [
        for (var dx = -r; dx <= r; dx++)
          for (var dy = -(r - dx.abs()); dy <= r - dx.abs(); dy++) Position(x: c.x + dx, y: c.y + dy),
      ];

  static EventMarks? of(GameState state, String me) {
    if (!state.eventFrequency.isOn && state.events.isEmpty) return null;
    final ruins = [
      for (final s in EventRules.visibleSites(state, me))
        if (s.carrier == null) RuinMark(Position(x: s.x, y: s.y), sword: s.kind == EventKind.sword),
    ];
    final sword = EventRules.swordOf(state, me);
    final bearer = sword == null ? null : GameState.unitById(state.units, sword.carrier!)?.position;
    var plague = const <Position>[];
    var sick = const <Position>[];
    for (final e in EventRules.activeFor(state, me)) {
      if (e.kind != EventKind.plague) continue;
      final c = Position(x: e.x, y: e.y);
      plague = _diamond(c, e.radius);
      sick = [
        for (final u in state.units)
          if (u.ownerID == me && !u.isNaval && !u.isAir && u.position.manhattanDistance(c) <= e.radius) u.position,
      ];
    }
    final marks = EventMarks(
      ruins: ruins,
      aura: bearer == null ? const [] : _diamond(bearer, EventRules.swordRadius),
      bearer: bearer,
      plague: plague,
      sick: sick,
    );
    return marks.isEmpty ? null : marks;
  }
}
