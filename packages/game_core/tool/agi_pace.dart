import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

import 'bench/sim.dart' show loadSaveText;
import 'start_era.dart';

/// Print prices by default. Run the K-21 samples explicitly with --reference
/// (the whole ordinary chapter granted) or --long (20 starts in era I).
void main(List<String> args) {
  const tree = TechTree.standard;
  for (final id in ['agi_1', ResearchRules.victoryTech]) {
    print('$id ${tree.byId(id)!.cost}');
  }
  if (args.contains('--economy')) {
    fixedEconomy(tree);
    return;
  }
  final reference = args.contains('--reference');
  if (!reference && !args.contains('--long')) return;
  final seeded = reference ? SeededResearch.fromArgs([
    '--start-era', '6', '--tech', tree.byId('agi_1')!.requires.join(','),
  ]) : null;
  final count = args.contains('--games') ? int.parse(args[args.indexOf('--games') + 1]) : 20;
  TurnOrchestrator.verbose = false;
  var wins = 0;
  for (var seed = 1; seed <= count; seed++) {
    final c = ProviderContainer();
    try {
      GameRng.seed(seed);
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 3, distance: StartDistance.medium, worldStyle: WorldStyle.realistic);
      final notifier = c.read(gameStateProvider.notifier);
      final controller = c.read(gameControllerProvider);
      for (final id in c.read(gameStateProvider).playerManager.playerIds) {
        final profile = AiDifficulty.hardRules.profile;
        notifier.setAiPlayerProfile(id, profile);
        if (!profile.handicap.isNone) {
          notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), id, profile.handicap));
        }
      }
      final initial = c.read(gameStateProvider).turn;
      int? firstPaid, finalPaid;
      for (var i = 0; i < 600; i++) {
        final start = c.read(gameStateProvider);
        if (start.isGameOver) break;
        if (seeded != null) notifier.updateState(seeded.seed(start));
        controller.endTurn();
        final state = c.read(gameStateProvider);
        for (final r in ResearchRules.raceOf(state).values) {
          if (r.stage >= 1 || r.running?.techId == 'agi_1') firstPaid ??= state.turn - initial;
          if (r.stage == 2 || r.running?.techId == ResearchRules.victoryTech) finalPaid ??= state.turn - initial;
        }
        if (reference && finalPaid != null) break;
      }
      final end = c.read(gameStateProvider);
      final won = end.victoryKind == VictoryKind.research;
      if (won) wins++;
      if (reference) {
        print('seed $seed agi_1 paid $firstPaid, rounds from era VI complete to agi_2 paid ${finalPaid ?? "unreached"}');
      } else {
        print('seed $seed first research victory ${won ? end.turn : "none"}');
      }
    } finally {
      c.dispose();
    }
  }
  if (!reference) print('Research victories $wins/$count');
}

/// A fixed-income diagnostic, separate from the seeded game samples. Preserve
/// the actual round-300 treasury and buildings. Spend only on the two chapters.
void fixedEconomy(TechTree tree) {
  final saved = GameState.fromJson(jsonDecode(loadSaveText('late_r300')) as Map<String, dynamic>);
  final ordinary = {for (final t in tree.technologies) if (t.tradable) t.id};
  final first = tree.byId('agi_1')!;
  final last = tree.byId(ResearchRules.victoryTech)!;
  final s = saved.copyWith(research: {
    for (final id in saved.activePlayerIds) id: PlayerResearch(completed: ordinary),
  });
  for (final id in s.activePlayerIds) {
    final university = s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.university).firstOrNull;
    if (university == null || !ResearchRules.hasLibrary(s, id)) {
      print('$id missing university or library');
      continue;
    }
    final stock = s.getPlayerResources(id);
    final income = s.collectResourcesForPlayer(id, ResourcesCollection.empty());
    int? waitFor(int chapters) {
      var rounds = 0;
      for (final resource in first.cost.keys) {
        final cost = first.cost[resource]! + (chapters == 2 ? last.cost[resource]! : 0);
        final gap = cost - stock.getAmount(resource);
        if (gap <= 0) continue;
        final gain = income.getAmount(resource);
        if (gain <= 0) return null;
        final wait = (gap + gain - 1) ~/ gain;
        if (wait > rounds) rounds = wait;
      }
      return rounds;
    }
    final paid = waitFor(1);
    final both = waitFor(2);
    final turns = ResearchRules.turnsFor(s, id, first, university: university, catchUp: false);
    final finalPaid = paid == null || both == null ? null : (both > paid + turns ? both : paid + turns);
    print('$id fixed income agi_1 paid $paid, rounds from era VI complete to agi_2 paid ${finalPaid ?? "unreached"}');
  }
}
