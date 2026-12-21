import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

import 'start_era.dart';

/// Plays fixed games between AI players and prints, per game, the winner, the
/// final turn, the checksum of the final state and a combined checksum of every
/// round. Two runs of the same code give the same lines; a change that is
/// meant to leave the game untouched (e.g. a speed-up) must not change them.
///
///   dart run tool/determinism_check.dart [--seeds 7,11,52] [--players 2,3,4]
///       [--turns 150] [--distance near] [--levels medium,easy,veryEasy] [--classic]
///       [--events off|rare|normal|wild] [--sky off|rare|normal|wild] [--fog]
///       [--start-era N] [--tech id,id]  (every player starts with `EraPresets.techsFor(N)` and/or those technologies and
///                        what they require, and research goes on: see start_era.dart; without them nothing changes)
///
/// After the result line of each game it prints one more line, `eras players N seed S: <the highest
/// era any player reached>`. It is no result line: `determinism_base_vs_head.sh` compares only the lines
/// that start with `players`, so no comparison sees it; the agent reads it to decide which determinism
/// sets a content pull request can reach (section 16 of docs/concept/arsenal/ConceptArsenal.md).
///
/// The world is the realistic one unless `--classic` is given (the first
/// generator: the lines of before the realistic world was made are
/// reproduced with it).
void main(List<String> args) {
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final seeds = opt('seeds', '7,11,52').split(',').map(int.parse).toList();
  final playerCounts = opt('players', '2,3,4').split(',').map(int.parse).toList();
  final turns = int.parse(opt('turns', '150'));
  final distance = StartDistance.values.firstWhere((d) => d.name == opt('distance', 'near'));
  final levels = opt('levels', 'medium,easy,veryEasy').split(',');
  // Random events (off by default: the checksums are then the game's as ever).
  final events = EventFrequency.values.firstWhere((e) => e.name == opt('events', 'off'));
  // Meteorites (only with events on) and fog of war (so that the fog event can come).
  final sky = EventFrequency.values.firstWhere((e) => e.name == opt('sky', 'off'));
  final fog = args.contains('--fog');
  final SeededResearch? seeded;
  try {
    seeded = SeededResearch.fromArgs(args);
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exit(64);
  }

  TurnOrchestrator.verbose = false;
  final total = Stopwatch()..start();
  for (final players in playerCounts) {
    for (final seed in seeds) {
      final watch = Stopwatch()..start();
      GameRng.seed(seed);
      final c = ProviderContainer();
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players, distance: distance, worldStyle: args.contains('--classic') ? WorldStyle.classic : WorldStyle.realistic);
      final notifier = c.read(gameStateProvider.notifier);
      notifier.setEventFrequency(events);
      notifier.setSkyFrequency(sky);
      if (fog) notifier.setFogOfWar(true);
      final ctl = c.read(gameControllerProvider);
      final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
      for (var i = 0; i < ids.length; i++) {
        final level =
            AiDifficulty.byName(levels[i < levels.length ? i : levels.length - 1]) ?? AiDifficulty.easy;
        notifier.setAiPlayerProfile(ids[i], level.profile);
        if (!level.profile.handicap.isNone) {
          notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), ids[i], level.profile.handicap));
        }
      }
      var rounds = 0x811c9dc5;
      for (var t = 0; t < turns; t++) {
        if (c.read(gameStateProvider).isGameOver) break;
        // Every round again: a player without a library forgets its technologies at the end of the round.
        if (seeded != null) notifier.updateState(seeded.seed(c.read(gameStateProvider)));
        ctl.endTurn();
        rounds = ((rounds ^ GameRecorder.checksum(c.read(gameStateProvider))) * 0x01000193) & 0xffffffff;
      }
      final end = c.read(gameStateProvider);
      final winner = end.isGameOver && end.winnerIds.isNotEmpty ? end.winnerIds.join('+') : 'none';
      print('players $players seed $seed: winner $winner, turn ${end.turn}, '
          'final ${GameRecorder.checksum(end)}, rounds $rounds, ids ${GameRng.idCalls}'
          '  (${watch.elapsedMilliseconds} ms)');
      var highestEra = 0;
      for (final id in end.playerManager.playerIds) {
        final era = EraRules.eraOf(end, id);
        if (era > highestEra) highestEra = era;
      }
      print('eras players $players seed $seed: $highestEra');
      c.dispose();
    }
  }
  print('total ${total.elapsedMilliseconds} ms');
}
