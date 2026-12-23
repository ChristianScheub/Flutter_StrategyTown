import '../../rules/movement_rules.dart';
import '../../models/game/diplomacy.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../rules/diplomacy_deals.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/path_finder.dart';
import '../../rules/territory.dart';
import '../agent_session.dart';
import 'unit_places.dart';

/// A right of passage that ends within [DealRules.passageWarning] rounds: the units of the AI that stand in the land of the
/// partner leave it on their own. What stays is moved out by force at the end, and two combat units that stay are an offence
/// against the partner. The AI runs this at the start of its turn and again at its end, because the modules in between may have
/// walked units back in (the passage is still open until its last round).
abstract final class PassageExit {
  /// Moves the units of [session]'s player out of the land of every partner whose passage ends soon.
  static void leave(AgentSession s) {
    final me = s.playerId;
    final start = s.state;
    final partners = {
      for (final d in start.diplomacy.deals)
        if (d.terms.passage && d.involves(me) && d.roundsLeft(start.turn) <= DealRules.passageWarning && _closes(start, me, d.otherOf(me)))
          d.otherOf(me),
    };
    if (partners.isEmpty) return;
    // Whose land a tile is, as the game says (the perceived list may not know the partner's buildings).
    final land = Territory.of(s.real);
    bool near(int x, int y) {
      for (var dx = -DiplomacyRules.tensionReach; dx <= DiplomacyRules.tensionReach; dx++) {
        final rest = DiplomacyRules.tensionReach - dx.abs();
        for (var dy = -rest; dy <= rest; dy++) {
          if (partners.contains(land.ownerIdAt(x + dx, y + dy))) return true;
        }
      }
      return false;
    }

    for (final u in start.units) {
      if (u.ownerID != me || !partners.contains(land.ownerIdAt(u.position.x, u.position.y))) continue;
      final unit = UnitPlaces.find(s.state.units, u.id);
      if (unit == null || !unit.canAct || s.state.isEmbarked(unit.id)) continue;
      // The nearest tile that is no longer at the partner's border (staying right at it would be a tension of its own); failing
      // that, the nearest tile outside its land.
      Position? clear, outside;
      var clearCost = 1 << 30, outsideCost = 1 << 30;
      for (final e in PathFinder.reachable(s.state, unit, unit.actionsLeft * 6).entries) {
        final p = e.key;
        if (partners.contains(land.ownerIdAt(p.x, p.y))) continue;
        if (e.value < outsideCost) {
          outside = p;
          outsideCost = e.value;
        }
        if (e.value < clearCost && !near(p.x, p.y)) {
          clear = p;
          clearCost = e.value;
        }
      }
      final target = clear ?? outside;
      final route = target == null ? null : PathFinder.path(s.state, unit, target);
      if (route == null || route.isEmpty) continue;
      final leg = MovementRules.legEnd(s.state, unit, route);
      if (leg != null) s.move(unit.id, leg);
    }
  }

  /// Whether the land of [other] is closed to [me] but for the passage (peace or a pact): between allies and at war there is
  /// nothing to leave.
  static bool _closes(GameState state, String me, String other) {
    final status = state.diplomacy.status(me, other);
    return status == DiplomaticStatus.peace || status == DiplomaticStatus.pact;
  }
}
