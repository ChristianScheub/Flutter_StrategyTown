import '../../models/buildings/building.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_abilities.dart';
import '../agent_session.dart';
import 'map_scan.dart';

/// Walks a builder to a site and builds there. Building needs action points
/// on the target tile, so the helper only builds when the unit can afford the
/// walk and the build in one turn; otherwise it moves closer.
class BuildHelper {
  /// Returns true if the building was placed this turn.
  static bool goAndBuild(
      AgentSession session, Unit unit, BuildingType type, Position site) {
    if (unit is! BuilderUnit) return false;
    final cost = (unit as BuilderUnit).getBuildActionCost(type);
    final dist = unit.position.manhattanDistance(site);
    if (dist == 0) return session.build(unit.id, type);
    if (dist + cost <= unit.actionsLeft) {
      if (session.move(unit.id, site)) {
        return session.build(unit.id, type);
      }
      return false;
    }
    final step = MapScan(session.state).stepToward(unit, site);
    if (step != null) session.move(unit.id, step);
    return false;
  }
}
