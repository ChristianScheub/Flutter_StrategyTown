import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_service.dart';
import 'repair_settings.dart';
import '../../l10n/app_texts.dart';

/// Sets the self-repair of the player's buildings by itself (app only): every
/// building in the chosen scope gets the ordinary [SetAutoRepair] command, at
/// the start of the turn and whenever a new building stands. The game repairs
/// them at the end of the round as for a building set by hand, so the autopilot
/// spends nothing itself and keeps no reserve; the cost is the rule's.
/// Switching it off leaves the buildings as they are.
class RepairRunner extends ChangeNotifier {
  RepairRunner({required this.read, required this.dispatch, void Function(void Function())? schedule})
      : _schedule = schedule ?? scheduleMicrotask;

  final GameState Function() read;
  final ActionResult Function(GameCommand command) dispatch;
  void Function(List<AutoNotice> notices)? onNotices;
  final void Function(void Function()) _schedule;

  RepairSettings _settings = RepairSettings.off;
  RepairSettings get settings => _settings;

  /// "Stop all" of the hub.
  bool paused = false;

  /// The conductor starts the turn (see the hub's order).
  bool deferTurn = false;

  List<String> last = const [];
  bool _running = false;

  /// Buildings whose self-repair the player switched off by hand: the player's
  /// choice wins, the autopilot leaves them off.
  final Set<String> _manualOff = {};
  Set<String> get manualOff => Set.unmodifiable(_manualOff);

  void startTurn(String playerId) {
    if (_settings.enabled) _apply(playerId, quiet: false);
  }

  void update(RepairSettings next) {
    if (next == _settings) return;
    _settings = next;
    notifyListeners();
    if (next.enabled) _apply(read().currentPlayerId, quiet: false);
  }

  void clearAll() {
    _manualOff.clear();
    last = const [];
    if (_settings == RepairSettings.off) return;
    _settings = RepairSettings.off;
    notifyListeners();
  }

  void restore(RepairSettings settings) {
    _settings = settings;
    notifyListeners();
  }

  Map<String, dynamic>? toJson() => _settings == RepairSettings.off && _manualOff.isEmpty
      ? null
      : {..._settings.toJson(), if (_manualOff.isNotEmpty) 'manualOff': _manualOff.toList()..sort()};

  void restoreOff(Object? json) {
    _manualOff.clear();
    if (json is Map && json['manualOff'] is List) _manualOff.addAll((json['manualOff'] as List).whereType<String>());
  }

  /// How many of the player's buildings in scope repair themselves now, and how many are in scope.
  (int, int) counts(GameState state, String me) {
    var on = 0, all = 0;
    for (final b in state.buildings) {
      if (b.ownerID != me || !_settings.scope.covers(b.type)) continue;
      all++;
      if (state.autoRepair.contains(b.id)) on++;
    }
    return (on, all);
  }

  /// Buildings that appear during the turn are set at once.
  void observe(GameState? before, GameState next) {
    if (before == null || _running) return;
    // The player switches a building's self-repair off or on by hand: remember it.
    for (final id in before.autoRepair) {
      if (!next.autoRepair.contains(id) && next.buildings.any((b) => b.id == id)) _manualOff.add(id);
    }
    for (final id in next.autoRepair) {
      _manualOff.remove(id);
    }
    if (!_settings.enabled || paused) return;
    final me = next.currentPlayerId;
    if (!next.isHumanPlayer(me) || next.isGameOver) return;
    if (next.turn == before.turn && next.buildings.length > before.buildings.length) {
      _schedule(() => _apply(me, quiet: true));
    }
  }

  void _apply(String me, {required bool quiet}) {
    if (_running || paused || !_settings.enabled) return;
    final start = read();
    if (start.currentPlayerId != me || !start.isHumanPlayer(me) || start.isGameOver) return;
    _running = true;
    var set = 0;
    try {
      for (final b in start.buildings) {
        if (b.ownerID != me || !_settings.scope.covers(b.type) || start.autoRepair.contains(b.id) || _manualOff.contains(b.id)) continue;
        if (dispatch(SetAutoRepair(me, b.id, true)).ok) set++;
      }
    } finally {
      _running = false;
    }
    last = set == 0 ? const [] : [tr('repairRunner:selfRepair', count: set)];
    notifyListeners();
    if (set > 0 && !quiet) {
      onNotices?.call([AutoNotice('', AutoNoticeKind.repair, tr('repairRunner:notice', args: {'text': last.first}))]);
    }
  }
}
