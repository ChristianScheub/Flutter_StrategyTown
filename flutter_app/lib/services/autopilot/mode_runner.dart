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
    this.pace,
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

  /// How long a round that runs on its own waits before it ends. Zero: not at all, only until the event loop has
  /// done what the start of the turn queued (the screen draws in the pause the end of the round begins with). Null:
  /// the round is ended through [schedule], as in tests.
  final Duration? pace;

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

  /// What the end of the last round brought (research finished, promotions, an
  /// era): the notices of the game stay quiet in the full mode, it goes into the digest.
  RoundNews _news = const RoundNews();

  /// The digests of the rounds that ran on their own since the last one read.
  final List<RoundDigest> _batch = [];

  bool get isFull => settings().mode == ControlMode.full;

  /// The computer player plays: the game keeps its notices (research done,
  /// promotions, the round banner) to itself, they are in the digest.
  bool get quiet => isFull;

  /// Rounds are running on their own (no digest until they are through).
  bool get running => isFull && skipLeft > 0;

  /// Reads the digest after the round that is playing now instead of letting more rounds run.
  void stopAfterRound() {
    if (skipLeft == 0) return;
    skipLeft = 0;
    notifyListeners();
  }

  /// To be called on every change of the game state.
  void observe(GameState? before, GameState next) {
    if (before == null || !isFull) return;
    final me = next.currentPlayerId;
    final newTurn = next.turn != before.turn || me != before.currentPlayerId;
    if (next.turn == before.turn + 1 && next.isHumanPlayer(me)) {
      final news = RoundNews.between(before, next, me);
      if (!news.isEmpty) _news = news;
    }
    if (newTurn && next.isHumanPlayer(me) && !next.isGameOver) _schedule(() => startRound());
  }

  void clearAll() {
    pending = null;
    history.clear();
    _batch.clear();
    _news = const RoundNews();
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
    _batch.clear();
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
      final digest = RoundDigest.between(before, read(), me).withNews(_news);
      _news = const RoundNews();
      history.add(digest);
      if (history.length > 30) history.removeAt(0);
      if (skipLeft > 0) {
        skipLeft--;
        pending = null;
        _batch.add(digest);
        final wait = pace;
        if (wait == null) {
          _schedule(() => endTurn());
        } else {
          // Only if the rounds still run when the pause is over (a pause or a take-over stops them).
          Timer(wait, () {
            if (isFull && _played == key) endTurn();
          });
        }
      } else {
        // The rounds that ran on their own come as one digest, summed up.
        pending = RoundDigest.combine([..._batch, digest]);
        _batch.clear();
      }
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// The player confirms the round: it ends.
  void confirm({int runRounds = 1}) {
    _batch.clear();
    skipLeft = runRounds > 1 ? runRounds - 1 : 0;
    pending = null;
    notifyListeners();
    endTurn();
  }
}
