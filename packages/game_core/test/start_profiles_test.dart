// The AI profile table of a start, and a start that must not depend on what ran before it
// in the same container (K-03, B1, D-28, D-45).
//
// Which level and which play style every computer player ends up with is not in the saved
// state (the play style lives only in the orchestrator), so it is tested through the
// notifier, as the orchestrator holds it. These tests characterise TODAY's behaviour; the
// start rewrite (PR 3a, 3b, 4) must keep the table and fixes the known stale-profile leak
// (the skipped tests below are switched on when the starts go through `adoptGame`, PR 3b and PR 4: from PR 3a on a LOADED game clears them).
import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

import 'support/fingerprint.dart';
import 'support/games.dart';

/// The level, doctrine and handicap of a computer player as the table writes them.
String _row(String stateLevel, String level, {String doctrine = '-', String handicap = '1.0/0/0/0'}) =>
    '$stateLevel => $level doctrine=$doctrine handicap=$handicap';

/// A start that runs in [into] (or in a fresh container when null).
typedef _Starter = Game Function(ProviderContainer? into);

void main() {
  group('the profile table of a free game', () {
    test('each opponent plays its own level; a play style only on the levels that play doctrines', () {
      final game = startFree(
        setup: const GameSetup(
          levels: ['easy', 'hardRules', 'medium', 'mediumEnhanced'],
          styles: ['rusher', 'turtle', 'raider', 'balanced'],
        ),
      );
      expect(profileTable(game), {
        'ai_player_1': _row('easy', 'easy', doctrine: 'rusher'),
        'ai_player_2': _row('hardRules', 'hardRules', doctrine: 'turtle'),
        'ai_player_3': _row('medium', 'medium', doctrine: 'raider', handicap: '2.0/0/1/0'),
        'ai_player_4': _row('mediumEnhanced', 'mediumEnhanced', doctrine: 'balanced', handicap: '2.0/1/1/0'),
      });
    });

    test('the level that plays no doctrines (the adaptive network) takes no style', () {
      expect(AiDifficulty.hard.allowsPlaystyle, isFalse);
      expect(AiDifficulty.veryEasy.allowsPlaystyle, isTrue);
    });

    test('a level that is unknown or not built yet leaves the default profile and no entry in the state', () {
      final game = startFree(setup: const GameSetup(levels: ['nonsense', 'mediumNext', 'veryHard'], styles: ['rusher', 'rusher', 'rusher']));
      expect(profileTable(game), {
        'ai_player_1': _row('-', 'easy'),
        'ai_player_2': _row('-', 'easy'),
        'ai_player_3': _row('-', 'easy'),
      });
      expect(game.live.aiLevels, isEmpty);
    });

    test('the computer-only game sets no profile: every player plays the default (Easy)', () {
      final game = startAiOnly(players: 3);
      expect(profileTable(game).values.toSet(), {_row('-', 'easy')});
      expect(profileTable(game).length, 3);
    });

    test('the human player has no profile', () {
      final game = startFree(setup: const GameSetup(levels: ['medium']));
      expect(profileTable(game).keys, ['ai_player_1']);
    });
  });

  group('the profile table of the Europe scenario', () {
    test('every computer player plays the one level of the set-up', () {
      final game = startScenario(levels: ['mediumEnhanced']);
      final table = profileTable(game);
      expect(table.length, europeNations.length - 1);
      expect(table.values.toSet(), {_row('mediumEnhanced', 'mediumEnhanced', handicap: '2.0/1/1/0')});
    });

    test('a level that does not resolve leaves the default profile and no entry in the state, as in a free game (D-57)', () {
      // Until PR 3b Europe fell back to Easy with an entry in the state; the owner decided against the extra
      // fallback (D-57), and the start was ported then.
      final game = startScenario(levels: ['nonsense']);
      expect(profileTable(game).values.toSet(), {_row('-', 'easy')});
      expect(game.live.aiLevels, isEmpty);
    });
  });

  group('a start after setAiDifficulty', () {
    test('equals a fresh start for every player who has a level of its own', () {
      final used = startFree(setup: const GameSetup(levels: ['easy']));
      used.container.read(gameControllerProvider).setAiDifficulty('hardRules');
      const setup = GameSetup(levels: ['medium', 'veryEasy'], styles: ['turtle', null]);
      // (The default profile itself is not compared: that is the leak of the next test.)
      final again = startFingerprint(startFree(setup: setup, into: used.container))..remove('default profile');
      final fresh = startFingerprint(startFree(setup: setup))..remove('default profile');
      expect(again, equals(fresh));
    });

    test('the default profile of the new game is the default (Easy), not the one chosen before', () {
      final used = startFree(setup: const GameSetup(levels: ['easy']));
      used.container.read(gameControllerProvider).setAiDifficulty('hardRules');
      final again = startFree(setup: const GameSetup(levels: ['nonsense']), into: used.container);
      expect(profileTable(again).values.single, _row('-', 'easy'));
    }, skip: 'known leak (B1): the default profile survives a new game; fixed when the starts go through adoptGame (PR 3b and PR 4, D-45)');
  });

  group('starting twice in one container equals a fresh start', () {
    // The same container, one start after the other: nothing of the first game may be in the second.
    final pairs = <String, (_Starter, _Starter)>{
      'free after free (other players)': (
        (into) => startFree(setup: const GameSetup(levels: ['hardRules', 'hardRules', 'medium'], styles: ['rusher', 'turtle', null], fogOfWar: true), seed: 7, into: into),
        (into) => startFree(setup: const GameSetup(levels: ['easy'], distance: StartDistance.far), seed: 3, into: into),
      ),
      'free after the Europe scenario': (
        (into) => startScenario(levels: ['mediumEnhanced'], fog: true, into: into),
        (into) => startFree(setup: const GameSetup(levels: ['medium', 'easy'], styles: ['balanced', null]), seed: 11, into: into),
      ),
      'the Europe scenario after a free game': (
        (into) => startFree(setup: const GameSetup(levels: ['hardRules'], styles: ['raider'], events: EventFrequency.wild), seed: 2, into: into),
        (into) => startScenario(levels: ['hardRules'], nation: 'FRA', into: into),
      ),
      'the Europe scenario after the Europe scenario': (
        (into) => startScenario(levels: ['mediumEnhanced'], nation: 'DEU', seed: 5, into: into),
        (into) => startScenario(levels: ['easy'], nation: 'POL', seed: 7, into: into),
      ),
    };
    for (final e in pairs.entries) {
      test(e.key, () {
        final (first, second) = e.value;
        final used = first(null);
        // Fingerprint right after each start: the misc probe reads the global GameRng.
        final again = startFingerprint(second(used.container));
        final fresh = startFingerprint(second(null));
        expect(again, equals(fresh));
      });
    }

    test('a computer-only game after a free game with play styles', () {
      final used = startFree(setup: const GameSetup(levels: ['hardRules', 'hardRules'], styles: ['rusher', 'turtle']));
      final again = startFingerprint(startAiOnly(players: 2, seed: 4, into: used.container));
      final fresh = startFingerprint(startAiOnly(players: 2, seed: 4));
      expect(again, equals(fresh));
    }, skip: 'known leak (B1): per-player profiles survive a new game; fixed when the starts go through adoptGame (PR 3b and PR 4, D-28, D-45)');

    test('a free game with an unresolvable level after a free game with play styles', () {
      final used = startFree(setup: const GameSetup(levels: ['hardRules', 'hardRules'], styles: ['rusher', 'turtle']));
      const setup = GameSetup(levels: ['nonsense']);
      final again = startFingerprint(startFree(setup: setup, into: used.container));
      final fresh = startFingerprint(startFree(setup: setup));
      expect(again, equals(fresh));
    }, skip: 'known leak (B1): per-player profiles survive a new game; fixed when the starts go through adoptGame (PR 3b and PR 4, D-28, D-45)');
  });
}
