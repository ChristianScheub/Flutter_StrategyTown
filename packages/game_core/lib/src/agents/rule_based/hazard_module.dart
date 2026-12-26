import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../../rules/path_finder.dart';
import '../../rules/terrain_events.dart';
import '../agent_session.dart';

/// Random events: units that stand in the ring of a meteorite (announced two
/// rounds ahead) or on land the flood stands on or reaches next round go to
/// the nearest place that is safe. Nothing more: the army planning keeps out
/// of such places through [AiView.inDanger].
class HazardModule {
  final AgentSession s;

  HazardModule(this.s);

  String get me => s.playerId;

  void run() {
    final state = s.state;
    for (final u in state.units) {
      if (u.ownerID != me || u.isNaval || u.isAir || state.isEmbarked(u.id) || !u.canAct || u.actionsLeft <= 0) continue;
      if (!TerrainEvents.hazardAt(state, u.position)) continue;
      final to = _safeSpot(u);
      if (to != null) s.move(u.id, to);
    }
  }

  /// The nearest tile [u] can reach this turn that is not a hazard.
  Position? _safeSpot(Unit u) {
    final reach = PathFinder.reachable(s.state, u, u.actionsLeft);
    Position? best;
    var bestCost = 1 << 30;
    for (final e in reach.entries) {
      if (e.key == u.position || TerrainEvents.hazardAt(s.state, e.key)) continue;
      if (e.value < bestCost ||
          (e.value == bestCost && best != null && (e.key.y < best.y || (e.key.y == best.y && e.key.x < best.x)))) {
        best = e.key;
        bestCost = e.value;
      }
    }
    return best;
  }
}
