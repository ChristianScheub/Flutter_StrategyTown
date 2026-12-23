import 'package:game_core/game_core.dart';

import '../services/auto_harvest/auto_harvest_runner.dart';

/// Where an own, exploring unit is heading: a flag at the target and a
/// dashed line from the unit to it on the map.
class ExploreMark {
  final String unitId;
  final Position from;
  final Position target;
  const ExploreMark(this.unitId, this.from, this.target);

  @override
  bool operator ==(Object other) =>
      other is ExploreMark && other.unitId == unitId && other.from == from && other.target == target;

  @override
  int get hashCode => Object.hash(unitId, from, target);

  /// The marks for the units of the current player that explore now. A goal
  /// the runner still remembers for a unit whose order has ended is left out.
  static List<ExploreMark> of(GameState state, AutoHarvestRunner runner) {
    final marks = <ExploreMark>[];
    for (final e in runner.exploreTargets.entries) {
      if (runner.orderOf(e.key)?.isExplore != true) continue;
      final unit = GameState.unitById(state.units, e.key);
      if (unit == null || unit.ownerID != state.currentPlayerId || state.isEmbarked(unit.id)) continue;
      if (unit.position == e.value) continue;
      marks.add(ExploreMark(unit.id, unit.position, e.value));
    }
    return marks;
  }
}
