import 'dart:math' as math;
import 'dart:ui' show Color, Offset;

import 'package:game_core/game_core.dart';

import '../input/tap_resolver.dart';

/// The aircraft standing on their bases, as the maps show them: no figures, the base carries their number (concept air
/// force 6.4).
class AirBaseView {
  /// The line round one's own patrol and round another's.
  static const Color ownPatrol = Color(0xFF9EF2FF), enemyPatrol = Color(0xFFFFB300);

  AirBaseView._();

  /// The ids of the aircraft that stand on an own base of their owner: they are not drawn and not counted as units.
  static Set<String> parked(GameState state) {
    if (identical(state, _state)) return _parked;
    _state = state;
    return _parked = {
      for (final u in state.units)
        if (AirBases.isBased(u) && AirBases.hasBaseAt(state, u.ownerID, u.position) && AirPatrols.of(state, u) == null)
          u.id,
    };
  }

  // (asked for my units and the others' on every build of the map)
  static GameState? _state;
  static Set<String> _parked = const {};

  /// Of [shown] (units of [state] a map may draw): those drawn as figures, and the badges of the others' bases.
  static (List<Unit>, List<AirBaseBadge>) split(GameState state, List<Unit> shown, {required bool own}) {
    final away = parked(state);
    // A patrolling aircraft is not parked: it is drawn over the centre of its patrol.
    final centres = {for (final p in state.patrols) p.unitId: p.centre};
    if (away.isEmpty && centres.isEmpty) return (shown, const []);
    return (
      [
        for (final u in shown)
          if (!away.contains(u.id))
            if (centres[u.id] case final at?) u.copyWith(position: at) else u,
      ],
      badges(own ? shown : const [], own ? const [] : shown, away),
    );
  }

  /// While a relocation picks its base: every own base (also an empty one) says how many of its seats are taken, or
  /// [full]. [badges] as the map had them; [squad] are the aircraft that fly.
  static List<AirBaseBadge> seats(GameState state, List<AirBaseBadge> badges, List<Unit> squad, String full) {
    final me = squad.first.ownerID, from = squad.first.position;
    final bases = {
      for (final b in state.buildings)
        if (b.type == BuildingType.airfield && b.ownerID == me) b.position,
      for (final u in state.units)
        if (u.ownerID == me && u.spec.hangar > 0) u.position,
    }..remove(from);
    return [
      for (final b in badges)
        if (!b.own || !bases.contains(b.at)) b,
      for (final at in bases)
        AirBaseBadge(
            at: at,
            lead: squad.first,
            own: true,
            ids: {for (final u in AirBases.aircraftAt(state, me, at)) u.id},
            ready: 0,
            label: AirBases.freeSeatsAt(state, me, at) < squad.length
                ? full
                : '${AirBases.aircraftAt(state, me, at).length}/${AirBases.seatsAt(state, me, at)}'),
    ];
  }

  /// What a tap on the number of [badge] asks for, or null when the tap is left to the map. With a target being picked
  /// ([picksTile]) it means the base's tile. A chosen unit that can go to or attack the tile [under] the finger keeps
  /// the tap. Otherwise an own base is selected ([buildingId] of its airfield, else [carrierId]), another's is tapped as
  /// its tile is.
  static MapTap? tap(AirBaseBadge badge,
      {required Position? under,
      required bool picksTile,
      required List<Position> moves,
      Set<Position>? targets,
      String? buildingId,
      String? carrierId}) {
    if (picksTile) return TapTile(badge.at);
    if (under != null && (moves.contains(under) || (targets?.contains(under) ?? false))) return null;
    if (!badge.own || moves.contains(badge.at)) return TapTile(badge.at);
    if (buildingId != null) return TapBuilding(buildingId);
    return carrierId == null ? TapTile(badge.at) : TapUnit(carrierId);
  }

