import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../auto_harvest/auto_harvest_provider.dart';
import '../auto_harvest/auto_harvest_save.dart';
import '../autopilot/hub_provider.dart';
import '../autopilot/mode_provider.dart';
import 'blueprint.dart';
import 'blueprint_rules.dart';

/// A line for the player about a blueprint.
class BlueprintNotice {
  final String unitId;
  final String text;

  /// True for news that something stopped (shown more strongly).
  final bool warning;

  const BlueprintNotice(this.unitId, this.text, {this.warning = false});
}

/// Keeps the human players' blueprints and carries them out at the start of
/// each of their turns, with the ordinary commands through [dispatch], the
/// same path the buttons use. A blueprint is the player's own order: it runs in
/// every control mode but "Full", and "Stop all" holds it.
class BlueprintRunner extends ChangeNotifier {
  BlueprintRunner({
    required this.read,
    required this.dispatch,
    bool Function()? stopped,
    bool Function()? handedOver,
    bool Function(String unitId)? hasOrder,
    void Function(void Function())? schedule,
  })  : stopped = stopped ?? (() => false),
        handedOver = handedOver ?? (() => false),
        hasOrder = hasOrder ?? ((_) => false),
        _schedule = schedule ?? scheduleMicrotask;

  final GameState Function() read;
  final ActionResult Function(GameCommand command) dispatch;

  /// "Stop all" of the autopilot.
  final bool Function() stopped;

  /// The computer player plays the player's side (mode "Full").
  final bool Function() handedOver;

  /// The unit is on its way on another order ("Send to…"): its blueprint waits.
  final bool Function(String unitId) hasOrder;

  final void Function(void Function()) _schedule;

  /// Messages for the player (set by the screen).
  void Function(List<BlueprintNotice> notices)? onNotices;

  final Map<String, Blueprint> _plans = {};
  final List<OrphanBlueprint> _orphans = [];
  final Map<String, int> _numbers = {};
  int _nextStep = 1;

  /// Steps the architect found no way to in the last turn, by unit.
  final Map<String, Set<int>> _noWay = {};

  /// Which game these blueprints belong to (`gameGenerationProvider`).
  int? generation;

  /// Raised when the blueprints are replaced: a turn scheduled before is void.
  int _epoch = 0;

  /// Called when an architect gets a blueprint (the autopilot's order for him ends).
  void Function(String unitId)? onTaken;

  /// Called before the blueprints are saved (what is being drawn goes into them).
  void Function()? beforeSave;

  /// A game enters (a start, a load): its blueprints replace the ones before. The
  /// same game seen again keeps them.
  void enterGame(int game, Object? saved) {
    if (game == generation) return;
    restore(saved);
    generation = game;
  }

  /// The architect whose blueprint is being drawn: it is not carried out meanwhile.
  String? editing;

  bool _running = false;
  final Set<GameState> _own = Set.identity();
  final Set<(int, String)> _done = {};

  Map<String, Blueprint> get plans => Map.unmodifiable(_plans);
  Blueprint? planOf(String unitId) => _plans[unitId];
  List<BuildStep> stepsOf(String unitId) => List.unmodifiable(_plans[unitId]?.steps ?? const []);
  List<OrphanBlueprint> orphansOf(String owner) => [for (final o in _orphans) if (o.owner == owner) o];
  Set<int> noWayOf(String unitId) => _noWay[unitId] ?? const {};

  /// Architects with a blueprint: the autopilot leaves them alone.
  bool has(String unitId) => _plans[unitId]?.steps.isNotEmpty ?? false;

  /// The tiles blueprints of [owner] have taken, with what goes there.
  List<(BuildingType, Position)> reservedSites(String owner) => [
        for (final p in _plans.values)
          if (p.owner == owner)
            for (final s in p.steps)
              for (final t in s.tiles) (s.type, t),
        for (final o in _orphans)
          if (o.owner == owner)
            for (final s in o.steps)
              for (final t in s.tiles) (s.type, t),
      ];

  /// The number the player knows the architect [unit] by.
  int numberOf(Unit unit) => _numbers[unit.id] ??= _freeNumber(read(), unit.ownerID);

  int _freeNumber(GameState state, String owner) {
    final used = {
      for (final u in state.units)
        if (u.ownerID == owner && u.type == UnitType.architect && _numbers[u.id] != null) _numbers[u.id]!,
      for (final o in _orphans)
        if (o.owner == owner) o.number,
    };
    var n = 1;
    while (used.contains(n)) {
      n++;
    }
    return n;
  }

