import 'package:game_core/ai_support.dart';

import '../perception/unit_places.dart';
import '../session/turn_context.dart';

/// A soldier that fights outside the turn of the army (put ashore in the hunt over the water): [id] strikes what is in
/// reach with [engage], which says whether it hit, or else makes for [goal].
void landedStrike(TurnContext turn, String id, Position goal,
    {required bool Function(Unit unit, List<Unit> enemyUnits, List<Building> enemyBuildings, MapScan scan) engage}) {
  final session = turn.session;
  final unit = UnitPlaces.find(session.state.units, id);
  if (unit == null || !unit.canAct) return;
  final v = turn.view;
  if (unit.type == UnitType.gasArtillery && (!turn.plan.profile.arsenal.usesGas || v.opponents.isEmpty)) return;
  final scan = MapScan(session.state);
  if (engage(unit, v.enemyUnits, v.enemyBuildings, scan)) return;
  final range = v.enemyUnits.any((u) => u.position == goal) ? (unit.combatCapability?.attackRange ?? 1) : 0;
  final step = scan.stepToAttack(unit, goal, range);
  if (step != null && step != unit.position) session.move(unit.id, step);
}
