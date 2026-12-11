import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import 'auto_harvest_service.dart';
import 'auto_order.dart';
import 'auto_travel_service.dart';

/// Keeps the human player's auto-harvest orders and carries them out.
///
/// The orders are carried out with the ordinary commands ([MoveUnit],
/// [Harvest]) through [dispatch], the same path the buttons use, so the rules,
/// costs, events and the recording see exactly what a click would give. Only
/// units of the current player are touched, and only when that player is
/// human: AI players are never affected.
class AutoHarvestRunner extends ChangeNotifier {
  AutoHarvestRunner({
    required this.read,
    required this.dispatch,
    this.seen,
    void Function(void Function())? schedule,
    this.maxUnitsPerTurn = AutoHarvestService.maxUnitsPerTurn,
  }) : _schedule = schedule ?? scheduleMicrotask;

  /// At most this many units that can still act are planned for in one turn
  /// (see [AutoHarvestService.maxUnitsPerTurn]).
  final int maxUnitsPerTurn;

  /// The current game state.
  final GameState Function() read;

  /// Gives a command to the game (the game controller's dispatch).
  final ActionResult Function(GameCommand command) dispatch;

  /// Tiles the player has seen (null: all): only those are walked to.
  bool Function(Position)? seen;

  /// Messages for the player (set by the screen).
  void Function(List<AutoNotice> notices)? onNotices;

  final void Function(void Function()) _schedule;

  final Map<String, AutoOrder> _orders = {};

  /// The orders, by unit id (read only).
  Map<String, AutoOrder> get orders => Map.unmodifiable(_orders);

  AutoOrder? orderOf(String unitId) => _orders[unitId];
  bool hasOrder(String unitId) => _orders.containsKey(unitId);

  /// True while the runner gives its own commands.
  bool _running = false;

  /// The states the runner's own commands produced (not the player's doing).
  final Set<GameState> _own = Set.identity();

  /// The (turn, player) pairs the orders were already carried out for.
  final Set<(int, String)> _done = {};

  /// Switches the order of [unitId] on (harvesting [resource]) and lets the
  /// unit start at once with the actions it still has. Only for a unit of the
  /// current, human player that can harvest [resource]. False if refused.
  bool setOrder(String unitId, ResourceType resource) {
    final state = read();
    final unit = GameState.unitById(state.units, unitId);
    if (unit == null ||
        unit.ownerID != state.currentPlayerId ||
        !state.isHumanPlayer(unit.ownerID) ||
        !AutoHarvestService.resourcesOf(unit).contains(resource)) {
      return false;
    }
    _orders[unitId] = AutoOrder(resource);
    notifyListeners();
    _runUnits(state.currentPlayerId, only: unitId);
    return true;
  }

  /// Sends [unitId] to [destination]: it walks there by itself over as many
  /// turns as it takes, starting at once with the actions it still has, and
  /// builds [build] there on arrival if one is given. Any other order of the
  /// unit is replaced. Returns why it was refused, or null.
  TravelRefusal? setTravel(String unitId, Position destination, {BuildingType? build}) {
    final state = read();
    final unit = GameState.unitById(state.units, unitId);
    if (unit == null) return TravelRefusal.notYours;
    final refused = AutoTravelService.check(state, unit, destination);
    if (refused != null) return refused;
    _orders[unitId] = AutoOrder.travel(destination, build: build);
    _waiting.remove(unitId);
    _stuck.remove(unitId);
    _routes.forget(unitId);
    notifyListeners();
    _runUnits(state.currentPlayerId, only: unitId);
    return null;
  }

  /// Turns in a row a travelling unit got no closer to its destination.
  final Map<String, int> _stuck = {};

  /// The long routes of travelling units (see [AutoTravelService]).
  final TravelRoutes _routes = TravelRoutes();

  /// Where the next round of orders starts: after this unit id (null: from
  /// the first). Set when a round was cut at [maxUnitsPerTurn].
  String? _resumeAfter;

