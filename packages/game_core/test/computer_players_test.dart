import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

/// The port of the computer players: who fills it, and that a game plays on the settings its state records.
void main() {
  setUp(() => TurnOrchestrator.verbose = false);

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

  test('without an installation the port refuses to play instead of doing nothing', () {
    expect(ComputerPlayers.create, returnsNormally);
    if (!ComputerPlayers.isInstalled) {
      expect(() => ComputerPlayers.create().playTurn(GameState.empty(), 'a', const AiSetting(AiDifficulty.easy)),
          throwsStateError);
    }
  });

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
    final players = notifier.computerPlayers as TurnOrchestrator;
    expect(players.dialsOverride, isEmpty);
    expect(players.ruleAgents[ai.first]!.profile.sameDials(AiDifficulty.medium.profile), isTrue);
    expect(players.ruleAgents[ai.last]!.profile.sameDials(AiDifficulty.hardRules.profile), isTrue);
  });

  test('a computer player keeps its memory while its setting stays and is made anew when it differs', () {
    final c = game();
    final ctl = c.read(gameControllerProvider);
    final players = c.read(gameStateProvider.notifier).computerPlayers as TurnOrchestrator;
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
      expect(notifier.aiProfileOf(id), same(custom));
    }
  });

  test('a side played through playSide moves as the same logic asked directly', () {
    final a = game(seed: 9, levels: const ['easy']);
    final b = game(seed: 9, levels: const ['easy']);
    final me = a.read(gameStateProvider).currentPlayerId;
    final direct = TurnOrchestrator();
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
