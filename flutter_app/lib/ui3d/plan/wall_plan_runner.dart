import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import 'wall_plan.dart';

/// A line for the player about a wall plan.
class PlanNotice {
  final String unitId;
  final String text;

  /// True for news that something stopped (shown more strongly).
  final bool warning;

  const PlanNotice(this.unitId, this.text, {this.warning = false});
}

/// Keeps the human player's wall plans and carries them out at the start of
/// each of the player's turns, with the ordinary commands ([MoveUnit],
/// [BuildWithUnit]) through [dispatch], the same path the buttons use. Only
/// units of the current, human player are touched.
class WallPlanRunner extends ChangeNotifier {
  WallPlanRunner({required this.read, required this.dispatch, void Function(void Function())? schedule})
      : _schedule = schedule ?? scheduleMicrotask;

  final GameState Function() read;
  final ActionResult Function(GameCommand command) dispatch;
  final void Function(void Function()) _schedule;

  /// Messages for the player (set by the screen).
  void Function(List<PlanNotice> notices)? onNotices;

  final Map<String, WallPlan> _plans = {};

  /// Why a plan waits, by unit id (cleared when it goes on).
  final Map<String, (PlanHold, Position?)> _holds = {};

  bool _running = false;
  final Set<GameState> _own = Set.identity();
  final Set<(int, String)> _done = {};

  Map<String, WallPlan> get plans => Map.unmodifiable(_plans);
  WallPlan? planOf(String unitId) => _plans[unitId];

  /// Why the plan of [unitId] waits, if it does.
  (PlanHold, Position?)? holdOf(String unitId) => _holds[unitId];

  /// Starts [plan] and lets the architect begin at once with the actions he
  /// still has. Only for an own architect of the current, human player.
  bool start(WallPlan plan) {
    final state = read();
    final unit = GameState.unitById(state.units, plan.unitId);
    if (unit == null ||
        unit.type != UnitType.architect ||
        unit.ownerID != state.currentPlayerId ||
        !state.isHumanPlayer(unit.ownerID) ||
        plan.tiles.isEmpty) {
      return false;
    }
    _plans[plan.unitId] = plan;
    _holds.remove(plan.unitId);
    notifyListeners();
    _run(state.currentPlayerId, only: plan.unitId);
    return true;
  }

  /// Pauses or resumes the plan of [unitId]; resuming goes on at once.
  void setPaused(String unitId, bool paused) {
    final plan = _plans[unitId];
    if (plan == null || plan.paused == paused) return;
    _plans[unitId] = plan.copyWith(paused: paused);
    if (paused) _holds.remove(unitId);
    notifyListeners();
    if (!paused) _run(read().currentPlayerId, only: unitId);
  }

  /// Drops the plan of [unitId].
  void stop(String unitId) {
    _holds.remove(unitId);
    if (_plans.remove(unitId) != null) notifyListeners();
  }

  /// Forgets every plan (a new or loaded game).
  void clearAll() {
    _done.clear();
    _own.clear();
    _holds.clear();
    if (_plans.isEmpty) return;
    _plans.clear();
    notifyListeners();
  }

  /// To be called on every change of the game state: drops plans of
  /// architects that are gone or changed hands, pauses a plan whose architect
  /// the player commanded by hand, and carries out the plans when a turn of a
  /// human player begins.
  void observe(GameState? before, GameState next) {
    if (before == null) return;
    final own = _running || _own.contains(next);
    if (_plans.isNotEmpty) {
      final notices = <PlanNotice>[];
      var changed = false;
      for (final id in _plans.keys.toList()..sort()) {
        final was = GameState.unitById(before.units, id);
        final now = GameState.unitById(next.units, id);
        if (now == null || now.ownerID != (was ?? now).ownerID || !next.isHumanPlayer(now.ownerID)) {
          _plans.remove(id);
          _holds.remove(id);
          changed = true;
          if (was != null) notices.add(PlanNotice(id, tr('wallPlanNotes:architectLost'), warning: true));
        } else if (!own &&
            was != null &&
            next.turn == before.turn &&
            !_plans[id]!.paused &&
            (now.position != was.position || now.actionsLeft < was.actionsLeft)) {
          // Commanding him by hand wins: the plan waits until resumed.
          _plans[id] = _plans[id]!.copyWith(paused: true);
          _holds.remove(id);
          changed = true;
          notices.add(PlanNotice(id, tr('wallPlanNotes:pausedByHand')));
        }
      }
      if (changed) notifyListeners();
      if (notices.isNotEmpty) onNotices?.call(notices);
    }
    if (own) return;
    final player = next.currentPlayerId;
    final newTurn = next.turn != before.turn || player != before.currentPlayerId;
    if (newTurn && _plans.isNotEmpty && next.isHumanPlayer(player) && !next.isGameOver) {
      if (_done.add((next.turn, player))) _schedule(() => _run(player));
    }
  }

