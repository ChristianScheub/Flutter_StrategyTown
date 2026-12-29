import 'package:game_core/game_core.dart';
// The AI's own map helper: how its units walk to a far goal turn by turn.
// ignore: implementation_imports
import 'package:game_core/src/agents/rule_based/map_scan.dart';

import '../../utils/unit_names.dart';
import 'auto_harvest_service.dart';
import 'auto_travel_service.dart';
import '../../l10n/app_texts.dart';

/// Why a march waits for the player: enemies came in reach on the way.
class MarchStop {
  /// The enemy units that stopped it ("Go on" walks on past these).
  final Set<String> enemyIds;

  /// The largest enemy stack among them, for the message.
  final Position at;

  /// "March stopped: 33 Knights + 2 Archers · 12 Musketeers came in reach at (4, −15)".
  final String text;

  /// "12 Musketeers came in reach at (4, −15)".
  final String reason;

  const MarchStop(this.enemyIds, this.at, this.text, this.reason);
}

/// What a marching group does in one turn.
class MarchTurn {
  /// The moves, in the order they are to be given.
  final List<AutoStep> steps;

  /// One message for the whole group at most.
  final AutoNotice? notice;

  /// Members that stand on the destination: their part of the march is done.
  final Set<String> arrived;

  /// Members that are gone or no longer the player's.
  final Set<String> gone;

  /// Set when the march waits for the player.
  final MarchStop? stop;

  /// The way on is blocked (the group got no closer).
  final bool blocked;

  /// The state the moves lead to.
  final GameState state;

  const MarchTurn(this.steps, this.state,
      {this.notice, this.arrived = const {}, this.gone = const {}, this.stop, this.blocked = false});
}

/// Plans marches: several units of the human player walk to one destination
/// together, over as many turns as it takes, at the pace of the slowest of
/// them. Each turn the slowest unit takes its step (chosen the way the
/// rule-based AI walks its units, [MapScan.stepToward]) and the others go to
/// the tile it reached, so the group arrives together instead of strung out.
///
/// A march never walks into enemy reach and never attacks: when an enemy at
/// war comes in reach, the whole group stops and waits for the player.
///
/// Pure: reads the game state and returns ordinary [MoveUnit] commands,
/// checked with the movement rule itself.
abstract final class MarchService {
  /// How far [u] can strike in its next turn: walk, then attack (as the AI
  /// reckons it).
  static int reachOf(Unit u, {int stride = 1}) => (u.maxActions - 1) * stride + (u.combatCapability?.attackRange ?? 1);

  /// Whether [enemy] could attack [p] in its next turn. With [state] its own land counts (see [canCover]).
  static bool canHit(Unit enemy, Position p, {int stride = 1, GameState? state}) => canCover(state, enemy, p,
      tiles: (enemy.maxActions - 1) * stride, range: enemy.combatCapability?.attackRange ?? 1);

