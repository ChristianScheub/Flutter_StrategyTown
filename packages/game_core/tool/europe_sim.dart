import 'dart:io';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:riverpod/riverpod.dart';

/// Plays the Europe scenario with computer players only and prints the time of a round and the
/// state of the world, to see how the scenario behaves (it measures, it changes nothing):
///
///   dart run tool/europe_sim.dart [--seed 1] [--rounds 100] [--level easy] [--fog] [--every 10]
///
/// The player who would be the human is played by the computer too, so that all countries are
/// measured. `--level` is a name of `AiDifficulty` (veryEasy, easy, medium, hardRules,
/// mediumEnhanced, hard); every computer player plays on it. Compile it
/// (`dart compile exe tool/europe_sim.dart`) for times that mean something.
void main(List<String> args) {
  CentralAi.install();
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final seed = int.parse(opt('seed', '1'));
  final rounds = int.parse(opt('rounds', '100'));
  final every = int.parse(opt('every', '10'));
  final level = AiDifficulty.byName(opt('level', 'easy')) ?? AiDifficulty.easy;

  CentralPlayers.verbose = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  final start = Stopwatch()..start();
  final outcome = c.read(gameStarterProvider).startNow(
      europe2020, GameSetup(levels: [level.name], fogOfWar: args.contains('--fog')), faction: 'DEU');
  final ok = outcome is GameStarted;
  print('start ${ok ? 'ok' : 'FAILED'} in ${start.elapsedMilliseconds} ms (${level.name}, seed $seed${args.contains('--fog') ? ', fog' : ''})');
  if (!ok) exit(1);

  final notifier = c.read(gameStateProvider.notifier);
  var s = c.read(gameStateProvider);
  final human = s.playerManager.humanPlayers.single;
  notifier.updateState(s.copyWith(playerManager: s.playerManager.updatePlayer(human.copyWith(type: PlayerType.ai))));
  // The way a game takes: the state names the level. A level that is not built yet has no such way.
  if (!c.read(gameControllerProvider).setAiDifficultyFor(human.id, level.name)) notifier.setAiPlayerProfile(human.id, level.profile);

  final ctl = c.read(gameControllerProvider);
  final total = Stopwatch()..start();
  var lastMs = 0, lastRound = 0;
  for (var t = 1; t <= rounds; t++) {
    if (c.read(gameStateProvider).isGameOver) {
      print('game over after round ${t - 1}');
      break;
    }
    ctl.endTurn();
    if (t % every == 0 || t == rounds) {
      s = c.read(gameStateProvider);
      final ms = total.elapsedMilliseconds;
      final cities = s.buildings.where((b) => b.type == BuildingType.cityCenter).length;
      final wars = s.diplomacy.relations.values.where((r) => r.status.name == 'war').length;
      print('round ${s.turn}: ${((ms - lastMs) / (t - lastRound)).toStringAsFixed(0)} ms a round  players ${s.activePlayerIds.length}  '
          'cities $cities  buildings ${s.buildings.length}  units ${s.units.length}  wars $wars  agent errors ${CentralPlayers.agentErrors}');
      lastMs = ms;
      lastRound = t;
    }
  }
  s = c.read(gameStateProvider);
  final cities = <String, int>{};
  for (final b in s.buildings.where((b) => b.type == BuildingType.cityCenter)) {
    cities[b.ownerID] = (cities[b.ownerID] ?? 0) + 1;
  }
  final top = cities.entries.toList()..sort((x, y) => y.value.compareTo(x.value));
  String name(String id) => s.playerManager.getPlayer(id)?.name ?? id;
  print('total ${total.elapsedMilliseconds} ms; most cities: ${top.take(5).map((e) => '${name(e.key)} ${e.value}').join(', ')}');
  exit(0);
}
