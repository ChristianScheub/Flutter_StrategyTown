// The differential tests of the start (concept D-32): every start variant runs twice
// from the same seed, once through the library (`StartVia.current`) and once through
// the frozen copy of the old start (`StartVia.legacy`, `support/legacy_start.dart`),
// and the two games must be the same: the whole `state.toJson()`, the number of ids the
// start drew, the next draws of `GameRng.misc`, the AI profile table, the settlers.
//
// Until the start is rewritten (PR 3b, PR 4) both sides are the same code, so these
// tests are green by construction; they exist so that the rewrite is proven against
// the old behaviour in the same commit. The oracle runs on the current engine: no
// engine change in a PR that relies on it alone (K-24). Delete this file with the
// oracle after PR 4.
import 'package:game_core/game_core.dart';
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

  group('the hot-seat game (initMultiPlayerGame) starts as the legacy start did', () {
    for (final (names, ai) in [
      (['Ada', 'Bob'], false),
      (['Ada', 'Bob', 'Cy'], true),
      (['Ada'], true),
      (<String>[], false),
    ]) {
      test('${names.length} humans${ai ? ' and a computer player' : ''}', () {
        final old = startMultiPlayer(names, includeAi: ai, seed: 4, via: StartVia.legacy);
        final oldPrint = startFingerprint(old);
        final fresh = startMultiPlayer(names, includeAi: ai, seed: 4);
        expect(fresh.ok, old.ok);
        expect(startFingerprint(fresh), equals(oldPrint));
      });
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
