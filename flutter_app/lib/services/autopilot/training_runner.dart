import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_service.dart';
import 'savings.dart';
import 'training_settings.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';

/// One planned training step of the next round, for the preview and the run.
class TrainStep {
  final String cityId;
  final TrainLine line;
  final String buildingId;
  final Map<ResourceType, int> cost;
  const TrainStep(this.cityId, this.line, this.buildingId, this.cost);
}

/// The training queue of every city (app only): at the start of the player's
/// turn each city trains the units of its lines, in the order of its list,
/// as far as the store allows. It gives ordinary [TrainUnit] commands. A
/// line that cannot be paid makes the later lines of that city wait (the
/// queue saves up for it). No stock targets: a line says how many to train.
class TrainingRunner extends ChangeNotifier {
  TrainingRunner({required this.read, required this.dispatch, void Function(void Function())? schedule})
      : _schedule = schedule ?? scheduleMicrotask;

  final GameState Function() read;
  final ActionResult Function(GameCommand command) dispatch;
  void Function(List<AutoNotice> notices)? onNotices;
  final void Function(void Function()) _schedule;

  bool _enabled = false;
  bool get enabled => _enabled;

  final Map<String, List<TrainLine>> _lines = {};
  final Map<String, TrainRule> _rules = {};
  int _nextId = 1;

  /// "Stop all" of the hub.
  bool paused = false;

  /// What saving areas above keep from the training (set by the hub).
  Map<ResourceType, int> Function(GameState state, String me)? held;

  /// The autopilot conductor starts the turn (see the hub's money order).
  bool deferTurn = false;

  void startTurn(String playerId) {
    if (_enabled) _run(playerId);
  }

  final Set<(int, String)> _done = {};
  bool _running = false;
  List<String> last = const [];

  List<TrainLine> linesOf(String cityId) => List.unmodifiable(_lines[cityId] ?? const []);
  TrainRule ruleOf(String cityId) => _rules[cityId] ?? const TrainRule();
  int get lineCount => _lines.values.fold(0, (n, l) => n + l.length);

  // ---- the player's edits ---------------------------------------------------------

  TrainLine add(String cityId, UnitType type, int count, {bool everyRound = false, int? untilCities}) {
    final line = TrainLine(_nextId++, type, count, everyRound: everyRound, untilCities: untilCities);
    (_lines[cityId] ??= []).add(line);
    _changed();
    return line;
  }

  void remove(String cityId, int lineId) {
    final list = _lines[cityId];
    if (list == null) return;
    list.removeWhere((l) => l.id == lineId);
    if (list.isEmpty) _lines.remove(cityId);
    _changed();
  }

  void move(String cityId, int lineId, int by) {
    final list = _lines[cityId];
    if (list == null) return;
    final i = list.indexWhere((l) => l.id == lineId);
    if (i < 0) return;
    final to = (i + by).clamp(0, list.length - 1);
    if (to == i) return;
    list.insert(to, list.removeAt(i));
    _changed();
  }

  void setRule(String cityId, TrainRule rule) {
    if (ruleOf(cityId) == rule) return;
    _rules[cityId] = rule;
    _changed();
  }

  void setEnabled(bool on) {
    if (on == _enabled) return;
    _enabled = on;
    _changed();
    if (!on) return;
    final state = read();
    _done.add((state.turn, state.currentPlayerId));
    _run(state.currentPlayerId);
  }

  void clearAll() {
    _done.clear();
    last = const [];
    if (!_enabled && _lines.isEmpty && _rules.isEmpty) return;
    _enabled = false;
    _lines.clear();
    _rules.clear();
    _nextId = 1;
    _changed();
  }

  // ---- saving -----------------------------------------------------------------------

  Map<String, dynamic>? toJson() {
    if (!_enabled && _lines.isEmpty && _rules.isEmpty) return null;
    return {
      'enabled': _enabled,
      'next': _nextId,
      'lines': {for (final e in _lines.entries) e.key: [for (final l in e.value) l.toJson()]},
      'rules': {for (final e in _rules.entries) e.key: e.value.toJson()},
    };
  }

