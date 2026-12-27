import 'dart:ui' show Offset;

import 'package:game_core/game_core.dart';

/// The aircraft standing on their bases, as the maps show them: no figures, the base carries their number (concept air
/// force 6.4).
class AirBaseView {
  AirBaseView._();

  /// The ids of the aircraft that stand on an own base of their owner: they are not drawn and not counted as units.
  static Set<String> parked(GameState state) => {
        for (final u in state.units)
          if (AirBases.isBased(u) && AirBases.hasBaseAt(state, u.ownerID, u.position)) u.id,
      };

  /// Of [shown] (units of [state] a map may draw): those drawn as figures, and the badges of the others' bases.
  static (List<Unit>, List<AirBaseBadge>) split(GameState state, List<Unit> shown, {required bool own}) {
    final away = parked(state);
    if (away.isEmpty) return (shown, const []);
    return (
      [for (final u in shown) if (!away.contains(u.id)) u],
      badges(own ? shown : const [], own ? const [] : shown, away),
    );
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
            lead: at.first, own: own, ids: {for (final u in at) u.id}, ready: at.where((u) => u.actionsLeft > 0).length));
      }
    }
    return out;
  }
}

/// The aircraft of one owner on one base.
class AirBaseBadge {
  /// One of them: whose colour the badge has, and where it stands.
  final Unit lead;
  final bool own;
  final Set<String> ids;
  int get count => ids.length;

  /// How many of them can still fly this round.
  final int ready;

  const AirBaseBadge({required this.lead, required this.own, required this.ids, required this.ready});

  Position get at => lead.position;
}
