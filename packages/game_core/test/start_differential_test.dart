// The differential tests of the start (concept D-32): every start variant runs twice
// from the same seed, once through the library (`StartVia.current`) and once through
// the frozen copy of the old start (`StartVia.legacy`, `support/legacy_start.dart`),
// and the two games must be the same: the whole `state.toJson()`, the number of ids the
// start drew, the next draws of `GameRng.misc`, the AI profile table, the settlers.
//
// Until the start is rewritten (PR 3b, PR 4) both sides are the same code, so these
// tests are green by construction; they exist so that the rewrite is proven against
// the old behaviour in the same commit. The oracle runs on the current engine: no
// engine change in a PR that relies on it alone (K-24). (`initMultiPlayerGame`, which no
// code called, is gone since PR 4: its test went with it.) Delete this file with the
// oracle after PR 4 is merged and verified.
import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

import 'support/fingerprint.dart';
import 'support/games.dart';

/// Starts the game with [start] through both paths and expects the same fingerprint.
void _same(Game Function(StartVia via) start) {
  final old = start(StartVia.legacy);
  final oldPrint = startFingerprint(old);
  final fresh = start(StartVia.current);
  final freshPrint = startFingerprint(fresh);
  expect(old.ok, isTrue, reason: 'the legacy start works');
  expect(fresh.ok, old.ok);
  expect(freshPrint, equals(oldPrint));
}