  /// Units waiting at their destination for the resources to build: the
  /// player is told once, not every turn.
  final Set<String> _waiting = {};

  /// Switches the order of [unitId] off.
  void clearOrder(String unitId) {
    _routes.forget(unitId);
    _waiting.remove(unitId);
    if (_orders.remove(unitId) != null) notifyListeners();
  }

  /// Turns until a travelling unit arrives, as the chip, the message and the
  /// numbered stops on the map give them: from its planned route ([travelRoute]).
  /// Null: no travel order or no route found.
  int? travelTurns(GameState state, Unit unit) => travelRoute(state, unit)?.turns;

  /// The way a travelling unit is expected to walk from where it stands to
  /// its destination (null: no travel order, or no route found). Uses the
  /// route the unit follows, worked out once and kept.
  TravelRoute? travelRoute(GameState state, Unit unit) {
    final goal = _orders[unit.id]?.destination;
    if (goal == null) return null;
    return AutoTravelService.plannedRoute(state, unit, goal, _routes);
  }

  /// Forgets all orders (a new game).
  void clearAll() {
    _done.clear();
    _own.clear();
    _stuck.clear();
    _routes.clear();
    _waiting.clear();
    _resumeAfter = null;
    if (_orders.isEmpty) return;
    _orders.clear();
    notifyListeners();
  }

  /// Takes over [orders] (a loaded game): orders of units that are not in
  /// [state], or not of a human player, are left out.
  void restore(Map<String, AutoOrder> orders, GameState state) {
    _orders.clear();
    _done.clear();
    _own.clear();
    _stuck.clear();
    _routes.clear();
    _waiting.clear();
    _resumeAfter = null;
    final ids = orders.keys.toList()..sort();
    for (final id in ids) {
      final unit = GameState.unitById(state.units, id);
      final order = orders[id]!;
      if (unit == null || !state.isHumanPlayer(unit.ownerID)) continue;
      if (order.isTravel) {
        if (unit.isAir || !AutoTravelService.canStandOn(state, unit, order.destination!)) continue;
      } else if (!AutoHarvestService.resourcesOf(unit).contains(order.resource)) {
        continue;
      }
      _orders[id] = order;
    }
    notifyListeners();
  }

  /// To be called on every change of the game state. Removes the orders of
  /// units that are gone or changed hands, removes the order of a unit the
  /// player moved or commanded by hand, and carries out the orders when a new
  /// turn of a human player begins.
  void observe(GameState? before, GameState next) {
    if (before == null) return;
    final own = _running || _own.contains(next);
    if (_orders.isNotEmpty) {
      final notices = <AutoNotice>[];
      final ids = _orders.keys.toList()..sort();
      for (final id in ids) {
        final was = GameState.unitById(before.units, id);
        final now = GameState.unitById(next.units, id);
        final name = (was ?? now)?.spec.name ?? 'Unit';
        if (now == null) {
          _orders.remove(id);
          if (was != null) {
            notices.add(AutoNotice(id, AutoNoticeKind.removed, '$name lost: auto-harvest removed'));
          }
        } else if (was != null && now.ownerID != was.ownerID) {
          _orders.remove(id);
          notices.add(AutoNotice(id, AutoNoticeKind.removed, '$name captured: auto-harvest removed'));
        } else if (!next.isHumanPlayer(now.ownerID)) {
          _orders.remove(id);
        } else if (!own &&
            was != null &&
            next.turn == before.turn &&
            (now.position != was.position || now.actionsLeft < was.actionsLeft)) {
          // Manual control wins.
          final build = _orders.remove(id)?.build;
          _waiting.remove(id);
          notices.add(AutoNotice(
              id,
              AutoNoticeKind.cancelled,
              build == null
                  ? '$name: auto-harvest off (commanded by hand)'
                  : '$name: build order cancelled (commanded by hand)'));
        }
      }
      if (notices.isNotEmpty) {
        notifyListeners();
        onNotices?.call(notices);
      }
    }
    if (own) return;
    // A new turn of a human player: the units have their actions back.
    final player = next.currentPlayerId;
    final newTurn = next.turn != before.turn || player != before.currentPlayerId;
    if (newTurn && _orders.isNotEmpty && next.isHumanPlayer(player) && !next.isGameOver) {
      final key = (next.turn, player);
      if (_done.add(key)) _schedule(() => _runUnits(player));
    }
  }

