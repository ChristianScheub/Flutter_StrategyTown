import 'dart:convert';
import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/services/game/turn_service.dart';
import 'package:riverpod/riverpod.dart';

/// Plays games against an erratic opponent: one that plays like Medium without
/// a handicap (as a person would start) but now and then does what a person
/// or a language model might: declares war out of the blue, offers peace,
/// pacts or alliances at random, sends its army on a sudden raid, or moves a
/// unit somewhere for no good reason. It checks that an AI level copes with
/// opponents that do not behave like itself.
///
///   dart run tool/erratic_tour.dart --seed 3 --players 3 --distance near
///       --levels mediumNext,erratic,erratic [--turns 400] [--noise 1.0]
///
/// Level names: any AI level, `erratic` (Medium logic, no handicap, noise) and
/// `erraticEasy` (Easy logic with noise). Prints one JSON line per game.
void main(List<String> args) {
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final seed = int.parse(opt('seed', '1'));
  final players = int.parse(opt('players', '2'));
  final turns = int.parse(opt('turns', '400'));
  final noise = double.parse(opt('noise', '1.0'));
  final distance = StartDistance.values.firstWhere((d) => d.name == opt('distance', 'near'));
  final levels = opt('levels', 'mediumNext,erratic').split(',');
  final off = opt('off', '');
  if (off.isNotEmpty) AiExperiment.off.addAll(off.split(','));

  TurnOrchestrator.verbose = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players, distance: distance, worldStyle: args.contains('--classic') ? WorldStyle.classic : WorldStyle.realistic);
  var state = c.read(gameStateProvider);
  final ids = state.playerManager.playerIds.toList();
  final levelOf = {for (var i = 0; i < ids.length; i++) ids[i]: levels[i < levels.length ? i : levels.length - 1]};

  AiProfile profileOf(String name) => switch (name) {
        'erratic' => AiDifficulty.medium.profile.copyWith(handicap: AiHandicap.none),
        'erraticEasy' => AiDifficulty.easy.profile,
        _ => (AiDifficulty.byName(name) ?? AiDifficulty.medium).profile,
      };
  for (final id in ids) {
    final p = profileOf(levelOf[id]!);
    if (!p.handicap.isNone) state = AiHandicap.applyAtStart(state, id, p.handicap);
  }
  // The levels are not written into the state: the factory below decides.
  final orchestrator = TurnOrchestrator(agentFactory: (id) {
    final name = levelOf[id]!;
    final inner = RuleBasedAgent(profile: profileOf(name));
    return name.startsWith('erratic') ? ErraticAgent(inner, Random(seed * 31 + ids.indexOf(id)), noise) : inner;
  });

  final every = int.parse(opt('every', '0'));
  var relations = <String, String>{};
  for (var t = 0; t < turns && !state.isGameOver; t++) {
    state = TurnService.finishRound(orchestrator.runAiPlayers(state));
    if (every <= 0) continue;
    final now = {for (final e in state.diplomacy.relations.entries) e.key: e.value.status.name};
    for (final e in now.entries) {
      if (relations[e.key] != e.value) print('  t${state.turn} ${e.key} ${relations[e.key] ?? 'peace'} -> ${e.value}');
    }
    relations = now;
    if (state.turn % every == 0) {
      for (final id in ids) {
        int n(BuildingType b) => state.buildings.where((x) => x.ownerID == id && x.type == b).length;
        final army = state.units.where((u) => u.ownerID == id && u.isCombatUnit && !u.isAir).length;
        print('  t${state.turn} $id ${levelOf[id]} cities ${n(BuildingType.cityCenter)} army $army '
            'lib ${n(BuildingType.library)} towers ${n(BuildingType.defensiveTower)} walls ${n(BuildingType.wall)} '
            'techs ${state.researchOf(id).completed.length}');
      }
    }
  }
  final winners = state.isGameOver ? state.winnerIds : <String>[];
  print(jsonEncode({
    'seed': seed,
    'p': players,
    'd': distance.name,
    'lu': [for (final id in ids) levelOf[id]],
    'wins': [for (final id in ids) winners.contains(id) ? 1 : 0],
    'len': state.turn,
    'state': [
      for (final id in ids)
        [
          state.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length,
          state.units.where((u) => u.ownerID == id && u.isCombatUnit && !u.isAir).length,
        ]
    ],
    'errors': TurnOrchestrator.agentErrors,
  }));
}

/// A rule-based player with a person's whims on top (see the file comment).
class ErraticAgent implements PlayerAgent {
  final PlayerAgent inner;
  final Random rng;
  final double noise;

  /// Rounds left of the current raid, and on whom.
  int raidLeft = 0;
  String? raidOn;

  ErraticAgent(this.inner, this.rng, this.noise);

  bool chance(double p) => rng.nextDouble() < p * noise;

  @override
  void playTurn(AgentSession s) {
    final me = s.playerId;
    final others = [for (final id in s.state.activePlayerIds) if (id != me) id];
    if (others.isNotEmpty && s.state.turn >= 15) {
      final other = others[rng.nextInt(others.length)];
      // Diplomacy on a whim.
      if (chance(0.03)) s.issue(DeclareWar(me, other));
      if (chance(0.04)) {
        s.issue(Propose(me, other, const [ProposalKind.peace, ProposalKind.pact, ProposalKind.alliance][rng.nextInt(3)]));
      }
      // Answers a proposal at random instead of thinking about it.
      for (final p in s.state.diplomacy.proposals.where((p) => p.to == me).toList()) {
        if (chance(0.3)) s.issue(Respond(me, p.from, rng.nextBool()));
      }
      // A sudden raid with the whole army.
      if (raidLeft == 0 && s.state.turn >= 25 && chance(0.02)) {
        raidOn = other;
        raidLeft = 8 + rng.nextInt(12);
        s.issue(DeclareWar(me, other));
      }
    }
    inner.playTurn(s);
    final v = AiView(s.state, me);
    if (raidLeft > 0) {
      raidLeft--;
      final target = raidOn == null ? null : v.citiesOf(raidOn!).firstOrNull;
      if (target != null) {
        for (final u in v.army) {
          final unit = s.state.units.where((x) => x.id == u.id).firstOrNull;
          if (unit == null || !unit.canAct) continue;
          final path = PathFinder.path(s.state, unit, target.position);
          if (path == null || path.isEmpty) continue;
          final steps = min(path.length, unit.actionsLeft);
          s.move(unit.id, path[steps - 1]);
          if (s.state.units.any((x) => x.id == unit.id)) s.attack(unit.id, target.position);
        }
      }
    }
    // Sloppy moves: a few units step somewhere at random.
    for (final u in v.army) {
      if (!chance(0.05)) continue;
      final unit = s.state.units.where((x) => x.id == u.id).firstOrNull;
      if (unit == null || !unit.canAct) continue;
      final d = [(1, 0), (-1, 0), (0, 1), (0, -1)][rng.nextInt(4)];
      s.move(unit.id, Position(x: unit.position.x + d.$1, y: unit.position.y + d.$2));
    }
  }
}