  /// Whether [enemy], walking [tiles] of other than own land and then striking [range] tiles far, gets at [p]. Its own land counts half:
  /// standing on it, the whole way counts double (to be on the safe side); outside it, the way over it is worked out, without regard
  /// to what else is in the way.
  static bool canCover(GameState? state, Unit enemy, Position p, {required int tiles, required int range}) {
    final from = enemy.position;
    final line = from.manhattanDistance(p);
    if (line <= tiles + range) return true;
    if (state == null || line > 2 * tiles + range) return false;
    final land = Territory.of(state);
    if (land.ownerAt(from) == enemy.ownerID) return true;
    if (!land.owners.contains(enemy.ownerID)) return false;
    // Tiles by their cost in half tiles, cheapest first (a step costs 1 or 2).
    final budget = 2 * tiles;
    final at = List.generate(budget + 1, (_) => <Position>[]);
    final best = <Position, int>{from: 0};
    at[0].add(from);
    for (var c = 0; c < budget; c++) {
      for (final q in at[c]) {
        if (best[q]! < c) continue;
        for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          final n = Position(x: q.x + dx, y: q.y + dy);
          final cost = c + (land.ownerIdAt(n.x, n.y) == enemy.ownerID ? 1 : 2);
          final rest = n.manhattanDistance(p) - range;
          // Every step costs at least 1: a tile too far from [p] for what is left is of no use.
          if (cost + (rest > 0 ? rest : 0) > budget) continue;
          if (rest <= 0) return true;
          final known = best[n];
          if (known != null && known <= cost) continue;
          best[n] = cost;
          at[cost].add(n);
        }
      }
    }
    return false;
  }

  /// Whether [unit] can join a march (aircraft and units on board cannot).
  static bool supports(GameState state, Unit unit) => AutoTravelService.supports(state, unit);

  /// [run], a search for the march of [members]: swimmers who march with others stay ashore with them.
  static T together<T>(GameState state, Iterable<Unit> members, T Function() run) =>
      members.every((u) => SwimRules.canSwim(state, u)) || !members.any((u) => u.spec.amphibious) ? run() : SwimRules.ashore(run);

  /// The member that sets the pace: the one with the fewest steps this turn
  /// (then the fewest per turn, then by id, so it stays the same).
  static Unit? pacer(Iterable<Unit> members, {GameState? state}) {
    int now(Unit unit) => state == null ? unit.actionsLeft : MovementRules.reachBudget(state, unit);
    int full(Unit unit) => state == null ? unit.maxActions : MovementRules.fullReach(state, unit);
    Unit? best;
    for (final u in members) {
      if (!u.canAct) continue;
      if (best == null ||
          now(u) < now(best) ||
          now(u) == now(best) &&
              (full(u) < full(best) || full(u) == full(best) && u.id.compareTo(best.id) < 0)) {
        best = u;
      }
    }
    return best;
  }

  /// Where a march to [goal] really ends: [goal] itself, or, when a land
  /// unit cannot stand there (an enemy city), the free tile next to it
  /// closest to [from]. Null when there is no such tile.
  static Position? destinationFor(GameState state, Unit unit, Position goal, Position from) {
    if (AutoTravelService.canStandOn(state, unit, goal)) return goal;
    final building = state.getBuildingAt(goal);
    if (building == null || building.ownerID == unit.ownerID) return null;
    Position? best;
    for (var dx = -1; dx <= 1; dx++) {
      for (var dy = -1; dy <= 1; dy++) {
        if (dx == 0 && dy == 0) continue;
        final p = Position(x: goal.x + dx, y: goal.y + dy);
        if (!state.map.isValidPosition(p) || !AutoTravelService.canStandOn(state, unit, p)) continue;
        if (best == null || p.manhattanDistance(from) < best.manhattanDistance(from)) best = p;
      }
    }
    return best;
  }

  /// What the group [memberIds] of [playerId] does this turn on its march to
  /// [goal]. Enemies in [ignore] were seen by the player already ("Go on")
  /// and stop the march no more. [routes] keeps the long route of the pacer
  /// between turns.
  static MarchTurn plan(GameState state, String playerId, List<String> memberIds, Position goal,
          {Set<String> ignore = const {}, TravelRoutes? routes}) =>
      together(state, [for (final id in memberIds) ?GameState.unitById(state.units, id)],
          () => _plan(state, playerId, memberIds, goal, ignore: ignore, routes: routes));

  static MarchTurn _plan(GameState state, String playerId, List<String> memberIds, Position goal,
      {Set<String> ignore = const {}, TravelRoutes? routes}) {
    final members = <Unit>[];
    final gone = <String>{};
    for (final id in memberIds) {
      final u = GameState.unitById(state.units, id);
      if (u == null || u.ownerID != playerId) {
        gone.add(id);
      } else {
        members.add(u);
      }
    }
    final name = armyName(members, state);
    final at = tileText(goal);
    if (!state.isHumanPlayer(playerId)) return MarchTurn(const [], state, gone: gone);
    final arrived = {
      for (final u in members)
        if (u.position == goal) u.id
    };
    final moving = [
      for (final u in members)
        if (u.position != goal && supports(state, u)) u
    ];
    if (members.isEmpty) return MarchTurn(const [], state, gone: gone);
    if (moving.isEmpty) {
      return MarchTurn(const [], state,
          gone: gone,
          arrived: {for (final u in members) u.id},
          notice: AutoNotice(members.first.id, AutoNoticeKind.arrived, tr('autoTravel:arrived', args: {'name': name, 'at': at})));
    }

    final enemies = [
      for (final e in AutoHarvestService.enemiesOf(state, playerId))
        if (!ignore.contains(e.id)) e,
    ];
    // Enemies in reach: the group stops and the player decides.
    final visible = enemies.isEmpty ? const <String>{} : EraRules.visibleRivals(state, playerId);
    bool threatens(Unit enemy, Position p) => canHit(enemy, p,
        stride: MovementRules.observedStride(state, playerId, enemy, visibleRivals: visible), state: state);
    final near = <Unit>{};
    for (final u in moving) {
      if (!u.canAct) continue;
      final mine = u.isCombatUnit
          ? reachOf(u, stride: MovementRules.strideOf(state, u))
          : AutoHarvestService.dangerRadius;
      for (final e in enemies) {
        final d = e.position.manhattanDistance(u.position);
        if (d <= mine || threatens(e, u.position)) near.add(e);
      }
    }
    if (near.isNotEmpty) {
      return MarchTurn(const [], state, gone: gone, arrived: arrived, stop: _stop(state, name, near, moving));
    }

    final lead = pacer(moving, state: state);
    if (lead == null) return MarchTurn(const [], state, gone: gone, arrived: arrived);
    // Never end a step where an enemy could strike next turn (the
    // destination excepted: the player chose it).
    final danger = enemies.isEmpty ? null : (Position p) => p != goal && enemies.any((e) => threatens(e, p));
    final local = AutoTravelService.waypointFor(state, lead, goal, routes) ?? goal;
    // A march never goes covert (its moves are plain ones).
    final kept = MovementRules.continuesCovertly(state, lead)
        ? null
        : AutoTravelService.plannedRoute(state, lead, goal, routes ?? TravelRoutes())?.tiles;
    final step = AutoTravelService.stepAlong(MapScan(state, danger: danger), lead, local, kept);
    if (step == null || step == lead.position) {
      if (danger != null) {
        final route = kept ?? PathFinder.path(state, lead, local);
        if (route != null && route.isNotEmpty) {
          final blocking = {
            for (final e in enemies)
              if (threatens(e, route.first)) e,
          };
          if (blocking.isNotEmpty) {
            return MarchTurn(const [], state, gone: gone, arrived: arrived, stop: _stop(state, name, blocking, moving));
          }
        }
      }
      return MarchTurn(const [], state,
          gone: gone,
          arrived: arrived,
          blocked: true,
          notice: AutoNotice(lead.id, AutoNoticeKind.blocked, tr('autoTravel:wayBlocked', args: {'name': name, 'at': at})));
    }

    // The pacer first, then the others to the tile it reached.
    final steps = <AutoStep>[];
    var s = state;
    final order = [lead, ...moving.where((u) => u.id != lead.id)];
    for (final m in order) {
      final u = GameState.unitById(s.units, m.id);
      if (u == null || !u.canAct || u.position == step) continue;
      final target = u.id == lead.id
          ? step
          : AutoTravelService.stepAlong(MapScan(s, danger: danger == null ? null : (p) => p != step && danger(p)), u, step,
              AutoTravelService.routeFor(s, u, step, covert: false));
      if (target == null || target == u.position) continue;
      final r = MovementRules.moveUnit(s, playerId, u.id, target);
      if (!r.ok) continue;
      steps.add(AutoStep(u.id, MoveUnit(playerId, u.id, target)));
      s = r.state;
    }
    final done = {
      for (final u in members)
        if (GameState.unitById(s.units, u.id)?.position == goal) u.id,
    };
    final all = done.length == members.length;
    return MarchTurn(steps, s,
        gone: gone,
        arrived: done,
        blocked: steps.isEmpty,
        notice: all ? AutoNotice(members.first.id, AutoNoticeKind.arrived, tr('autoTravel:arrived', args: {'name': name, 'at': at})) : null);
  }

  static MarchStop _stop(GameState state, String name, Set<Unit> near, List<Unit> moving) {
    // The enemy stack closest to the group, counted by kind.
    Unit? closest;
    var best = 1 << 30;
    for (final e in near) {
      for (final u in moving) {
        final d = e.position.manhattanDistance(u.position);
        if (d < best || d == best && closest != null && e.id.compareTo(closest.id) < 0) {
          best = d;
          closest = e;
        }
      }
    }
    final at = closest!.position;
    final there = [
      for (final e in state.units)
        if (e.position == at && e.ownerID == closest.ownerID) e,
    ];
    final others = near.where((e) => e.position != at).length;
    final reason = tr('march:came', args: {'name': armyName(there, state), 'at': tileText(at)}) +
        (others > 0 ? tr('march:andMore', args: {'count': others}) : '');
    return MarchStop({for (final e in near) e.id}, at, tr('march:stopped', args: {'name': name, 'reason': reason}), reason);
  }
}
