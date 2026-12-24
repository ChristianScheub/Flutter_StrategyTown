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

  /// The game refused the city on the site (something the player has not seen): it looks for another one.
  siteRefused,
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

  /// Land a settler leaves alone for a while, by unit id: round the site the game refused, or a way an enemy holds.
  final _avoid = <String, List<({Position at, int radius, int until})>>{};

  /// How many runs in a row a settler has waited for enemies.
  final _waited = <String, int>{};

  /// After this many rounds of waiting the settler gives the site up and looks elsewhere ...
  static const patience = 3;

  /// ... and leaves that land alone for so many rounds.
  static const avoidRounds = 12;

  /// A way longer than this is not worth it: detours round water or closed land.
  static int longestWay(int distance) => 2 * distance + 10;

  /// Takes over goals a save brought.
  void restore(Map<String, Position> goals) {
    _memory.settleTargets
      ..clear()
      ..addAll(goals);
  }

  /// Forgets where [unitId] wanted to go (the player has it now).
  void forget(String unitId) {
    _memory.settleTargets.remove(unitId);
    _avoid.remove(unitId);
    _waited.remove(unitId);
  }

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
    // One settler at a time: each has its own land to leave alone.
    for (final unit in free) {
      final off = _avoid[unit.id] ?? const [];
      _memory.settleHeld
        ..clear()
        ..addAll(settlers.keys.where((id) => id != unit.id));
      ExpansionModule(session, _memory,
          danger: danger,
          onGoal: (id, p) => goals[id] = p,
          avoid: (p) => off.any((a) => a.until >= real.turn && a.at.manhattanDistance(p) <= a.radius),
          routeOk: (u, site, route) => route.length <= longestWay(u.position.manhattanDistance(site))).run();
    }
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
      var outcome = SettlerOutcome.walking;
      if (session.refused.contains(before.id) && before.actionsLeft >= 2) {
        // It stood on its site with all it takes and the game said no: never again there.
        _leave(before.id, before.position, real.cityGap > 6 ? real.cityGap ~/ 2 : 3, 1 << 30);
        _memory.settleTargets.remove(before.id);
        outcome = SettlerOutcome.siteRefused;
      } else if (after.position != before.position) {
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
      if (outcome == SettlerOutcome.waitsForEnemy && goal != null) {
        final rounds = _waited[before.id] = (_waited[before.id] ?? 0) + 1;
        if (rounds >= patience) {
          _leave(before.id, goal, 3, real.turn + avoidRounds);
          _memory.settleTargets.remove(before.id);
          _waited.remove(before.id);
        }
      } else {
        _waited.remove(before.id);
      }
      out.add(SettlerReport(before.id, outcome, after.position, outcome == SettlerOutcome.siteRefused ? null : goal));
    }
    return out;
  }

  void _leave(String unitId, Position at, int radius, int until) =>
      (_avoid[unitId] ??= []).add((at: at, radius: radius, until: until));
}

/// The pilot's commands: a move or a founding of the player's own, nothing else.
class _SettlerSession extends AgentSession {
  _SettlerSession(super.real, super.playerId, this.dispatch);

  final ActionResult Function(GameCommand) dispatch;

  /// The settlers whose founding the game refused.
  final Set<String> refused = {};

  @override
  ActionResult issue(GameCommand command) {
    if (command.playerId != playerId || (command is! MoveUnit && command is! FoundCity)) {
      return ActionResult.fail(real, ActionError.cannotAct);
    }
    final result = dispatch(command);
    if (result.ok) {
      real = result.state;
      accepted[command.type] = (accepted[command.type] ?? 0) + 1;
    } else if (command is FoundCity) {
      refused.add(command.unitId);
    }
    return result;
  }
}
