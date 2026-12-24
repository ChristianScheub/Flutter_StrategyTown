import '../commands/commands.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/units/unit.dart';
import '../rules/action_result.dart';
import '../rules/diplomacy_rules.dart';
import '../rules/era_rules.dart';
import '../rules/movement_rules.dart';
import 'agent_session.dart';
import 'rule_based/ai_memory.dart';
import 'rule_based/ai_view.dart';
import 'rule_based/expansion_module.dart';
import 'rule_based/map_scan.dart';

/// What a free settler did (or why it did nothing) when the pilot ran.
enum SettlerOutcome {
  /// It founded a city.
  founded,

  /// It walked on toward its site.
  walking,

  /// It stands on its site and founds with its next actions.
  arrived,

  /// Enemies are in reach of the way: it stays where it is.
  waitsForEnemy,

  /// No safe site it can walk to.
  noSite,

  /// The way is closed (a border, water, other units).
  blocked,
}

class SettlerReport {
  final String unitId;
  final SettlerOutcome outcome;

  /// Where the settler stands afterwards (for [SettlerOutcome.founded]: where the city is).
  final Position at;

  /// The site it wants (null: none).
  final Position? goal;

  const SettlerReport(this.unitId, this.outcome, this.at, this.goal);
}

/// Walks a human player's free settlers to new land and founds cities, with the
/// computer players' own site search ([ExpansionModule]). On top of what they
/// do, it keeps the settlers out of the reach of enemies at war and of their
/// towers. It gives ordinary [MoveUnit] and [FoundCity] commands through
/// [dispatch] and nothing else, and it plans with the game as the player knows
/// it (fog of war).
class SettlerPilot {
  /// The sites the settlers head for are kept from one turn to the next.
  final AiMemory _memory = AiMemory();

  /// The site each settler walks to, by unit id.
  Map<String, Position> get goals => Map.unmodifiable(_memory.settleTargets);

  /// Takes over goals a save brought.
  void restore(Map<String, Position> goals) {
    _memory.settleTargets
      ..clear()
      ..addAll(goals);
  }

  /// Forgets where [unitId] wanted to go (the player has it now).
  void forget(String unitId) => _memory.settleTargets.remove(unitId);

  /// An enemy this near is a danger whatever its reach.
  static const int nearRadius = 3;

  /// The tiles a settler of [me] keeps out of: within reach of an enemy
  /// fighter's next turn or of an enemy tower (at war), and the places of the
  /// random events the computer players avoid too.
  static bool Function(Position) dangerFor(GameState known, String me) {
    final view = AiView(known, me);
    final enemies = [
      for (final u in known.units)
        if (u.ownerID != me && u.isCombatUnit && DiplomacyRules.atWar(known, me, u.ownerID)) u,
    ];
    final visible = enemies.isEmpty ? null : EraRules.visibleRivals(known, me);
    final reach = [
      for (final e in enemies)
        (
          at: e.position,
          radius: e.maxActions * MovementRules.observedStride(known, me, e, visibleRivals: visible) +
              (e.combatCapability?.attackRange ?? 1),
        ),
    ];
    return (p) =>
        view.inDanger(p) ||
        reach.any((r) {
          final d = r.at.manhattanDistance(p);
          return d <= nearRadius || d <= r.radius;
        });
  }

  /// Moves the settlers of [me] that are not [held] (the player has those).
  /// [taken] are the places the player's own settlers head for: no free
  /// settler goes for the same land.
  List<SettlerReport> run(
    GameState real,
    String me, {
    required ActionResult Function(GameCommand) dispatch,
    Set<String> held = const {},
    Iterable<Position> taken = const [],
  }) {
    if (real.currentPlayerId != me || !real.isHumanPlayer(me) || real.isGameOver) return const [];
    final session = _SettlerSession(real, me, dispatch);
    final settlers = {
      for (final u in real.units)
        if (u.ownerID == me && u.type == UnitType.settler) u.id: u,
    };
    _memory.settleTargets.removeWhere((id, _) => !settlers.containsKey(id) || held.contains(id));
    _memory.settleHeld
      ..clear()
      ..addAll(held);
    var n = 0;
    final claims = {for (final p in taken) 'taken:${n++}': p};
    _memory.settleTargets.addAll(claims);

    final free = [
      for (final u in settlers.values)
        if (!held.contains(u.id) && u.canAct && !real.isEmbarked(u.id)) u,
    ];
    if (free.isEmpty) {
      _memory.settleTargets.removeWhere((id, _) => claims.containsKey(id));
      return const [];
    }
    final danger = dangerFor(session.state, me);
    final goals = <String, Position>{};
    ExpansionModule(session, _memory, danger: danger, onGoal: (id, p) => goals[id] = p).run();
    _memory.settleTargets.removeWhere((id, _) => claims.containsKey(id));

    final out = <SettlerReport>[];
    for (final before in free) {
      final after = GameState.unitById(session.real.units, before.id);
      final goal = goals[before.id];
      if (after == null) {
        _memory.settleTargets.remove(before.id);
        out.add(SettlerReport(before.id, SettlerOutcome.founded, before.position, before.position));
        continue;
      }
      final SettlerOutcome outcome;
      if (after.position != before.position) {
        outcome = SettlerOutcome.walking;
      } else if (goal == null) {
        outcome = danger(after.position) ? SettlerOutcome.waitsForEnemy : SettlerOutcome.noSite;
      } else if (goal == after.position) {
        outcome = SettlerOutcome.arrived;
      } else {
        final open = MapScan(session.state).stepToward(after, goal);
        outcome = open != null && MapScan(session.state, danger: danger).stepToward(after, goal) == null
            ? SettlerOutcome.waitsForEnemy
            : SettlerOutcome.blocked;
      }
      out.add(SettlerReport(before.id, outcome, after.position, goal));
    }
    return out;
  }
}

/// The pilot's commands: a move or a founding of the player's own, nothing else.
class _SettlerSession extends AgentSession {
  _SettlerSession(super.real, super.playerId, this.dispatch);

  final ActionResult Function(GameCommand) dispatch;

  @override
  ActionResult issue(GameCommand command) {
    if (command.playerId != playerId || (command is! MoveUnit && command is! FoundCity)) {
      return ActionResult.fail(real, ActionError.cannotAct);
    }
    final result = dispatch(command);
    if (result.ok) {
      real = result.state;
      accepted[command.type] = (accepted[command.type] ?? 0) + 1;
    }
    return result;
  }
}
