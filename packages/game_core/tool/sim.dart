import 'dart:convert';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

/// Headless simulation: a passive human and one AI player for N turns.
/// Usage: dart run tool/sim.dart [turns] [reportEvery] [seed]
/// Prints units and buildings per player and a fingerprint of the initial
/// state, which is identical for the same seed.
void main(List<String> args) {
  CentralAi.install();
  CentralPlayers.verbose = false;
  final turns = args.isNotEmpty ? int.parse(args[0]) : 60;
  final every = args.length > 1 ? int.parse(args[1]) : 10;
  if (args.length > 2) GameRng.seed(int.parse(args[2]));

  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initSinglePlayerGame();
  final ctl = c.read(gameControllerProvider);

  void report() {
    final s = c.read(gameStateProvider);
    final buf = StringBuffer('T${s.turn}: ');
    for (final id in s.playerManager.playerIds) {
      final u = s.units.where((x) => x.ownerID == id).length;
      final b = s.buildings.where((x) => x.ownerID == id).length;
      buf.write('[$id u=$u b=$b] ');
    }
    print(buf);
  }

  print('fingerprint=${jsonEncode(c.read(gameStateProvider).toJson()).hashCode}');
  report();
  for (var i = 0; i < turns; i++) {
    ctl.endTurn();
    if ((i + 1) % every == 0) report();
  }
}
