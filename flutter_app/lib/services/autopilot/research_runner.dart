import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_service.dart';
import 'research_planner.dart';
import 'research_settings.dart';
import 'savings.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';

/// Starts research for the human player at the start of each of their turns
/// (app only): every free university gets the next technology of the goal.
/// It gives the ordinary commands, so the rules and the recording see what a
/// click would give.
class ResearchRunner extends ChangeNotifier {
  ResearchRunner({required this.read, required this.dispatch, void Function(void Function())? schedule})
      : _schedule = schedule ?? scheduleMicrotask;

  final GameState Function() read;
  final ActionResult Function(GameCommand command) dispatch;
  void Function(List<AutoNotice> notices)? onNotices;
  final void Function(void Function()) _schedule;

  ResearchSettings _settings = ResearchSettings.off;
  ResearchSettings get settings => _settings;

  /// "Stop all" of the hub.
  bool paused = false;

  /// What saving areas above keep from the research (set by the hub).
  Map<ResourceType, int> Function(GameState state, String me)? held;

  /// The technology the next round would start, for saving up: once a university stands.
  SavingTarget? savingTarget(GameState state, String me) {
    if (!_settings.enabled || !state.buildings.any((b) => b.ownerID == me && b.type == BuildingType.university)) return null;
    final next = ResearchPlanner.ranked(state, me, _settings).firstOrNull;
    return next == null ? null : SavingTarget(next.tech.nameIn(null), next.tech.cost);
  }

  /// The autopilot conductor starts the turn (see the hub's money order).
  bool deferTurn = false;

  void startTurn(String playerId) {
    if (_settings.enabled) _run(playerId);
  }

  final Set<(int, String)> _done = {};
  bool _running = false;

  /// What the last run did (lines for the report), for tests and the window.
  List<String> last = const [];

  void update(ResearchSettings next) {
    if (next == _settings) return;
    _settings = next;
    notifyListeners();
    if (!next.enabled) return;
    final state = read();
    _done.add((state.turn, state.currentPlayerId));
    _run(state.currentPlayerId); // a change by the player acts at once
  }

  void clearAll() {
    _done.clear();
    last = const [];
    if (_settings == ResearchSettings.off) return;
    _settings = ResearchSettings.off;
    notifyListeners();
  }

  void restore(ResearchSettings settings) {
    _done.clear();
    _settings = settings;
    notifyListeners();
  }

  void observe(GameState? before, GameState next) {
    if (before == null || _running || deferTurn || !_settings.enabled) return;
    final player = next.currentPlayerId;
    final newTurn = next.turn != before.turn || player != before.currentPlayerId;
    if (newTurn && next.isHumanPlayer(player) && !next.isGameOver) {
      if (_done.add((next.turn, player))) _schedule(() => _run(player));
    }
  }

  void _run(String playerId) {
    if (_running || paused || !_settings.enabled) return;
    final start = read();
    if (start.currentPlayerId != playerId || !start.isHumanPlayer(playerId) || start.isGameOver) return;
    _running = true;
    final lines = <String>[];
    try {
      final steps = ResearchPlanner.steps(start, playerId, _settings, held: held?.call(start, playerId) ?? const {});
      var masteryDone = false;
      for (final (command, why) in steps) {
        if (command is BuyMastery) {
          if (masteryDone) continue;
          if (dispatch(command).ok) {
            masteryDone = true;
            lines.add(why);
          }
          continue;
        }
        if (dispatch(command).ok) lines.add(why);
      }
    } finally {
      _running = false;
    }
    last = lines;
    notifyListeners();
    if (lines.isNotEmpty) {
      onNotices?.call([AutoNotice('', AutoNoticeKind.research, tr('researchRunner:notice', args: {'parts': lines.join(', ')}))]);
    }
  }
}
