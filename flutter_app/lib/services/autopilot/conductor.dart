import 'dart:async';

import 'package:game_core/game_core.dart';

import 'hub_settings.dart';

/// Starts the turn of every autopilot area in the order the player chose in
/// the hub ("who gets the money first"). The areas give ordinary commands
/// that change the game at once, so what an earlier area spends is missing
/// for the later ones. It acts once at the start of a human player's turn.
class AutopilotConductor {
  AutopilotConductor({
    required this.order,
    required this.steps,
    void Function(void Function())? schedule,
  }) : _schedule = schedule ?? scheduleMicrotask;

  /// The areas in the order of the money (first served first).
  final List<AutopilotArea> Function() order;

  /// What each area does at the start of the turn of a player.
  final Map<AutopilotArea, void Function(String playerId)> steps;

  final void Function(void Function()) _schedule;
  final Set<(int, String)> _done = {};

  /// The areas in the order they ran last (for tests and the report).
  List<AutopilotArea> lastRun = const [];

  int _generation = 0;
  void clear() {
    _generation++;
    _done.clear();
  }

  /// To be called on every change of the game state.
  void observe(GameState? before, GameState next) {
    if (before == null) return;
    final player = next.currentPlayerId;
    final newTurn = next.turn != before.turn || player != before.currentPlayerId;
    if (!newTurn || !next.isHumanPlayer(player) || next.isGameOver) return;
    final generation = _generation;
    if (_done.add((next.turn, player))) {
      _schedule(() {
        if (_generation == generation) run(player);
      });
    }
  }

  /// Runs the areas now, in order.
  void run(String playerId) {
    final ran = <AutopilotArea>[];
    // Free areas (no money) go first; the others follow in the chosen order.
    final areas = [...HubSettings.free, ...order().where((a) => !HubSettings.free.contains(a))];
    for (final area in areas) {
      final step = steps[area];
      if (step == null) continue;
      step(playerId);
      ran.add(area);
    }
    lastRun = ran;
  }
}