void main() {
  group('the free game (initSinglePlayerGame) starts as the legacy start did', () {
    // Seeds x start distances x opponents, with the other options varied on the way
    // so that every option and both world styles appear on several seeds.
    const levelSets = [
      ['easy'],
      ['easy', 'medium'],
      ['hardRules', 'veryEasy', 'mediumEnhanced'],
    ];
    const styleSets = [
      <String?>[],
      <String?>[null, 'turtle'],
      <String?>['rusher', 'balanced', 'raider'],
    ];
    var i = 0;
    for (final seed in const [1, 7, 52]) {
      for (final distance in StartDistance.values) {
        for (var l = 0; l < levelSets.length; l++) {
          final n = i++;
          final setup = GameSetup(
            levels: levelSets[l],
            styles: styleSets[l],
            distance: distance,
            worldStyle: n.isEven ? WorldStyle.realistic : WorldStyle.classic,
            fogOfWar: n % 3 == 0,
            citySpacing: CitySpacing.values[n % CitySpacing.values.length],
            diplomacy: n % 5 == 0 ? DiplomacyMode.deep : DiplomacyMode.classic,
            events: EventFrequency.values[n % EventFrequency.values.length],
            sky: EventFrequency.values[(n + 1) % EventFrequency.values.length],
          );
          test('seed $seed, ${distance.name}, ${levelSets[l].join('+')}, case $n', () {
            _same((via) => startFree(setup: setup, seed: seed, via: via));
          });
        }
      }
    }

    test('eight opponents (the most) and a level that is not built yet', () {
      final setup = GameSetup(levels: const ['easy', 'veryEasy', 'medium', 'hardRules', 'mediumNext', 'mediumEnhanced', 'veryHard', 'nonsense'], distance: StartDistance.far);
      _same((via) => startFree(setup: setup, seed: 3, via: via));
    });
  });

  group('the computer-only game (initAITestGame) starts as the legacy start did', () {
    var i = 0;
    for (final players in const [1, 2, 3, 4, 6]) {
      for (final seed in const [7, 11]) {
        final n = i++;
        final distance = StartDistance.values[n % StartDistance.values.length];
        final radius = n % 3 == 0 ? 15 : null;
        final gap = n % 2 == 0 ? 0 : 9;
        final style = n % 4 < 2 ? WorldStyle.realistic : WorldStyle.classic;
        test('$players players, seed $seed, ${radius == null ? distance.name : 'radius $radius'}, gap $gap, ${style.name}', () {
          _same((via) => startAiOnly(players: players, distance: distance, radius: radius, cityGap: gap, worldStyle: style, seed: seed, via: via));
        });
      }
    }

    test('no players', () {
      final old = startAiOnly(players: 0, via: StartVia.legacy);
      final oldPrint = startFingerprint(old);
      final fresh = startAiOnly(players: 0);
      expect(fresh.ok, old.ok);
      expect(startFingerprint(fresh), equals(oldPrint));
    });
  });

  group('the custom game (initCustomGame) starts as the legacy start did', () {
    final cases = <String, List<PlayerConfig>>{
      'a human and a computer player': [PlayerConfig.human('Ada'), PlayerConfig.ai('Bot')],
      'three computer players': [PlayerConfig.ai('X'), PlayerConfig.ai('Y'), PlayerConfig.ai('Z')],
      'two humans and a computer player with ids': [
        PlayerConfig.human('A', playerId: 'h1'),
        PlayerConfig.human('B', playerId: 'h2'),
        PlayerConfig.ai('C', playerId: 'c1'),
      ],
      'the computer player first': [PlayerConfig.ai('Bot'), PlayerConfig.human('Ada')],
      'no players': const [],
    };
    for (final e in cases.entries) {
      for (final seed in const [2, 9]) {
        test('${e.key}, seed $seed', () {
          final old = startCustom(e.value, seed: seed, via: StartVia.legacy);
          final oldPrint = startFingerprint(old);
          final fresh = startCustom(e.value, seed: seed);
          expect(fresh.ok, old.ok);
          expect(startFingerprint(fresh), equals(oldPrint));
        });
      }
    }
  });

  group('the default profile of the game (what a tool or the player set before the start)', () {
    // A handicap level as the default: players without a profile of their own get its head start. The legacy start read it
    // through the orchestrator at the time, the new one has it carried in the plan.
    ProviderContainer withDefault() {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(gameStateProvider.notifier).setAiProfile(AiDifficulty.mediumEnhanced.profile);
      return c;
    }

    test('a computer-only game', () {
      for (final players in [1, 3]) {
        _same((via) => startAiOnly(players: players, seed: 5, via: via, into: withDefault()));
      }
    });

    test('a custom game', () {
      _same((via) => startCustom([PlayerConfig.human('Ada'), PlayerConfig.ai('Bot'), PlayerConfig.ai('Bot 2')], seed: 6, via: via, into: withDefault()));
    });

    test('a free game with an opponent whose level does not resolve', () {
      _same((via) => startFree(setup: const GameSetup(levels: ['nonsense', 'easy']), seed: 7, via: via, into: withDefault()));
    });
  });

  group('the distance of a custom game', () {
    test('is told to the start (the old one took the distance of the game started before on the same service)', () {
      for (final distance in StartDistance.values) {
        final c = ProviderContainer();
        addTearDown(c.dispose);
        startAiOnly(players: 0, distance: distance, via: StartVia.legacy, into: c);
        final old = startFingerprint(startCustom([PlayerConfig.human('A'), PlayerConfig.human('B')], seed: 3, via: StartVia.legacy, into: c));
        final fresh = startFingerprint(startCustom([PlayerConfig.human('A'), PlayerConfig.human('B')], seed: 3, distance: distance));
        expect(fresh, old, reason: distance.name);
      }
    });
  });

  group('the computer-only game with more players on both world styles', () {
    for (final style in WorldStyle.values) {
      for (final players in [6, 8]) {
        test('$players players, ${style.name}', () {
          _same((via) => startAiOnly(players: players, worldStyle: style, distance: StartDistance.medium, seed: 21, via: via));
        });
      }
    }
  });

  group('the Europe scenario starts as the legacy start did', () {
    // Seeds 5 and 7 x two countries x a level without and a level with a handicap
    // (`mediumEnhanced`: a second settler, double resources), with the options varied.
    // (An unknown level is not here: scenarios behave like the free game from PR 3b on, D-57.)
    var i = 0;
    for (final seed in const [5, 7]) {
      for (final nation in const ['DEU', 'FRA']) {
        for (final level in const ['easy', 'mediumEnhanced']) {
          final n = i++;
          test('$nation, seed $seed, $level, case $n', () {
            _same((via) => startScenario(
                  nation: nation,
                  levels: [level],
                  fog: n % 2 == 1,
                  spacing: CitySpacing.values[n % CitySpacing.values.length],
                  diplomacy: n % 3 == 0 ? DiplomacyMode.deep : DiplomacyMode.classic,
                  events: n % 4 == 3 ? EventFrequency.normal : EventFrequency.off,
                  sky: n % 4 == 3 ? EventFrequency.rare : EventFrequency.off,
                  seed: seed,
                  via: via,
                ));
          });
        }
      }
    }

    test('an unknown country plays Germany', () {
      _same((via) => startScenario(nation: 'XXX', seed: 5, via: via));
    });
  });
}
