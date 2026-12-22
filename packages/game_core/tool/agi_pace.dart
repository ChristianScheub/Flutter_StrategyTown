import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/research_module.dart';
import 'package:riverpod/riverpod.dart';

import 'bench/sim.dart' show loadSaveText;
import 'start_era.dart';

/// Print prices by default. K-21 uses --payments (each eligible late_r300
/// economy separately) and --long (20 starts in era I). The historical
/// --reference cold start is diagnostic only (D-118).
void main(List<String> args) {
  const tree = TechTree.standard;
  for (final id in ['agi_1', ResearchRules.victoryTech]) {
    print('$id ${tree.byId(id)!.cost}');
  }
  if (args.contains('--payments')) {
    for (final entry in referencePayments().entries) {
      print('${entry.key} agi_1 paid ${entry.value.first}, rounds from era VI complete to agi_2 paid ${entry.value.second}');
    }
    return;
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
  var wins = 0, totalRounds = 0, totalBlocked = 0;
  int? earliest;
  final limit = reference && args.contains('--deadline') ? 150 : 600;
  final firstSeed = args.contains('--seed') ? int.parse(args[args.indexOf('--seed') + 1]) : 1;
  for (var seed = firstSeed; seed < firstSeed + count; seed++) {
    final blocked = <int>{};
    var rounds = 0;
    RuleBasedAgent.onTrainingReserved = (turn, _) => blocked.add(turn);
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
      if (!c.read(gameStateProvider).researchVictory) throw StateError('Research victory is disabled');
      int? firstPaid, finalPaid;
      for (var i = 0; i < limit; i++) {
        final start = c.read(gameStateProvider);
        if (start.isGameOver) break;
        if (seeded != null) notifier.updateState(seeded.seed(start));
        controller.endTurn();
        rounds++;
        final state = c.read(gameStateProvider);
        for (final r in ResearchRules.raceOf(state).values) {
          if (r.stage >= 1 || r.running?.techId == 'agi_1') firstPaid ??= state.turn - initial;
          if (r.stage == 2 || r.running?.techId == ResearchRules.victoryTech) finalPaid ??= state.turn - initial;
        }
        if (reference && finalPaid != null) break;
      }
      final end = c.read(gameStateProvider);
      print('seed $seed end ${end.turn} training reserve blocked ${blocked.length}/$rounds rounds');
      final won = end.victoryKind == VictoryKind.research;
      totalRounds += rounds;
      totalBlocked += blocked.length;
      if (won) {
        wins++;
        if (earliest == null || end.turn < earliest) earliest = end.turn;
      }
      if (!reference && won) {
        for (final id in end.winnerIds) {
          final gross = end.collectResourcesForPlayer(id, ResourcesCollection.empty());
          final stock = end.getPlayerResources(id);
          final cities = end.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length;
          final resources = [ResourceType.wood, ResourceType.stone, ResourceType.iron];
          print('winner $id cities $cities, wood/stone/iron remaining ${resources.map(stock.getAmount).toList()}, '
              'gross per round ${resources.map(gross.getAmount).toList()}');
        }
      }
      if (reference) {
        for (final id in end.activePlayerIds) {
          final stock = end.getPlayerResources(id);
          final next = end.researchOf(id).completed.contains('agi_1') ? ResearchRules.victoryTech : 'agi_1';
          final gap = {for (final e in tree.byId(next)!.cost.entries)
            if (e.value > stock.getAmount(e.key)) e.key.name: e.value - stock.getAmount(e.key)};
          print('$id $next shortfall $gap, library ${ResearchRules.hasLibrary(end, id)}, '
              'university ${end.buildings.any((b) => b.ownerID == id && b.type == BuildingType.university)}');
        }
        print('seed $seed agi_1 paid $firstPaid, rounds from era VI complete to agi_2 paid ${finalPaid ?? "unreached"}');
      } else {
        print('seed $seed first research victory ${won ? end.turn : "none"}');
      }
    } finally {
      RuleBasedAgent.onTrainingReserved = null;
      c.dispose();
    }
  }
  print('Training reserve blocked $totalBlocked/$totalRounds rounds');
  if (!reference) {
    print('Research victories $wins/$count, earliest ${earliest ?? "none"}');
    if (earliest != null && earliest < 300) throw StateError('Early research victory in round $earliest');
  }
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
    final resources = [ResourceType.wood, ResourceType.stone, ResourceType.iron];
    final cities = s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length;
    final original = saved.collectResourcesForPlayer(id, ResourcesCollection.empty());
    print('$id original gross per round (wood/stone/iron) ${resources.map(original.getAmount).toList()}');
    print('$id cities $cities, wood/stone/iron stock ${resources.map(stock.getAmount).toList()}, '
        'with all tradable technologies gross per round ${resources.map(income.getAmount).toList()}');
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

/// Replay the research budget of each eligible late_r300 treasury separately.
/// Keep buildings fixed. Real production, orders and chapter durations apply.
/// No military, construction or trade orders compete for these resources.
Map<String, ({int? first, int? second})> referencePayments() {
  final saved = GameState.fromJson(jsonDecode(loadSaveText('late_r300')) as Map<String, dynamic>);
  final ordinary = {for (final t in TechTree.standard.technologies) if (t.tradable) t.id};
  final results = <String, ({int? first, int? second})>{};
  for (final id in saved.activePlayerIds) {
    if (!ResearchRules.hasLibrary(saved, id) ||
        !saved.buildings.any((b) => b.ownerID == id && b.type == BuildingType.university)) continue;
    GameRng.seed(1);
    final memory = AiMemory();
    var state = saved.copyWith(currentPlayerId: id, researchVictory: true,
        research: {id: PlayerResearch(completed: ordinary)});
    int? first, second;
    for (var elapsed = 0; elapsed <= 150; elapsed++) {
      final session = AgentSession(state, id)..allowsPurchase = (order, _) => order is StartResearch;
      final plan = AiPlan.decide(AiView(state, id), memory, AiDifficulty.hardRules.profile);
      ResearchModule(session, memory, plan).run();
      state = session.real;
      final active = state.researchOf(id).active.values.map((r) => r.techId);
      if (active.contains('agi_1')) first ??= elapsed;
      if (active.contains(ResearchRules.victoryTech)) {
        second = elapsed;
        break;
      }
      final stock = state.collectResourcesForPlayer(id, state.getPlayerResources(id));
      state = ResearchRules.advance(state.updatePlayerResources(id, stock)).copyWith(turn: state.turn + 1);
    }
    results[id] = (first: first, second: second);
  }
  return results;
}