  // ---- the player's edits ---------------------------------------------------

  int newStepId() => _nextStep++;

  /// Sets the steps of [unitId] (empty: no blueprint). Nothing is built by this.
  void setSteps(String unitId, List<BuildStep> steps) {
    final state = read();
    final unit = GameState.unitById(state.units, unitId);
    if (unit == null || unit.type != UnitType.architect) return;
    if (steps.isEmpty) {
      _plans.remove(unitId);
      _noWay.remove(unitId);
    } else {
      numberOf(unit);
      _plans[unitId] = (_plans[unitId] ?? Blueprint(unitId: unitId, owner: unit.ownerID)).copyWith(steps: List.of(steps));
      // While it is drawn nothing is ended yet: "X" leaves every other order as it was.
      if (editing != unitId) onTaken?.call(unitId);
    }
    notifyListeners();
  }

  /// The drawn blueprint of [unitId] is kept: the architect has this work now.
  void take(String unitId) {
    if (has(unitId)) onTaken?.call(unitId);
  }

  /// Adds a building or a row at the end. [first]: before everything else
  /// ("Send to… and build").
  BuildStep add(String unitId, BuildingType type, List<Position> tiles, {bool first = false}) {
    final step = BuildStep(newStepId(), type, List.of(tiles));
    final rest = [...stepsOf(unitId)];
    if (first) {
      rest.insert(0, step);
      // What is sent by hand goes on at once.
      final plan = _plans[unitId];
      if (plan != null && plan.paused) _plans[unitId] = plan.copyWith(paused: false);
    } else {
      rest.add(step);
    }
    setSteps(unitId, rest);
    return step;
  }

  void setPaused(String unitId, bool paused) {
    final plan = _plans[unitId];
    if (plan == null || plan.paused == paused) return;
    _plans[unitId] = plan.copyWith(paused: paused);
    notifyListeners();
    if (!paused) runNow(unitId);
  }

  void clear(String unitId) {
    _noWay.remove(unitId);
    if (_plans.remove(unitId) != null) notifyListeners();
  }

  /// Lets the architect begin at once with the actions left. [announce]: say
  /// that the architect starts (the player did not press "Start building").
  void runNow(String unitId, {bool announce = false}) => _run(read().currentPlayerId, only: unitId, announce: announce);

  // ---- orphaned blueprints ------------------------------------------------

  /// Gives an orphaned blueprint to [unitId], after what that architect has.
  void handOver(OrphanBlueprint orphan, String unitId) {
    final unit = GameState.unitById(read().units, unitId);
    if (unit == null || unit.type != UnitType.architect || unit.ownerID != orphan.owner) return;
    if (!_orphans.remove(orphan)) return;
    setSteps(unitId, [...stepsOf(unitId), ...orphan.steps]);
    runNow(unitId);
  }

  void keepForNext(OrphanBlueprint orphan) {
    final i = _orphans.indexOf(orphan);
    if (i < 0) return;
    _orphans[i] = orphan.keepForNext();
    notifyListeners();
  }

  void discard(OrphanBlueprint orphan) {
    if (_orphans.remove(orphan)) notifyListeners();
  }

  // ---- saving ---------------------------------------------------------------

  Map<String, dynamic>? saved() {
    beforeSave?.call();
    return toJson();
  }

  Map<String, dynamic>? toJson() => _plans.isEmpty && _orphans.isEmpty && _numbers.isEmpty
      ? null
      : {
          'next': _nextStep,
          'numbers': _numbers,
          'plans': [for (final id in _plans.keys.toList()..sort()) _plans[id]!.toJson()],
          'orphans': [for (final o in _orphans) o.toJson()],
        };

  void restore(Object? json) {
    _reset();
    if (json is Map) {
      final next = json['next'];
      if (next is int) _nextStep = next;
      final numbers = json['numbers'];
      if (numbers is Map) {
        for (final e in numbers.entries) {
          if (e.key is String && e.value is int) _numbers[e.key as String] = e.value as int;
        }
      }
      final plans = json['plans'];
      if (plans is List) {
        for (final p in plans.map(Blueprint.fromJson).whereType<Blueprint>()) {
          if (p.steps.isNotEmpty) _plans[p.unitId] = p;
        }
      }
      final orphans = json['orphans'];
      if (orphans is List) _orphans.addAll(orphans.map(OrphanBlueprint.fromJson).whereType<OrphanBlueprint>());
      for (final s in [for (final p in _plans.values) ...p.steps, for (final o in _orphans) ...o.steps]) {
        if (s.id >= _nextStep) _nextStep = s.id + 1;
      }
    }
    notifyListeners();
  }

