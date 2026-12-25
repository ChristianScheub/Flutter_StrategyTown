import 'package:game_core/game_core.dart';

/// A ruin on the map: a find (a technology) or the magic sword.
class RuinMark {
  final Position at;
  final bool sword;
  const RuinMark(this.at, {required this.sword});
}

/// One tile of the ring of a meteorite that is coming.
class RingMark {
  final Position at;
  final int rounds;
  final bool centre;
  const RingMark(this.at, this.rounds, {this.centre = false});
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

  /// The rings of meteorites that are announced: the tile, and the rounds
  /// left before the strike (2, 1).
  final List<RingMark> rings;

  /// Land a flood will cover (the next ring, or the whole reach when it is
  /// sure to come), and land that is under flood water now, fallen dry
  /// seabed, and mud.
  final List<Position> zone;
  final List<Position> flooded;
  final List<Position> seabed;
  final List<Position> mud;

  /// A great battle: where the enemy general stands (a crown over him), and the place a tapped goal points at.
  final Position? general, spot;

  const EventMarks({
    this.general,
    this.spot,
    this.rings = const [],
    this.zone = const [],
    this.flooded = const [],
    this.seabed = const [],
    this.mud = const [],
    this.ruins = const [],
    this.aura = const [],
    this.bearer,
    this.plague = const [],
    this.sick = const [],
  });

  bool get isEmpty =>
      ruins.isEmpty &&
      aura.isEmpty &&
      plague.isEmpty &&
      rings.isEmpty &&
      zone.isEmpty &&
      flooded.isEmpty &&
      seabed.isEmpty &&
      mud.isEmpty &&
      general == null &&
      spot == null;

  /// [marks] with those of a great battle.
  static EventMarks? withBattle(EventMarks? marks, {Position? general, Position? spot}) {
    if (general == null && spot == null) return marks;
    final m = marks ?? const EventMarks();
    return EventMarks(
      rings: m.rings,
      zone: m.zone,
      flooded: m.flooded,
      seabed: m.seabed,
      mud: m.mud,
      ruins: m.ruins,
      aura: m.aura,
      bearer: m.bearer,
      plague: m.plague,
      sick: m.sick,
      general: general,
      spot: spot,
    );
  }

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
    // Meteorites: the rings, with the rounds left.
    final rings = <RingMark>[];
    for (final e in TerrainEvents.coming(state)) {
      final c = Position(x: e.x, y: e.y);
      for (final p in _diamond(c, e.radius)) {
        rings.add(RingMark(p, e.start - state.turn, centre: p == c));
      }
    }
    // Floods, droughts and mud: what the map shows is the real terrain; these
    // marks say what is going to change, and what came of it.
    final flooded = <Position>[], seabed = <Position>[], mud = <Position>[], zone = <Position>[];
    if (state.events.terrain.isNotEmpty) {
      final running = {for (final e in state.events.effects) e.id: e};
      for (final c in state.events.terrain) {
        final p = Position(x: c.x, y: c.y);
        switch (c.kind) {
          case TerrainKind.flood:
            if (c.on) {
              flooded.add(p);
            } else if (running[c.effect] case final e? when c.ring <= TerrainEvents.floodLevel(e, state.turn + 1)) {
              zone.add(p);
            }
          case TerrainKind.dry:
            if (c.on) seabed.add(p);
          case TerrainKind.mud:
            if (state.turn <= c.until) mud.add(p);
        }
      }
    }
    // A flood that is sure to come (next round): the land it reaches.
    for (final f in EventRules.upcoming(state, me)) {
      if (f.kind == EventKind.flood && f.certain && f.happens && f.affected) {
        for (final t in TerrainEvents.planFor(state, me, f.start).tiles) {
          zone.add(t.$1);
        }
      }
    }
    final marks = EventMarks(
      rings: rings,
      zone: zone,
      flooded: flooded,
      seabed: seabed,
      mud: mud,
      ruins: ruins,
      aura: bearer == null ? const [] : _diamond(bearer, EventRules.swordRadius),
      bearer: bearer,
      plague: plague,
      sick: sick,
    );
    return marks.isEmpty ? null : marks;
  }
}