  /// Carries out the orders of [playerId] now (normally done by [observe] at
  /// the start of a turn).
  void runTurn() {
    final state = read();
    _done.add((state.turn, state.currentPlayerId));
    _runUnits(state.currentPlayerId);
  }

  void _runUnits(String playerId, {String? only}) {
    if (_running) return;
    final start = read();
    // The player's turn only, and never for an AI player.
    if (start.currentPlayerId != playerId || !start.isHumanPlayer(playerId) || start.isGameOver) return;
    _running = true;
    _own.clear();
    final notices = <AutoNotice>[];
    var changed = false;
    try {
      // In the order of their ids, starting after the unit the last round
      // stopped at: with more orders than one turn plans for, every unit
      // gets its turn (not always the same first ones).
      final all = <String>{
        for (final u in start.units)
          if (u.ownerID == playerId && _orders.containsKey(u.id) && (only == null || u.id == only)) u.id,
      }.toList()
        ..sort();
      final after = only == null ? _resumeAfter : null;
      final from = after == null ? 0 : all.indexWhere((id) => id.compareTo(after) > 0);
      final ids = from <= 0 ? all : [...all.sublist(from), ...all.sublist(0, from)];
      var count = 0;
      String? last;
      var cut = false;
      for (final id in ids) {
        final order = _orders[id];
        if (order == null) continue;
        final before = read();
        // Only units that can still act cost a search; the others are only
        // checked (arrived, gone).
        if (GameState.unitById(before.units, id)?.canAct ?? false) {
          if (count >= maxUnitsPerTurn) {
            cut = true;
            break;
          }
          count++;
        }
        last = id;
        final plan = order.isTravel
            ? AutoTravelService.planUnit(before, playerId, id, order, routes: _routes)
            : AutoHarvestService.planUnit(before, playerId, id, order, seen: seen);
        for (final n in plan.notices) {
          // Waiting for resources is told once.
          if (n.kind == AutoNoticeKind.waitingToBuild && !_waiting.add(n.unitId)) continue;
          notices.add(n);
        }
        if (plan.dropped.isNotEmpty) {
          _orders.removeWhere((k, _) => plan.dropped.contains(k));
          for (final k in plan.dropped) {
            _stuck.remove(k);
            _routes.forget(k);
            _waiting.remove(k);
          }
          changed = true;
        }
        for (final step in plan.steps) {
          final result = dispatch(step.command);
          if (!result.ok) break; // the game said no: drop the rest of this unit's steps, keep the order
          _own.add(result.state);
        }
        if (order.isTravel && _orders.containsKey(id) && only == null) {
          if (plan.notices.any((n) => n.kind == AutoNoticeKind.blocked)) {
            final turns = (_stuck[id] ?? 0) + 1;
            _stuck[id] = turns;
            if (turns >= AutoTravelService.maxStuckTurns) {
              _orders.remove(id);
              _stuck.remove(id);
              changed = true;
              final name = GameState.unitById(read().units, id)?.spec.name ?? 'Unit';
              notices.add(AutoNotice(id, AutoNoticeKind.removed, '$name cannot get any closer: travel order given up'));
            }
          } else {
            _stuck.remove(id);
          }
        }
      }
      if (only == null) _resumeAfter = cut ? last : null;
    } finally {
      _running = false;
    }
    if (changed) notifyListeners();
    if (notices.isNotEmpty) onNotices?.call(notices);
  }
}