  void restore(Object? json) {
    _done.clear();
    _lines.clear();
    _rules.clear();
    _enabled = false;
    _nextId = 1;
    if (json is Map) {
      _enabled = json['enabled'] == true;
      final next = json['next'];
      if (next is int) _nextId = next;
      final lines = json['lines'];
      if (lines is Map) {
        for (final e in lines.entries) {
          if (e.key is! String || e.value is! List) continue;
          final list = [for (final l in e.value as List) TrainLine.fromJson(l)].whereType<TrainLine>().toList();
          if (list.isEmpty) continue;
          _lines[e.key as String] = list;
          for (final l in list) {
            if (l.id >= _nextId) _nextId = l.id + 1;
          }
        }
      }
      final rules = json['rules'];
      if (rules is Map) {
        for (final e in rules.entries) {
          if (e.key is String) _rules[e.key as String] = TrainRule.fromJson(e.value);
        }
      }
    }
    _changed();
  }

  // ---- planning (pure) -----------------------------------------------------------------

  /// The building of [cityId] that trains [type] now (the first by id, the dearer city centre last), or null.
  static Building? trainerFor(GameState state, String me, String cityId, UnitType type) {
    final area = CityArea.of(state);
    final candidates = [
      for (final b in state.buildings)
        if (b.ownerID == me && b is UnitTrainer && area.cityAt(b.position)?.id == cityId && (b as UnitTrainer).canTrainUnit(type)) b,
    ]..sort((a, b) {
        final city = (a is CityCenter ? 1 : 0) - (b is CityCenter ? 1 : 0);
        return city != 0 ? city : a.id.compareTo(b.id);
      });
    return candidates.firstOrNull;
  }

  /// The units the city can be asked to train now (a trainer there, researched),
  /// each with the building that trains it.
  static List<(UnitType, Building)> trainable(GameState state, String me, String cityId) {
    final area = CityArea.of(state);
    final seen = <UnitType>{};
    final out = <(UnitType, Building)>[];
    final buildings = [
      for (final b in state.buildings)
        if (b.ownerID == me && b is UnitTrainer && area.cityAt(b.position)?.id == cityId) b,
    ]..sort((a, b) => a.id.compareTo(b.id));
    for (final b in buildings) {
      for (final t in (b as UnitTrainer).trainableUnits) {
        if (!UnitUpgradeRules.offeredIn(state, me, b as UnitTrainer, t)) continue;
        if (seen.contains(t) || !ResearchRules.canTrainAt(state, me, b as UnitTrainer, t)) continue;
        seen.add(t);
        out.add((t, trainerFor(state, me, cityId, t)!));
      }
    }
    return out;
  }

  /// The next unit the queues ask for, for saving up.
  SavingTarget? savingTarget(GameState state, String me) {
    if (!_enabled) return null;
    final atWar = _atWar(state, me);
    final cities = _cities(state, me);
    for (final cityId in _lines.keys.toList()..sort()) {
      if (ruleOf(cityId).when == TrainWhen.atWar && !atWar) continue;
      for (final line in _lines[cityId]!) {
        if (line.count <= 0 || (line.untilCities != null && cities >= line.untilCities!)) continue;
        final trainer = trainerFor(state, me, cityId, line.type);
        if (trainer == null || !ResearchRules.canTrainAt(state, me, trainer as UnitTrainer, line.type) || !_hasRoom(state, me, trainer, line.type)) {
          continue;
        }
        return SavingTarget(
            tr('savings:inCity', args: {'name': line.type.nameIn(null), 'city': CityArea.of(state).nameOf(cityId)}),
            ResearchRules.trainingCost(state, me, trainer as UnitTrainer, line.type),
            reserve: ruleOf(cityId).reserve);
      }
    }
    return null;
  }

  /// Whether the unit could be trained if it were paid for: the other things the engine refuses (without trying it, which
  /// would draw an id).
  static bool _hasRoom(GameState state, String me, Building trainer, UnitType type) {
    final spec = UnitSpecs.of(type);
    if (spec.nuclearBlast && !ResearchRules.hasLandmark(state, me, BuildingType.manhattanProject)) return false;
    if (trainer is MissileSilo && !TrainingRules.hasMissileCapacity(state, me)) return false;
    return spec.domain != UnitDomain.water || NavalRules.spawnTile(state, trainer.position, me) != null;
  }

  static bool _atWar(GameState state, String me) =>
      state.activePlayerIds.any((p) => p != me && state.diplomacy.status(me, p) == DiplomaticStatus.war);

