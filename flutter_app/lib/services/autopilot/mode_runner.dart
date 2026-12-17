import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import 'hub_settings.dart';
import 'round_digest.dart';

/// The full mode: the game's own computer player plays the player's side. At the
/// start of each of the player's turns it plays (the same agent, the same rules
/// as for the computer opponents); the player reads what it did (a digest of
/// what happened, not why) and confirms the round, or takes over.
class ModeRunner extends ChangeNotifier {
  ModeRunner({
    required this.read,
    required this.settings,
    required this.setSettings,
    required this.playSide,
    required this.releaseSide,
    required this.endTurn,
    void Function(void Function())? schedule,
  }) : _schedule = schedule ?? scheduleMicrotask;

  final GameState Function() read;
  final HubSettings Function() settings;
  final void Function(HubSettings next) setSettings;

  /// Plays the turn of the player with the given full-mode settings (false: refused).
  final bool Function(String playerId, FullSettings full) playSide;
  final void Function(String playerId) releaseSide;

  /// Ends the round (the computer opponents move, the round finishes).
  final Future<void> Function() endTurn;
  final void Function(void Function()) _schedule;

  /// What was done this round, waiting for the player's confirmation.
  RoundDigest? pending;

  /// The digests of the rounds so far (the latest last).
  final List<RoundDigest> history = [];

  /// Rounds left in which digests are skipped (the rounds run on their own).
  int skipLeft = 0;

  /// Set when the round of the automatic hand-back is reached.
  int? handedBackAt;

  (int, String)? _played;
  bool _busy = false;

  bool get isFull => settings().mode == ControlMode.full;

  /// To be called on every change of the game state.
  void observe(GameState? before, GameState next) {
    if (before == null || !isFull) return;
    final me = next.currentPlayerId;
    final newTurn = next.turn != before.turn || me != before.currentPlayerId;
    if (newTurn && next.isHumanPlayer(me) && !next.isGameOver) _schedule(() => startRound());
  }

  void clearAll() {
    pending = null;
    history.clear();
    skipLeft = 0;
    handedBackAt = null;
    _played = null;
    notifyListeners();
  }

  /// Hands the side over: the full mode starts, and plays this round at once.
  void handOver(FullSettings full) {
    setSettings(settings().withMode(ControlMode.full).withFull(full));
    handedBackAt = null;
    startRound();
  }

  /// The player takes over: [to] (manual or selective) from now on.
  void takeOver(ControlMode to) {
    final me = read().currentPlayerId;
    pending = null;
    skipLeft = 0;
    setSettings(settings().withMode(to));
    releaseSide(me);
    notifyListeners();
  }

  /// Plays this round for the player (once per round) and, when digests are not
  /// skipped, waits for the confirmation.
  void startRound() {
    if (_busy || !isFull) return;
    final state = read();
    final me = state.currentPlayerId;
    if (!state.isHumanPlayer(me) || state.isGameOver) return;
    final key = (state.turn, me);
    if (_played == key) return;
    final back = settings().full.handBack;
    if (back != null && state.turn >= back) {
      handedBackAt = state.turn;
      takeOver(ControlMode.manual);
      return;
    }
    _busy = true;
    try {
      final before = state;
      if (!playSide(me, settings().full)) return;
      _played = key;
      final digest = RoundDigest.between(before, read(), me);
      history.add(digest);
      if (history.length > 30) history.removeAt(0);
      if (skipLeft > 0) {
        skipLeft--;
        pending = null;
        _schedule(() => endTurn());
      } else {
        pending = digest;
      }
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// The player confirms the round: it ends.
  void confirm({int runRounds = 1}) {
    skipLeft = runRounds > 1 ? runRounds - 1 : 0;
    pending = null;
    notifyListeners();
    endTurn();
  }
}
