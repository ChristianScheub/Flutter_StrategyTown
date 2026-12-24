import '../../models/buildings/building.dart';
import '../../models/buildings/wall.dart';
import '../../models/game/game_state.dart';
import '../../models/game/objective_state.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../../rules/combat_rules.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/path_finder.dart';
import '../agent_session.dart';
import '../player_agent.dart';
import '../rule_based/ai_view.dart';
import '../../models/same_sort.dart';

/// The one place that turns a seat role of a mission into its behaviour. Scripted agents keep no memory, so a loaded
/// game plays on exactly as it would have.
PlayerAgent scriptedAgentFor(SeatRole role) => switch (role) {
      SeatRole.assault => const AssaultAgent(),
      SeatRole.guard => const GuardAgent(),
    };

/// Holds its place and attacks what is in reach.
final class GuardAgent implements PlayerAgent {
  const GuardAgent();

  @override
  void playTurn(AgentSession session) {
    for (final id in _fighters(session)) {
      _attackInReach(session, id);
    }
  }
}

/// Marches on the nearest enemy building or unit and attacks it; breaks the wall in its way.
final class AssaultAgent implements PlayerAgent {
  const AssaultAgent();

  /// How many targets, nearest first, a unit looks for a way to.
  static const int _tries = 4;

  @override
  void playTurn(AgentSession session) {
    for (final id in _fighters(session)) {
      if (_attackInReach(session, id)) continue;
      _march(session, id);
      _attackInReach(session, id);
    }
  }

  void _march(AgentSession session, String id) {
    final unit = _unit(session, id);
    if (unit == null || !unit.canAct) return;
    final state = session.real;
    final targets = _enemyPositions(session).toList()
      ..sortSame((a, b) {
        final d = unit.position.manhattanDistance(a).compareTo(unit.position.manhattanDistance(b));
        if (d != 0) return d;
        return a.y != b.y ? a.y.compareTo(b.y) : a.x.compareTo(b.x);
      });
    // The nearest target that can be reached; past a plugged ford the next one is taken.
    List<Position>? path;
    for (final goal in targets.take(_tries)) {
      path = _wayTo(state, unit, goal);
      if (path == null) {
        final wall = AiView(state, session.playerId).findBreach(unit, goal);
        if (wall != null) path = _wayTo(state, unit, wall.position);
      }
      if (path != null) break;
    }
    if (path == null) return;
    // As far along the way as this turn reaches.
    for (var i = path.length - 1; i >= 0; i--) {
      if (session.move(id, path[i])) return;
    }
  }
}

/// The way onto [goal] or, when it cannot be entered (a wall, a city), to the nearest tile beside it.
List<Position>? _wayTo(GameState state, Unit unit, Position goal) {
  final direct = PathFinder.path(state, unit, goal);
  if (direct != null) return direct;
  List<Position>? best;
  for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
    final beside = Position(x: goal.x + dx, y: goal.y + dy);
    if (beside == unit.position) return const [];
    final way = PathFinder.path(state, unit, beside);
    if (way != null && (best == null || way.length < best.length)) best = way;
  }
  return best;
}

List<String> _fighters(AgentSession session) => [
      for (final u in session.real.units)
        if (u.ownerID == session.playerId && u.combatCapability != null) u.id,
    ];

Unit? _unit(AgentSession session, String id) {
  for (final u in session.real.units) {
    if (u.id == id) return u;
  }
  return null;
}

/// Where the enemies' units and buildings stand (walls are no target of their own).
Iterable<Position> _enemyPositions(AgentSession session) sync* {
  final state = session.real;
  bool enemy(String owner) => owner != session.playerId && DiplomacyRules.atWar(state, session.playerId, owner);
  for (final Building b in state.buildings) {
    if (b is! Wall && enemy(b.ownerID)) yield b.position;
  }
  for (final u in state.units) {
    if (enemy(u.ownerID) && !state.isEmbarked(u.id)) yield u.position;
  }
}

/// Attacks an enemy unit or building (walls too) that is in reach; true if it did.
bool _attackInReach(AgentSession session, String id) {
  final unit = _unit(session, id);
  if (unit == null || !unit.canAct) return false;
  final state = session.real;
  final targets = [
    ..._enemyPositions(session),
    for (final b in state.buildings)
      if (b is Wall && DiplomacyRules.atWar(state, session.playerId, b.ownerID)) b.position,
  ];
  for (final target in targets) {
    if (CombatRules.canAttack(state, unit, target) && session.attack(id, target)) return true;
  }
  return false;
}
