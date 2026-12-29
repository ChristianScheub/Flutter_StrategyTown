import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

final class _Broken implements PlayerAgent {
  _Broken(this.asked);

  final List<String> asked;

  @override
  void playTurn(PlayerSession session, AiDirective directive) {
    asked.add(session.playerId);
    throw StateError('broken');
  }
}

/// The port of the computer players: who fills it, and that a game plays on the settings its state records.
void main() {
  CentralAi.install();
  setUp(() => CentralPlayers.verbose = false);

  ProviderContainer game({int seed = 4, List<String> levels = const ['easy', 'medium']}) {
    GameRng.seed(seed);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(
        c
            .read(initGameForGuiServiceProvider)
            .initSinglePlayerGame(setup: GameSetup(levels: levels, distance: StartDistance.near)),
        isTrue);
    return c;
  }

  List<int> played(ProviderContainer c) {
    final s = c.read(gameStateProvider);
    return [s.turn, s.units.length, s.buildings.length, for (final u in s.units) u.position.x * 1000 + u.position.y];
  }

  test('in play no hand-made dials exist: the state names the setting of every computer player', () {
    final c = game();
    final notifier = c.read(gameStateProvider.notifier);
    final ctl = c.read(gameControllerProvider);
    final ai = [for (final p in c.read(gameStateProvider).playerManager.allPlayers) if (p.isAI) p.id];
    expect(ctl.setAiDifficulty('hardRules'), isTrue);
    expect(ctl.setAiDifficultyFor(ai.first, 'medium'), isTrue);
    for (var i = 0; i < 3; i++) {
      ctl.endTurn();
    }
    final players = notifier.computerPlayers as CentralPlayers;
    expect(players.dialsOverride, isEmpty);
    expect(players.ruleAgents[ai.first]!.profile.sameDials(AiDifficulty.medium.profile), isTrue);
    expect(players.ruleAgents[ai.last]!.profile.sameDials(AiDifficulty.hardRules.profile), isTrue);
  });

  test('a computer player keeps its memory while its setting stays and is made anew when it differs', () {
    final c = game();
    final ctl = c.read(gameControllerProvider);
    final players = c.read(gameStateProvider.notifier).computerPlayers as CentralPlayers;
    ctl.endTurn();
    final before = Map.of(players.ruleAgents);
    final id = before.keys.first;
    expect(ctl.setAiDifficultyFor(id, ctl.aiDifficultyOf(id)), isTrue);
    ctl.endTurn();
    expect(players.ruleAgents[id], same(before[id]));
    expect(ctl.setAiDifficultyFor(id, 'hardRules'), isTrue);
    ctl.endTurn();
    expect(players.ruleAgents[id], isNot(same(before[id])));
  });

  test('hand-made dials given to all computer players stay theirs over the rounds', () {
    final c = game();
    final notifier = c.read(gameStateProvider.notifier);
    final custom = AiDifficulty.easy.profile.copyWith(caution: 0.123);
    notifier.setAiProfile(custom);
    final ai = [for (final p in c.read(gameStateProvider).playerManager.allPlayers) if (p.isAI) p.id];
    c.read(gameControllerProvider).endTurn();
    for (final id in ai) {
      expect(notifier.centralPlayers.profileOf(c.read(gameStateProvider), id), same(custom));
    }
  });

  CentralPlayers playersOf(ProviderContainer c) =>
      c.read(gameStateProvider.notifier).computerPlayers as CentralPlayers;

  test('every game has computer players and agents of its own', () {
    final a = game();
    final b = game();
    a.read(gameControllerProvider).endTurn();
    b.read(gameControllerProvider).endTurn();
    expect(playersOf(a), isNot(same(playersOf(b))));
    for (final id in playersOf(a).ruleAgents.keys) {
      expect(playersOf(a).ruleAgents[id], isNot(same(playersOf(b).ruleAgents[id])));
    }
  });

  test('a load, a new game and handing a side back forget the agent', () {
    final c = game();
    final ctl = c.read(gameControllerProvider);
    final players = playersOf(c);
    ctl.endTurn();
    final id = players.ruleAgents.keys.first;
    var before = players.ruleAgents[id];

    c.read(gameStateProvider.notifier).loadGameState(c.read(gameStateProvider));
    ctl.endTurn();
    expect(players.ruleAgents[id], isNot(same(before)));

    before = players.ruleAgents[id];
    expect(c.read(initGameForGuiServiceProvider).initSinglePlayerGame(), isTrue);
    ctl.endTurn();
    expect(players.ruleAgents[id], isNot(same(before)));

    final me = c.read(gameStateProvider).currentPlayerId;
    expect(ctl.playSide(me, 'hardRules'), isTrue);
    before = players.ruleAgents[me];
    ctl.releaseSide(me);
    expect(ctl.playSide(me, 'hardRules'), isTrue);
    expect(players.ruleAgents[me], isNot(same(before)));
  });

  test('another play style alone makes a new agent', () {
    final c = game();
    final ctl = c.read(gameControllerProvider);
    final notifier = c.read(gameStateProvider.notifier);
    final players = playersOf(c);
    final id = c.read(gameStateProvider).playerManager.allPlayers.firstWhere((p) => p.isAI).id;
    notifier.setAiPlayerSetting(id, const AiSetting(AiDifficulty.hardRules, style: 'turtle'));
    ctl.endTurn();
    final before = players.ruleAgents[id];
    notifier.setAiPlayerSetting(id, const AiSetting(AiDifficulty.hardRules, style: 'rusher'));
    ctl.endTurn();
    expect(players.ruleAgents[id], isNot(same(before)));
    expect(players.ruleAgents[id]!.profile.fixedDoctrine, 'rusher');
  });

  test('a side on "Full" keeps its level over a load and a change of level for everybody', () {
    final c = game();
    final ctl = c.read(gameControllerProvider);
    final players = playersOf(c);
    final me = c.read(gameStateProvider).currentPlayerId;
    bool hard() => players.ruleAgents[me]!.profile.sameDials(AiDifficulty.hardRules.profile);
    expect(ctl.playSide(me, 'hardRules'), isTrue);
    c.read(gameStateProvider.notifier).loadGameState(c.read(gameStateProvider));
    expect(ctl.playSide(me, 'hardRules'), isTrue);
    expect(hard(), isTrue);
    expect(ctl.setAiDifficulty('veryEasy'), isTrue);
    expect(ctl.playSide(me, 'hardRules'), isTrue);
    expect(hard(), isTrue);
  });

  test('an agent made with hand-made dials goes with them', () {
    final c = game();
    final ctl = c.read(gameControllerProvider);
    final notifier = c.read(gameStateProvider.notifier);
    final players = playersOf(c);
    final id = c.read(gameStateProvider).playerManager.allPlayers.firstWhere((p) => p.isAI).id;
    notifier.setAiPlayerProfile(id, AiDifficulty.easy.profile.copyWith(noise: 0.000001));
    ctl.endTurn();
    notifier.setAiPlayerSetting(id, const AiSetting(AiDifficulty.easy));
    // Choosing a level does not drop hand-made dials; who gave them does.
    notifier.forgetDials(id);
    ctl.endTurn();
    // The noisy agent is wrapped and not listed; the new one is the plain rule agent.
    expect(players.ruleAgents[id], isNotNull);
  });

  test('an agent that throws is counted and the round goes on', () {
    final c = game();
    final asked = <String>[];
    final players = CentralPlayers(agentFactory: (id) => _Broken(asked));
    final errors = CentralPlayers.agentErrors;
    final state = c.read(gameStateProvider);
    final ai = [for (final p in state.playerManager.allPlayers) if (p.isAI) p.id];
    players.runAiPlayers(state);
    expect(asked, unorderedEquals(ai));
    expect(CentralPlayers.agentErrors, errors + ai.length);
  });

  test('a side played through playSide moves as the same logic asked directly', () {
    final a = game(seed: 9, levels: const ['easy']);
    final b = game(seed: 9, levels: const ['easy']);
    final me = a.read(gameStateProvider).currentPlayerId;
    final direct = CentralPlayers();
    for (var i = 0; i < 6; i++) {
      GameRng.seed(100 + i);
      expect(a.read(gameControllerProvider).playSide(me, 'hardRules'), isTrue);
      a.read(gameControllerProvider).endTurn();
      GameRng.seed(100 + i);
      final notifier = b.read(gameStateProvider.notifier);
      notifier.updateState(
          direct.playPlayer(b.read(gameStateProvider), me, profile: AiDifficulty.hardRules.profile));
      b.read(gameControllerProvider).endTurn();
    }
    expect(played(a), played(b));
  });
}