  /// The target whose badge is nearest to the tap, within 48 dp: each entry is (the badge's place seen from the tap,
  /// in logical pixels, what it stands for).
  static T? hit<T>(List<(Offset, T)> badges) {
    T? best;
    var nearest = double.infinity;
    for (final (at, target) in badges) {
      if (at.dx.abs() <= 24 && at.dy.abs() <= 24 && at.distanceSquared < nearest) {
        (best, nearest) = (target, at.distanceSquared);
      }
    }
    return best;
  }

  /// One entry per base with aircraft, for the units of [units] and [enemyUnits] (what the map draws: fog of war has been
  /// applied to it) that are [parked].
  static List<AirBaseBadge> badges(Iterable<Unit> units, Iterable<Unit> enemyUnits, Set<String> parked) {
    final out = <AirBaseBadge>[];
    for (final (list, own) in [(units, true), (enemyUnits, false)]) {
      final bases = <(Position, String), List<Unit>>{};
      for (final u in list) {
        if (parked.contains(u.id)) (bases[(u.position, u.ownerID)] ??= []).add(u);
      }
      for (final at in bases.values) {
        out.add(AirBaseBadge(
            at: at.first.position,
            lead: at.first,
            own: own,
            ids: {for (final u in at) u.id},
            ready: at.where((u) => u.actionsLeft > 0).length));
      }
    }
    return out;
  }

  /// Whether [owner]'s aircraft are drawn as [me]'s side: own and allied ones.
  static bool friendly(GameState state, String me, String owner) =>
      owner == me || state.diplomacy.status(me, owner) == DiplomaticStatus.alliance;

  /// How far the patrol of [u] reaches from its centre: a fighter as far as it intercepts, another aircraft as far as
  /// it finds what it looks for, the stealth bomber or the submarine, with its owner's research.
  static int patrolReach(GameState state, Unit u) {
    if (AirApproach.intercepts(u)) return AirApproach.interceptRadius;
    var reach = 1;
    for (final MapEntry(key: medium, value: base) in u.spec.detects.entries) {
      final sought = medium == StealthMedium.submerged ? UnitType.submarine : UnitType.stealthBomber;
      final bonus = StealthRules.bonusOf(state, u.ownerID, medium);
      reach = math.max(reach, StealthRules.rangeOf(base, bonus, UnitSpecs.of(sought).stealth!.signature));
    }
    return reach;
  }

  /// The areas of the patrols [state] shows: their centres, whether they are [me]'s and how far they reach (see
  /// [patrolReach]).
  static List<(Position, bool, int)> patrolAreas(GameState state, String me) => {
        for (final p in state.patrols)
          if (GameState.unitById(state.units, p.unitId) case final u?)
            (p.centre, friendly(state, me, p.ownerId), patrolReach(state, u)),
      }.toList();

  /// The sides round the tiles within [radius] of [centre] (the flight radius on both maps): the tile and the way out of
  /// it, as (x, y, dx, dy).
  static Iterable<(int, int, int, int)> rim(Position centre, int radius) sync* {
    for (var dx = -radius; dx <= radius; dx++) {
      final rest = radius - dx.abs();
      for (final dy in rest == 0 ? const [0] : [-rest, rest]) {
        for (final (sx, sy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          if ((dx + sx).abs() + (dy + sy).abs() > radius) yield (centre.x + dx, centre.y + dy, sx, sy);
        }
      }
    }
  }
}

/// The aircraft of one owner on one base.
class AirBaseBadge {
  /// The base's tile.
  final Position at;

  /// One of them (of an empty base: one that may fly there): whose colour the badge has.
  final Unit lead;
  final bool own;
  final Set<String> ids;
  int get count => ids.length;

  /// How many of them can still fly this round.
  final int ready;

  /// What the badge says instead of the number (seats of a base while one is picked).
  final String? label;

  const AirBaseBadge(
      {required this.at, required this.lead, required this.own, required this.ids, required this.ready, this.label});
}