  /// A new game starts without blueprints.
  void clearAll() {
    final had = toJson() != null;
    _reset();
    if (had) notifyListeners();
  }

  void _reset() {
    _plans.clear();
    _orphans.clear();
    _numbers.clear();
    _noWay.clear();
    _done.clear();
    _own.clear();
    _nextStep = 1;
    _epoch++;
    editing = null;
  }

  // ---- the turn -------------------------------------------------------------

  /// To be called on every change of the game state: sets aside the blueprints
  /// of architects that are gone, pauses one whose architect the player
  /// commanded by hand, drops steps that stand, and carries the blueprints out
  /// when a turn of a human player begins.
  void observe(GameState? before, GameState next) {
    if (before == null) return;
    final own = _running || _own.contains(next);
    final notices = <BlueprintNotice>[];
    var changed = false;
    for (final id in _plans.keys.toList()..sort()) {
      final plan = _plans[id]!;
      final was = GameState.unitById(before.units, id);
      final now = GameState.unitById(next.units, id);
      if (now == null || now.ownerID != plan.owner) {
        _plans.remove(id);
        _noWay.remove(id);
        final number = _numbers.remove(id) ?? _freeNumber(next, plan.owner);
        final open = [for (final s in plan.steps) if (!BlueprintRules.isDone(next, plan.owner, s)) s];
        if (open.isNotEmpty) {
          _orphans.add(OrphanBlueprint(number: number, owner: plan.owner, steps: open));
          if (plan.owner == next.currentPlayerId) {
            notices.add(BlueprintNotice(id, tr('blueprint:architectLost', args: {'n': number}), warning: true));
          }
        }
        changed = true;
        continue;
      }
      if (!own &&
          !handedOver() &&
          !hasOrder(id) &&
          editing != id &&
          was != null &&
          next.turn == before.turn &&
          next.currentPlayerId == before.currentPlayerId &&
          !plan.paused &&
          (now.position != was.position || now.actionsLeft < was.actionsLeft)) {
        // Commanding by hand wins: the blueprint waits until resumed.
        _plans[id] = plan.copyWith(paused: true);
        changed = true;
        notices.add(BlueprintNotice(id, tr('blueprint:pausedByHand', args: {'n': _numbers[id] ?? 1})));
      }
      final current = _plans[id]!;
      final open = [for (final s in current.steps) if (!BlueprintRules.isDone(next, current.owner, s)) s];
      // (A blueprint being carried out tidies itself up at the end of its run.)
      if (open.length != current.steps.length && editing != id && !_running) {
        changed = true;
        if (open.isEmpty) {
          _plans.remove(id);
          notices.add(BlueprintNotice(id, tr('blueprint:finished', args: {'n': _numbers[id] ?? 1})));
        } else {
          _plans[id] = current.copyWith(steps: open);
        }
      }
    }
    if (_takeUp(before, next, notices)) changed = true;
    if (changed) notifyListeners();
    if (notices.isNotEmpty) onNotices?.call(notices);
    if (own) return;
    final player = next.currentPlayerId;
    final newTurn = next.turn != before.turn || player != before.currentPlayerId;
    if (newTurn && _plans.isNotEmpty && next.isHumanPlayer(player) && !next.isGameOver) {
      final epoch = _epoch;
      if (_done.add((next.turn, player))) {
        _schedule(() {
          if (epoch == _epoch) _run(player);
        });
      }
    }
  }

  /// A newly trained architect takes up a blueprint kept for the next one.
  bool _takeUp(GameState before, GameState next, List<BlueprintNotice> notices) {
    if (_orphans.every((o) => !o.forNext)) return false;
    final known = {for (final u in before.units) u.id};
    var changed = false;
    for (final u in next.units) {
      if (u.type != UnitType.architect || known.contains(u.id) || _plans.containsKey(u.id)) continue;
      final o = _orphans.where((o) => o.forNext && o.owner == u.ownerID).firstOrNull;
      if (o == null) continue;
      _orphans.remove(o);
      final number = _numbers[u.id] = _freeNumber(next, u.ownerID);
      _plans[u.id] = Blueprint(unitId: u.id, owner: u.ownerID, steps: o.steps);
      onTaken?.call(u.id);
      notices.add(BlueprintNotice(u.id, tr('blueprint:takenUp', args: {'n': number})));
      changed = true;
    }
    return changed;
  }