  static int _cities(GameState state, String me) =>
      state.buildings.where((b) => b.ownerID == me && b.type == BuildingType.cityCenter).length;

  /// What the next round would train: the steps in order, as far as the store
  /// (less the reserve) pays. The run and the window's preview use it.
  List<TrainStep> plan(GameState state, String me) {
    final stock = state.getPlayerResources(me);
    final atWar = _atWar(state, me);
    final cities = _cities(state, me);
    final kept = held?.call(state, me) ?? const <ResourceType, int>{};
    final steps = <TrainStep>[];
    final budget = <ResourceType, int>{};
    final ids = _lines.keys.toList()..sort();
    // The reserve of each city is its own share of the store at the start.
    for (final cityId in ids) {
      final rule = ruleOf(cityId);
      if (rule.when == TrainWhen.atWar && !atWar) continue;
      for (final t in ResourceType.values) {
        budget[t] = stock.getAmount(t) - (stock.getAmount(t) * rule.reserve / 100).floor() - (kept[t] ?? 0);
      }
      // Take away what earlier cities' steps already use.
      for (final s in steps) {
        for (final e in s.cost.entries) {
          budget[e.key] = (budget[e.key] ?? 0) - e.value;
        }
      }
      for (final line in _lines[cityId]!) {
        if (line.untilCities != null && cities >= line.untilCities!) continue;
        final trainer = trainerFor(state, me, cityId, line.type);
        if (trainer == null || !ResearchRules.canTrainAt(state, me, trainer as UnitTrainer, line.type)) continue;
        final cost = ResearchRules.trainingCost(state, me, trainer as UnitTrainer, line.type);
        var blocked = false;
        for (var i = 0; i < line.count; i++) {
          if (cost.entries.any((e) => (budget[e.key] ?? 0) < e.value)) {
            blocked = true;
            break;
          }
          for (final e in cost.entries) {
            budget[e.key] = (budget[e.key] ?? 0) - e.value;
          }
          steps.add(TrainStep(cityId, line, trainer.id, cost));
        }
        if (blocked) break; // the queue saves up for this line
      }
    }
    return steps;
  }

  // ---- the turn -----------------------------------------------------------------------------

  void observe(GameState? before, GameState next) {
    if (before == null || _running || deferTurn || !_enabled) return;
    final player = next.currentPlayerId;
    final newTurn = next.turn != before.turn || player != before.currentPlayerId;
    if (newTurn && next.isHumanPlayer(player) && !next.isGameOver) {
      if (_done.add((next.turn, player))) _schedule(() => _run(player));
    }
  }

  void _run(String playerId) {
    if (_running || paused || !_enabled) return;
    final start = read();
    if (start.currentPlayerId != playerId || !start.isHumanPlayer(playerId) || start.isGameOver) return;
    _running = true;
    final trained = <UnitType, int>{};
    try {
      final steps = plan(start, playerId);
      final done = <int, int>{};
      for (final s in steps) {
        if (dispatch(TrainUnit(playerId, s.buildingId, s.line.type)).ok) {
          trained[s.line.type] = (trained[s.line.type] ?? 0) + 1;
          done[s.line.id] = (done[s.line.id] ?? 0) + 1;
        }
      }
      // Lines that do not repeat count down and go when finished.
      for (final id in _lines.keys.toList()) {
        final list = _lines[id]!;
        for (var i = list.length - 1; i >= 0; i--) {
          final l = list[i];
          final n = done[l.id] ?? 0;
          if (n == 0 || l.everyRound) continue;
          if (l.count - n <= 0) {
            list.removeAt(i);
          } else {
            list[i] = l.copyWith(count: l.count - n);
          }
        }
        if (list.isEmpty) _lines.remove(id);
      }
    } finally {
      _running = false;
    }
    last = [
      for (final e in trained.entries)
        tr('trainingRunner:line',
            args: {'count': e.value, 'name': e.key.nameIn(null)})
    ];
    _changed();
    if (last.isNotEmpty) {
      onNotices?.call([AutoNotice('', AutoNoticeKind.training, tr('trainingRunner:notice', args: {'parts': last.join(', ')}))]);
    }
  }

  void _changed() => notifyListeners();
}
