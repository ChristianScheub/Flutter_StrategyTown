import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_view.dart';
import 'map_scan.dart';

/// With fog of war a computer player that knows no enemy city sends one fast
/// fighter out to look: to points ever farther around its first city, one
/// direction after the other, until a city of another player comes into
/// sight. Without fog of war it does nothing.
class ExploreModule {
  final AgentSession s;
  final AiMemory mem;

  ExploreModule(this.s, this.mem);

  /// The eight directions the scout tries in turn.
  static const _directions = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)];

  /// How far the first round of points lies from home, and how much farther each next one.
  static const int firstReach = 16, reachStep = 8;

  void run() {
    final state = s.state;
    if (!state.fogOfWar) return;
    final v = AiView(state, s.playerId);
    if (v.enemyCities.isNotEmpty || v.myCities.isEmpty) {
      mem.scoutId = null;
      mem.scoutTarget = null;
      return;
    }
    final scout = _scout(state, v);
    if (scout == null) return;
    final home = v.myCities.first.position;
    var target = mem.scoutTarget;
    if (target == null || scout.position.manhattanDistance(target) <= 2) {
      final leg = mem.scoutLeg++;
      final (dx, dy) = _directions[leg % _directions.length];
      final reach = firstReach + reachStep * (leg ~/ _directions.length);
      target = mem.scoutTarget = Position(x: home.x + dx * reach, y: home.y + dy * reach);
    }
    final step = MapScan(state).stepToward(scout, target);
    if (step == null || step == scout.position || !s.move(scout.id, step)) {
      // No way there: the next direction from the next round on.
      mem.scoutTarget = null;
    }
  }

  /// The scout of the last rounds while it lives, else the fastest land
  /// fighter that can still act.
  Unit? _scout(GameState state, AiView v) {
    final id = mem.scoutId;
    final kept = id == null ? null : GameState.unitById(state.units, id);
    if (kept != null && kept.ownerID == s.playerId) return kept;
    final candidates = [
      for (final u in v.army)
        if (!u.isNaval && !u.isAir && u.actionsLeft > 0 && !mem.drafted.contains(u.id)) u,
    ]..sort((a, b) => a.maxActions != b.maxActions ? b.maxActions.compareTo(a.maxActions) : a.id.compareTo(b.id));
    final scout = candidates.firstOrNull;
    mem.scoutId = scout?.id;
    mem.scoutTarget = null;
    return scout;
  }
}
