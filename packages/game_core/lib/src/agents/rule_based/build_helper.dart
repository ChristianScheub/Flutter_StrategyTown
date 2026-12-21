import '../../rules/movement_rules.dart';
import '../../models/buildings/building.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_abilities.dart';
import '../../rules/build_rules.dart';
import '../../rules/path_finder.dart';
import '../agent_session.dart';

/// Walks a builder to a site and builds there. Building needs action points
/// on the target tile, so the helper only builds when the unit can afford the
/// walk and the build in one turn; otherwise it walks as far as it can.
class BuildHelper {
  /// Returns true if the building was placed this turn.
  static bool goAndBuild(
      AgentSession session, Unit unit, BuildingType type, Position site) {
    if (unit is! BuilderUnit) return false;
    // A site the rules refuse (land of another player, a tower that touches no land of its own) is not walked to.
    if (BuildRules.zoneError(session.state, session.playerId, type, site) != null) return false;
    final cost = (unit as BuilderUnit).getBuildActionCost(type);
    final route = PathFinder.path(session.state, unit, site);
    if (route == null) return false;
    if (route.isEmpty) return session.build(unit.id, type);
    if (MovementRules.walkCost(session.state, unit, route.length) + cost <= unit.actionsLeft) {
      return session.move(unit.id, site) && session.build(unit.id, type);
    }
    final end = MovementRules.legEnd(session.state, unit, route);
    if (end != null) session.move(unit.id, end);
    return false;
  }
}
