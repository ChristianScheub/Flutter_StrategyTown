import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

import 'start_era.dart';

/// Scratch probe (not committed): per game, when does a player open era VI, what do the stores and the research look like.
void main(List<String> args) {
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final seeds = opt('seeds', '1,2,3,4,5,6,7,8,9,10').split(',').map(int.parse).toList();
  final players = int.parse(opt('players', '3'));
  final turns = int.parse(opt('turns', '120'));
  final levels = opt('levels', 'hardRules,medium,easy').split(',');
  final seeded = SeededResearch.fromArgs(args);
  final every = int.parse(opt('every', '0'));
  TurnOrchestrator.verbose = false;
  for (final seed in seeds) {
    GameRng.seed(seed);
    final c = ProviderContainer();
    c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players, distance: StartDistance.medium, worldStyle: WorldStyle.realistic);
    final notifier = c.read(gameStateProvider.notifier);
    final ctl = c.read(gameControllerProvider);
    final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
    for (var i = 0; i < ids.length; i++) {
      final level = AiDifficulty.byName(levels[i < levels.length ? i : levels.length - 1]) ?? AiDifficulty.easy;
      notifier.setAiPlayerProfile(ids[i], level.profile);
      if (!level.profile.handicap.isNone) notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), ids[i], level.profile.handicap));
    }
    final reached = <String, int>{};
    final doneEra6 = <String, List<int>>{};
    for (var t = 0; t < turns; t++) {
      if (c.read(gameStateProvider).isGameOver) break;
      if (seeded != null) notifier.updateState(seeded.seed(c.read(gameStateProvider)));
      ctl.endTurn();
      final s = c.read(gameStateProvider);
      for (final id in s.playerManager.playerIds) {
        if (s.isEliminated(id)) continue;
        final era = ResearchRules.eraUnlocked(s, id, 6) ? 6 : EraRules.eraOf(s, id);
        if (era >= 6 && !reached.containsKey(id)) reached[id] = s.turn;
        final done = s.researchOf(id).completed.where((x) => TechTree.standard.byId(x)?.era == 6).length;
        final l = doneEra6[id] ??= [];
        while (l.length < done) {
          l.add(s.turn);
        }
      }
      if (every > 0 && s.turn % every == 0) {
        for (final id in s.playerManager.playerIds) {
          final r = s.getPlayerResources(id);
          print('  t${s.turn} $id techs ${s.researchOf(id).completed.length} active ${s.researchOf(id).active.values.map((a) => '${a.techId}:${a.turnsLeft}').join(',')} '
              'w ${r.getAmount(ResourceType.wood)} s ${r.getAmount(ResourceType.stone)} i ${r.getAmount(ResourceType.iron)} f ${r.getAmount(ResourceType.food)}');
        }
      }
    }
    final end = c.read(gameStateProvider);
    for (var i = 0; i < ids.length; i++) {
      final id = ids[i];
      final lvl = levels[i < levels.length ? i : levels.length - 1];
      final r = reached[id];
      final done = doneEra6[id] ?? const <int>[];
      final ok3 = r != null && done.length >= 3 && done[2] - r <= 60;
      print('  PLAYER $lvl reached ${r ?? '-'} third ${done.length >= 3 ? done[2] : '-'} ok3 $ok3 any ${r != null} done ${done.length}');
    }
    print('seed $seed: turn ${end.turn} era VI reached ${reached.isEmpty ? 'never' : reached.entries.map((e) => '${e.key.replaceFirst('ai_player_', '#')}@${e.value}').join(' ')}; '
        'era VI done ${doneEra6.entries.map((e) => '${e.key.replaceFirst('ai_player_', '#')}:${e.value.join('/')}').join(' ')}');
    c.dispose();
  }
  exit(0);
}
