import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/features.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

/// A game of three computer players after [rounds] rounds.
GameState played(int rounds, {bool fog = true}) {
  TurnOrchestrator.verbose = false;
  GameRng.seed(11);
  final c = ProviderContainer();
  addTearDown(c.dispose);
  c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 3, distance: StartDistance.medium);
  final notifier = c.read(gameStateProvider.notifier);
  for (final id in c.read(gameStateProvider).playerManager.playerIds) {
    notifier.setAiPlayerProfile(id, AiDifficulty.hardRules.profile);
  }
  notifier.setFogOfWar(fog);
  notifier.setDiplomacyDeep(true);
  notifier.setEventFrequency(EventFrequency.normal);
  final controller = c.read(gameControllerProvider);
  for (var i = 0; i < rounds; i++) {
    controller.endTurn();
  }
  return c.read(gameStateProvider);
}

void main() {
  const me = 'ai_player_1', rival = 'ai_player_2';

  test('both give the fixed count of finite numbers, early and later', () {
    for (final rounds in [0, 80]) {
      final state = Perception.of(played(rounds), me);
      final seen = Sightings()..look(state, me);
      final own = EmpireFeatures.encode(state, me);
      final other = RivalFeatures.encode(state, me, rival, seen);
      expect(own, hasLength(EmpireFeatures.size));
      expect(other, hasLength(RivalFeatures.size));
      for (final x in [...own, ...other]) {
        expect(x.isFinite, isTrue);
        expect(x.abs(), lessThanOrEqualTo(2));
      }
    }
  });

  test('what is hidden does not change what is encoded', () {
    final real = played(60);
    final view = Perception.of(real, me);
    final hidden = [
      for (final u in real.units)
        if (u.ownerID == rival && !view.units.any((x) => x.id == u.id)) u.id,
    ];
    expect(hidden, isNotEmpty, reason: 'the test needs something out of sight');
    // The same game with the rival's unseen army doubled.
    final changed = real.copyWith(units: [
      ...real.units,
      for (final u in real.units)
        if (hidden.contains(u.id)) u.copyWith(id: '${u.id}-twin'),
    ]);
    final other = Perception.of(changed, me);
    expect(RivalFeatures.encode(other, me, rival, Sightings()..look(other, me)),
        RivalFeatures.encode(view, me, rival, Sightings()..look(view, me)));
    expect(EmpireFeatures.encode(other, me), EmpireFeatures.encode(view, me));
  });

  test('encoding changes nothing and is repeatable', () {
    final state = Perception.of(played(60), me);
    final before = state.hashCode;
    final seen = Sightings()..look(state, me);
    final a = RivalFeatures.encode(state, me, rival, seen);
    final b = RivalFeatures.encode(state, me, rival, seen);
    expect(a, b);
    expect(state.hashCode, before);
  });
}
