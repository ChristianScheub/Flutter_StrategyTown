import 'package:game_core/ai_support.dart';

import '../dials/ai_profile.dart';
import '../perception/ai_view.dart';
import '../perception/unit_places.dart';

/// A soldier that fights outside the turn of the army (put ashore in the hunt over the water): [id] strikes what is in
/// reach with [engage], which says whether it hit, or else makes for [goal].
void landedStrike(PlayerSession session, String id, Position goal,
    {required AiView Function() view,
    required AiProfile profile,
    required bool Function(Unit unit, List<Unit> enemyUnits, List<Building> enemyBuildings, MapScan scan) engage}) {
  final unit = UnitPlaces.find(session.state.units, id);
  if (unit == null || !unit.canAct) return;
  final v = view();
  if (unit.type == UnitType.gasArtillery && (!profile.arsenal.usesGas || v.opponents.isEmpty)) return;
  final scan = MapScan(session.state);
  if (engage(unit, v.enemyUnits, v.enemyBuildings, scan)) return;
  final range = v.enemyUnits.any((u) => u.position == goal) ? (unit.combatCapability?.attackRange ?? 1) : 0;
  final step = scan.stepToAttack(unit, goal, range);
  if (step != null && step != unit.position) session.move(unit.id, step);
}