  /// Carries out the blueprints now (normally done by [observe]).
  void runTurn() {
    final state = read();
    _done.add((state.turn, state.currentPlayerId));
    _run(state.currentPlayerId);
  }

  void _run(String playerId, {String? only, bool announce = false}) {
    if (_running || stopped() || handedOver()) return;
    final start = read();
    if (start.currentPlayerId != playerId || !start.isHumanPlayer(playerId) || start.isGameOver) return;
    _running = true;
    _own.clear();
    final notices = <BlueprintNotice>[];
    var changed = false;
    try {
      final ids = [for (final p in _plans.values) if (p.owner == playerId) p.unitId]
        ..sort((a, b) => (_numbers[a] ?? 0).compareTo(_numbers[b] ?? 0));
      for (final id in ids) {
        if (only != null && id != only) continue;
        final plan = _plans[id];
        if (plan == null || plan.paused || editing == id) continue;
        // (a game saved while drawing may still hold a trip the blueprint ends)
        onTaken?.call(id);
        if (hasOrder(id)) continue;
        if (GameState.unitById(read().units, id) == null || read().isEmbarked(id)) continue;
        final turn = BlueprintRules.turn(read(), playerId, id, plan.steps);
        if (announce && turn.commands.isNotEmpty) {
          notices.add(BlueprintNotice(id, tr('blueprint:starts', args: {'n': _numbers[id] ?? 1})));
        }
        for (final c in turn.commands) {
          final r = dispatch(c);
          if (!r.ok) break;
          _own.add(r.state);
          if (c is BuildWithUnit || c is BuildOnWater) {
            final type = c is BuildWithUnit ? c.buildingType : (c as BuildOnWater).buildingType;
            notices.add(BlueprintNotice(
                id, tr('blueprint:built', args: {'n': _numbers[id] ?? 1, 'name': type.nameIn(null)})));
          }
        }
        _noWay[id] = turn.noWay;
        changed = true;
        final after = read();
        final open = [for (final s in plan.steps) if (!BlueprintRules.isDone(after, playerId, s)) s];
        if (open.isEmpty) {
          _plans.remove(id);
          notices.add(BlueprintNotice(id, tr('blueprint:finished', args: {'n': _numbers[id] ?? 1})));
        } else if (_plans[id] != null) {
          _plans[id] = _plans[id]!.copyWith(steps: open);
        }
      }
    } finally {
      _running = false;
    }
    if (changed) notifyListeners();
    if (notices.isNotEmpty) onNotices?.call(notices);
  }

  /// What the next round of the running blueprints costs: kept from the
  /// autopilot's areas, so they do not spend it.
  Map<ResourceType, int> reserve(GameState state, String me) {
    final out = <ResourceType, int>{};
    if (stopped() || handedOver()) return out;
    for (final plan in _plans.values) {
      if (plan.owner != me || plan.paused || hasOrder(plan.unitId)) continue;
      final unit = GameState.unitById(state.units, plan.unitId);
      if (unit == null) continue;
      final step = BlueprintRules.current(state, me, unit, plan.steps, noWay: noWayOf(plan.unitId));
      if (step == null) continue;
      for (final e in BlueprintRules.nextCost(state, me, step).entries) {
        out[e.key] = (out[e.key] ?? 0) + e.value;
      }
    }
    return out;
  }
}

/// The human player's blueprints, carried out through the game controller.
final ChangeNotifierProvider<BlueprintRunner> blueprintProvider = ChangeNotifierProvider<BlueprintRunner>((ref) {
  final runner = BlueprintRunner(
    read: () => ref.read(gameStateProvider),
    dispatch: (command) => ref.read(gameControllerProvider).dispatch(command),
    stopped: () => ref.read(autopilotHubProvider).settings.paused,
    handedOver: () => ref.read(modeRunnerProvider).isFull,
    // A trip that ends removes its order before its last command: it still counts as a trip then.
    hasOrder: (id) => ref.read(autoHarvestProvider).hasOrder(id) || ref.read(autoHarvestProvider).isActing(id),
  );
  runner.onTaken = (id) {
    final harvest = ref.read(autoHarvestProvider);
    // The autopilot's trip would compete with the blueprint for the architect and the money; the player's own stays.
    if (harvest.orderOf(id)?.auto ?? false) harvest.dropOrder(id);
    // A new architect on the way to (or at) a rally point has work now.
    if (harvest.onRally(id)) harvest.endRally([id]);
  };
  AutoHarvestSave.areaToSave['blueprint'] = runner.saved;
  return runner;
});
