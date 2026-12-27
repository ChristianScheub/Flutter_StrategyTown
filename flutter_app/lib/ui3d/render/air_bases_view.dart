import 'dart:ui' show Offset;

import 'package:game_core/game_core.dart';

import '../input/tap_resolver.dart';

/// The aircraft standing on their bases, as the maps show them: no figures, the base carries their number (concept air
/// force 6.4).
class AirBaseView {
  AirBaseView._();

  /// The ids of the aircraft that stand on an own base of their owner: they are not drawn and not counted as units.
  static Set<String> parked(GameState state) {
    if (identical(state, _state)) return _parked;
    _state = state;
    return _parked = {
      for (final u in state.units)
        if (AirBases.isBased(u) && AirBases.hasBaseAt(state, u.ownerID, u.position)) u.id,
    };
  }

  // (asked for my units and the others' on every build of the map)
  static GameState? _state;
  static Set<String> _parked = const {};

  /// Of [shown] (units of [state] a map may draw): those drawn as figures, and the badges of the others' bases.
  static (List<Unit>, List<AirBaseBadge>) split(GameState state, List<Unit> shown, {required bool own}) {
    final away = parked(state);
    if (away.isEmpty) return (shown, const []);
    return (
      [for (final u in shown) if (!away.contains(u.id)) u],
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