  /// Carries out the plans now (normally done by [observe]).
  void runTurn() {
    final state = read();
    _done.add((state.turn, state.currentPlayerId));
    _run(state.currentPlayerId);
  }

  void _run(String playerId, {String? only}) {
    if (_running) return;
    final start = read();
    if (start.currentPlayerId != playerId || !start.isHumanPlayer(playerId) || start.isGameOver) return;
    _running = true;
    _own.clear();
    final notices = <PlanNotice>[];
    var changed = false;
    try {
      for (final id in _plans.keys.toList()..sort()) {
        if (only != null && id != only) continue;
        final plan = _plans[id];
        if (plan == null || plan.paused) continue;
        final unit = GameState.unitById(read().units, id);
        if (unit == null || unit.ownerID != playerId) continue;
        final turn = WallPlanner.planTurn(read(), playerId, plan);
        var ok = true;
        for (final c in turn.commands) {
          final r = dispatch(c);
          if (!r.ok) {
            ok = false;
            break;
          }
          _own.add(r.state);
        }
        final after = read();
        final left = WallPlanner.remaining(after, playerId, plan);
        if (left.isEmpty) {
          _plans.remove(id);
          _holds.remove(id);
          changed = true;
          notices.add(PlanNotice(
              id,
              plan.isDam
                  ? tr('wallPlanNotes:damFinished', args: {'total': plan.total})
                  : tr('wallPlanNotes:wallFinished', args: {'total': plan.total})));
          continue;
        }
        final next = plan.copyWith(built: plan.total - left.length);
        if (next.built != plan.built) changed = true;
        _plans[id] = next;
        final hold = ok ? turn.hold : PlanHold.noWay;
        final before = _holds[id]?.$1;
        if (hold == null) {
          if (_holds.remove(id) != null) changed = true;
        } else {
          _holds[id] = (hold, turn.holdAt);
          changed = true;
          // Say it once, when it starts to wait for this reason.
          if (before != hold) notices.add(PlanNotice(id, _holdText(hold, plan), warning: true));
        }
        if (turn.builtNow > 0) {
          notices.add(PlanNotice(
              id,
              plan.isDam
                  ? tr('wallPlanNotes:builtDam', args: {'built': next.built, 'total': next.total})
                  : tr('wallPlanNotes:builtWall', args: {'built': next.built, 'total': next.total})));
        }
      }
    } finally {
      _running = false;
    }
    if (changed) notifyListeners();
    if (notices.isNotEmpty) onNotices?.call(notices);
  }

  static String _holdText(PlanHold hold, WallPlan plan) {
    final dam = plan.isDam;
    return switch (hold) {
      PlanHold.resources => tr(dam ? 'wallPlanNotes:damWaitsResources' : 'wallPlanNotes:wallWaitsResources'),
      PlanHold.noWay => tr(dam ? 'wallPlanNotes:damWaitsNoWay' : 'wallPlanNotes:wallWaitsNoWay'),
      PlanHold.notResearched => tr(dam ? 'wallPlanNotes:damWaitsResearch' : 'wallPlanNotes:wallWaitsResearch'),
    };
  }
}

/// The human player's wall plans, carried out through the game controller.
final wallPlanProvider = ChangeNotifierProvider<WallPlanRunner>((ref) => WallPlanRunner(
      read: () => ref.read(gameStateProvider),
      dispatch: (command) => ref.read(gameControllerProvider).dispatch(command),
    ));

/// What a screen calls on every change of the game state: a new or loaded
/// game starts without plans; otherwise the runner looks at what changed.
void wallPlansOnGameChanged(WallPlanRunner runner, GameState? before, GameState next) {
  if (before == null ||
      next.turn < before.turn ||
      next.map.seed != before.map.seed ||
      next.playerManager.playerIds.length != before.playerManager.playerIds.length) {
    runner.clearAll();
    return;
  }
  runner.observe(before, next);
}
