// Plays games of computer players and counts what the border rules did: the incidents by kind (the border
// tension and the breach of a guarantee are the two incidents of docs/concept/borders/ConceptBorder.md, Q-25; a breach adds two
// `borderViolation` and a `treatyBroken`, an overstay of a passage one `borderViolation`), the units moved out of foreign land (a
// lower bound: the record of expulsions the tool reads keeps the newest 100, so a round that moves out more is counted as 100),
// the declarations of war, and how the games ended.
//
//   dart run tool/border_incidents.dart [--seeds 1,2,3] [--players 3] [--turns 200] [--level medium]
import 'dart:io';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

void main(List<String> args) {
  CentralAi.install();
  String option(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final seeds = option('seeds', '1,2,3,4,5,6').split(',').map(int.parse).toList();
  final players = int.parse(option('players', '3'));
  final turns = int.parse(option('turns', '200'));
  final level = AiDifficulty.byName(option('level', 'medium')) ?? AiDifficulty.medium;
  CentralPlayers.verbose = false;
  final totals = <String, int>{};
  for (final seed in seeds) {
    GameRng.seed(seed);
    final c = ProviderContainer();
    c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players, distance: StartDistance.near, cityGap: 12);
    final notifier = c.read(gameStateProvider.notifier);
    for (final id in c.read(gameStateProvider).playerManager.playerIds.toList()) {
      // The way a game takes: the state names the level. A level that is not built yet has no such way.
      if (!c.read(gameControllerProvider).setAiDifficultyFor(id, level.name)) notifier.setAiPlayerProfile(id, level.profile);
    }
    final ctl = c.read(gameControllerProvider);
    final seen = <String, int>{};
    var expulsions = 0;
    var wars = 0;
    var last = c.read(gameStateProvider);
    for (var t = 0; t < turns && !last.isGameOver; t++) {
      ctl.endTurn();
      final now = c.read(gameStateProvider);
      for (final i in now.diplomacy.incidents) {
        if (i.turn == now.turn || i.turn == now.turn - 1) {
          // Count each incident once: at the round it was made.
          if (!last.diplomacy.incidents.contains(i)) seen[i.kind.name] = (seen[i.kind.name] ?? 0) + 1;
        }
      }
      expulsions += now.events.expulsions.where((e) => e.to != null && !last.events.expulsions.contains(e)).length;
      for (final a in now.playerManager.playerIds) {
        for (final b in now.playerManager.playerIds) {
          if (a.compareTo(b) < 0 &&
              now.diplomacy.status(a, b) == DiplomaticStatus.war &&
              last.diplomacy.status(a, b) != DiplomaticStatus.war) {
            wars++;
          }
        }
      }
      last = now;
    }
    final line = StringBuffer('seed $seed: rounds ${last.turn}${last.isGameOver ? ' (decided)' : ''}, wars $wars, moved out at least $expulsions');
    for (final e in seen.entries.toList()..sort((a, b) => a.key.compareTo(b.key))) {
      line.write(', ${e.key} ${e.value}');
      totals[e.key] = (totals[e.key] ?? 0) + e.value;
    }
    totals['wars'] = (totals['wars'] ?? 0) + wars;
    totals['movedOut'] = (totals['movedOut'] ?? 0) + expulsions;
    print(line);
    c.dispose();
  }
  stdout.writeln('total over ${seeds.length} games: $totals');
}
