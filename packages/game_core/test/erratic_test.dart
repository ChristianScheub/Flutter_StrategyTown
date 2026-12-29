import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/episode.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

String _play(AiProfile second, {int turns = 80, int seed = 9}) {
  TurnOrchestrator.verbose = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  addTearDown(c.dispose);
  c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 3);
  final n = c.read(gameStateProvider.notifier);
  n.setAiPlayerProfile('ai_player_1', AiDifficulty.medium.profile);
  n.setAiPlayerProfile('ai_player_2', second);
  n.setAiPlayerProfile('ai_player_3', AiDifficulty.easy.profile);
  final ctl = c.read(gameControllerProvider);
  for (var i = 0; i < turns && !c.read(gameStateProvider).isGameOver; i++) {
    ctl.endTurn();
  }
  final json = Map<String, dynamic>.from(c.read(gameStateProvider).toJson())..remove('aiLevels');
  return jsonEncode(json);
}

void main() {
  CentralAi.install();
  group('erratic opponents', () {
    test('a player with noise plays, and the same seed gives the same game', () {
      final erratic = AiDifficulty.medium.profile.copyWith(handicap: AiHandicap.none, noise: 1.0);
      final a = _play(erratic);
      final b = _play(erratic);
      expect(a, b);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('noise changes how the player plays; no noise is the plain agent', () {
      final plain = AiDifficulty.medium.profile.copyWith(handicap: AiHandicap.none);
      final loud = plain.copyWith(noise: 3.0);
      expect(_play(plain), _play(plain.copyWith(noise: 0)), reason: 'noise 0 must be the plain agent');
      expect(_play(loud), isNot(_play(plain)), reason: 'strong noise must change the game');
    }, timeout: const Timeout(Duration(minutes: 4)));

    test('a turtle walls itself in and builds a tower, a rusher does not', () {
      int count(String json, String type) => RegExp('"type":"$type"').allMatches(json).length;
      final plain = AiDifficulty.medium.profile.copyWith(handicap: AiHandicap.none);
      final turtle = _play(plain.copyWith(fixedDoctrine: 'turtle'), turns: 120);
      final rusher = _play(plain.copyWith(fixedDoctrine: 'rusher'), turns: 120);
      expect(turtle, isNot(rusher), reason: 'different doctrines must play differently');
      // It walls itself in: a ring around the city hall (12 tiles) is a big part of that (the income of the flatter economy curve is a little lower at round 120).
      // The other players of the game may wall themselves in; only the walls of the doctrine's player count.
      Iterable<dynamic> walls(String game) =>
          (jsonDecode(game)['buildings'] as List).where((b) => b['type'] == 'wall' && b['ownerID'] == 'ai_player_2');
      expect(walls(turtle).length, greaterThanOrEqualTo(6), reason: 'the turtle builds walls');
      expect(walls(rusher), isEmpty, reason: 'the rusher builds none');
      expect(count(turtle, 'defensiveTower'), greaterThanOrEqualTo(1));
    }, timeout: const Timeout(Duration(minutes: 4)));

    test('the training opponents are known by name', () {
      for (final n in ['veryEasy', 'easy', 'medium', 'mediumRich', 'erratic', 'erraticRich', 'turtle', 'rusher']) {
        expect(Opponent.byName(n), isNotNull, reason: n);
      }
      expect(Opponent.erratic.profile.noise, greaterThan(0));
      expect(Opponent.erraticRich.profile.handicap.resourceFloor, 3000);
      expect(Opponent.erraticRich.profile.noise, greaterThan(0));
      expect(Opponent.medium.profile.noise, 0);
    });
  });
}
