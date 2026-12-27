import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';

/// Who moves the troops: the player, or the AI that only defends, or the AI that goes for the enemies of a war as well.
enum CombatStance { manual, defend, attack }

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
  final _defending = <String>{};
  final _excluded = <String>{};
  bool paused = true;
  bool _running = false;
  String? _report, _tally;
  String? _reportedPlayer;

  bool enabledFor(String player) => _enabled.contains(player);
  bool get enabled => enabledFor(read().currentPlayerId);
  String? get report =>
      _reportedPlayer == read().currentPlayerId ? _report : null;

  /// What the last run did ("3 orders · 1 attack"): the report without its round.
  String? get tally => report == null ? null : _tally;
  bool excluded(String id) => _excluded.contains(id);

  CombatStance stanceFor(String player) => !_enabled.contains(player)
      ? CombatStance.manual
      : _defending.contains(player)
          ? CombatStance.defend
          : CombatStance.attack;
  CombatStance get stance => stanceFor(read().currentPlayerId);

  void choose(CombatStance value) {
    final s = read();
    if (!s.isHumanPlayer(s.currentPlayerId) || value == stance) return;
    final me = s.currentPlayerId;
    value == CombatStance.manual ? _enabled.remove(me) : _enabled.add(me);
    value == CombatStance.defend ? _defending.add(me) : _defending.remove(me);
    // What the AI did under the other order says nothing about this one.
    if (_reportedPlayer == me) _report = null;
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
    return {
      'players': _enabled.toList()..sort(),
      'excluded': live..sort(),
      if (_defending.isNotEmpty) 'defend': _defending.toList()..sort(),
    };
  }

  void restore(Object? data) {
    _agents.clear();
    _report = null;
    _reportedPlayer = null;
    _enabled.clear();
    _defending.clear();
    _excluded.clear();
    if (data is Map) {
      final players = data['players'], ids = data['excluded'], defending = data['defend'];
      if (players is List) _enabled.addAll(players.whereType<String>());
      // Games saved before there was a choice have no list: their AI attacks too, as it did.
      if (defending is List) _defending.addAll(defending.whereType<String>().where(_enabled.contains));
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
        state.isGameOver) {
      return;
    }
    _running = true;
    try {
      final held = {..._excluded, ...rotating()};
      for (final u in state.units) {
        if (u.ownerID == me &&
            (hasOrder(u.id) || u.actionsLeft < u.maxActions)) {
          held.add(u.id);
        }
      }
      final session = CombatSession(state, me, dispatch, held, defendOnly: _defending.contains(me));
      final agent = _agents.putIfAbsent(
        me,
        () => RuleBasedAgent(profile: AiDifficulty.hardRules.profile),
      );
      agent.playTurn(session);
      _reportedPlayer = me;
      final n = session.accepted.values.fold<int>(0, (a, b) => a + b);
      final attacks = (session.accepted['attack'] ?? 0) + (session.accepted['airAttack'] ?? 0);
      final done = (orders: tr('combatRunner:orders', count: n), attacks: tr('combatRunner:attacks', count: attacks));
      _tally = tr('combatRunner:tally', args: {'orders': done.orders, 'attacks': done.attacks});
      _report = tr('combatRunner:report', args: {'turn': state.turn, 'orders': done.orders, 'attacks': done.attacks});
    } finally {
      _running = false;
    }
    notifyListeners();
  }
}
