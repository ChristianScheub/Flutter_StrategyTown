import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';

/// Player choices persist with the save. Tactical memory belongs to one game
/// and one player, just like the normal rule-based agent's memory.
class CombatRunner extends ChangeNotifier {
  CombatRunner({
    required this.read,
    required this.dispatch,
    required this.hasOrder,
    required this.rotating,
  });

  final GameState Function() read;
  final ActionResult Function(GameCommand) dispatch;
  final bool Function(String id) hasOrder;
  final Set<String> Function() rotating;
  final _agents = <String, RuleBasedAgent>{};
  final _enabled = <String>{};
  final _excluded = <String>{};
  bool paused = true;
  bool _running = false;
  String? _report;
  String? _reportedPlayer;

  bool enabledFor(String player) => _enabled.contains(player);
  bool get enabled => enabledFor(read().currentPlayerId);
  String? get report =>
      _reportedPlayer == read().currentPlayerId ? _report : null;
  bool excluded(String id) => _excluded.contains(id);

  void enable(bool value) {
    final s = read();
    if (!s.isHumanPlayer(s.currentPlayerId)) return;
    if (value) {
      _enabled.add(s.currentPlayerId);
    } else {
      _enabled.remove(s.currentPlayerId);
    }
    notifyListeners();
  }

  void exclude(String id, bool value) {
    if (value) {
      _excluded.add(id);
    } else {
      _excluded.remove(id);
    }
    notifyListeners();
  }

  Map<String, dynamic>? toJson() {
    final live = _excluded.isEmpty
        ? <String>[]
        : [
            for (final unit in read().units)
              if (_excluded.contains(unit.id)) unit.id,
          ];
    if (_enabled.isEmpty && live.isEmpty) return null;
    return {'players': _enabled.toList()..sort(), 'excluded': live..sort()};
  }

  void restore(Object? data) {
    _agents.clear();
    _report = null;
    _reportedPlayer = null;
    _enabled.clear();
    _excluded.clear();
    if (data is Map) {
      final players = data['players'], ids = data['excluded'];
      if (players is List) _enabled.addAll(players.whereType<String>());
      if (ids is List) _excluded.addAll(ids.whereType<String>());
    }
    notifyListeners();
  }

  void startTurn(String me) {
    final state = read();
    if (_running ||
        paused ||
        !_enabled.contains(me) ||
        state.currentPlayerId != me ||
        !state.isHumanPlayer(me) ||
        state.isGameOver)
      return;
    _running = true;
    try {
      final held = {..._excluded, ...rotating()};
      for (final u in state.units) {
        if (u.ownerID == me &&
            (hasOrder(u.id) || u.actionsLeft < u.maxActions)) {
          held.add(u.id);
        }
      }
      final session = CombatSession(state, me, dispatch, held);
      final agent = _agents.putIfAbsent(
        me,
        () => RuleBasedAgent(profile: AiDifficulty.hardRules.profile),
      );
      agent.playTurn(session);
      _reportedPlayer = me;
      final n = session.accepted.values.fold<int>(0, (a, b) => a + b);
      final attacks = session.accepted['attack'] ?? 0;
      _report = tr('combatRunner:report', args: {
        'turn': state.turn,
        'orders': tr('combatRunner:orders', count: n),
        'attacks': tr('combatRunner:attacks', count: attacks),
      });
    } finally {
      _running = false;
    }
    notifyListeners();
  }
}
