import 'package:game_core/ai_support.dart';

import '../perception/ai_view.dart';
import '../perception/unit_places.dart';
import 'engagement.dart';

/// A soldier that fights outside the turn of the army (put ashore in the hunt over the water): [id] strikes what is in
/// reach with [engagement], or else makes for [goal].
void landedStrike(Engagement engagement, String id, Position goal, {required AiView Function() view}) {
  final session = engagement.session;
  final unit = UnitPlaces.find(session.state.units, id);
  if (unit == null || !unit.canAct) return;
  final v = view();
  if (unit.type == UnitType.gasArtillery && (!engagement.profile.arsenal.usesGas || v.opponents.isEmpty)) return;
  final scan = MapScan(session.state);
  if (engagement.strike(unit, v.enemyUnits, v.enemyBuildings, scan: scan) == Struck.hit) return;
  final range = v.enemyUnits.any((u) => u.position == goal) ? (unit.combatCapability?.attackRange ?? 1) : 0;
  final step = scan.stepToAttack(unit, goal, range);
  if (step != null && step != unit.position) session.move(unit.id, step);
}
