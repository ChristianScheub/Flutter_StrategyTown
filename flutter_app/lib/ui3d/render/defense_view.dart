import 'package:game_core/game_core.dart';

import '../hud/fire_stats.dart';

/// One tower's reach on the map: the tiles within [range] steps of [at].
class TowerReach {
  final Position at;
  final int range;
  final String owner;
  final bool airOnly;

  const TowerReach(this.at, this.range, this.owner, {this.airOnly = false});

  /// The tiles it reaches (counted along the grid, as towers aim).
  Set<Position> get tiles => {
        for (var dx = -range; dx <= range; dx++)
          for (var dy = -(range - dx.abs()); dy <= range - dx.abs(); dy++) Position(x: at.x + dx, y: at.y + dy),
      };
}

/// Where towers fire, for the map:
/// * the reach of the selected own tower, or of all own towers with the
///   defence view on (B1);
/// * the tiles a selected own unit could move to that lie in reach of an
///   enemy tower, with what its shot would do there (B2).
class DefenseView {
  final List<TowerReach> rings;

  /// Move tiles in reach of an enemy tower -> the most one shot takes there.
  final Map<Position, int> danger;

  const DefenseView({this.rings = const [], this.danger = const {}});

  bool get isEmpty => rings.isEmpty && danger.isEmpty;

  /// The reach of [b] (null: it does not fire).
  static TowerReach? reachOf(GameState state, Building b) {
    final f = TowerFire.of(state, b);
    return f == null ? null : TowerReach(b.position, f.range, b.ownerID, airOnly: f.airOnly);
  }

  /// The towers (towers, fortresses, flak) of players at war with [me].
  static List<(Building, TowerReach)> enemyTowers(GameState state, String me) => [
        for (final b in state.buildings)
          if (b.ownerID != me && DiplomacyRules.atWar(state, me, b.ownerID))
            if (reachOf(state, b) case final r?) (b, r),
      ];

  /// The most one enemy tower shot takes from [unit] standing at [at] (0:
  /// none reaches it). Towers fire at the end of the round, one shot each,
  /// at the nearest fighter first, so it is "up to".
  static int threatAt(GameState state, Unit unit, Position at, [List<(Building, TowerReach)>? towers]) {
    var worst = 0;
    // Made for the first tower in reach: a copy of the game with all its units, for every tile a unit can go to.
    late final probe = unit.copyWith(position: at);
    late final there = state.copyWith(units: [for (final u in state.units) u.id == unit.id ? probe : u]);
    for (final (b, r) in towers ?? enemyTowers(state, unit.ownerID)) {
      if (b.position.manhattanDistance(at) > r.range) continue;
      if (r.airOnly != unit.isAir) continue;
      final shot = switch (b) {
        DefensiveTower t => t.damageTo(there, probe, rangeBonus: ResearchRules.towerRangeBonus(state, b.ownerID)),
        _ => TowerFire.of(state, b)?.damage ?? 0,
      };
      if (shot > worst) worst = shot;
    }
    return worst;
  }

  static DefenseView of(GameState state, String me,
      {Building? selected, bool all = false, Unit? unit, List<Position> moves = const []}) {
    final rings = <TowerReach>[];
    if (all) {
      for (final b in state.buildings) {
        if (b.ownerID != me) continue;
        if (reachOf(state, b) case final r?) rings.add(r);
      }
    } else if (selected != null && selected.ownerID == me) {
      if (reachOf(state, selected) case final r?) rings.add(r);
    }
    final danger = <Position, int>{};
    if (unit != null && unit.ownerID == me && moves.isNotEmpty) {
      final towers = enemyTowers(state, me);
      if (towers.isNotEmpty) {
        for (final p in moves) {
          final hit = threatAt(state, unit, p, towers);
          if (hit > 0) danger[p] = hit;
        }
      }
    }
    return DefenseView(rings: rings, danger: danger);
  }
}
