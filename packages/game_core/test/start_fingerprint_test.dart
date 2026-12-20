// The fingerprint of a start (`support/fingerprint.dart`) is what the differential tests
// compare, so it must see what matters: these tests show that it is stable for the same
// start and that every kind of difference moves it. A blind fingerprint would make the
// oracle useless.
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'support/fingerprint.dart';
import 'support/games.dart';

Map<String, Object?> _free(GameSetup setup, {int seed = 1}) => startFingerprint(startFree(setup: setup, seed: seed));

void main() {
  const base = GameSetup(levels: ['easy', 'medium'], distance: StartDistance.near);

  group('the start fingerprint', () {
    test('is the same for the same start', () {
      expect(_free(base), equals(_free(base)));
      expect(startFingerprint(startAiOnly(players: 3, seed: 9)), equals(startFingerprint(startAiOnly(players: 3, seed: 9))));
      expect(startFingerprint(startScenario()), equals(startFingerprint(startScenario())));
    });

    test('covers the whole state, the id stream, the misc stream, the profiles and the settlers', () {
      expect(_free(base).keys, containsAll(['json', 'parts', 'idCalls', 'players', 'currentPlayer', 'profiles', 'default profile', 'settlers', 'camera', 'misc']));
    });

    // Each variation changes one thing of the set-up; the fingerprint must move.
    final variations = <String, GameSetup>{
      'a level': base.copyWith(levels: ['easy', 'hardRules']),
      'a play style': base.copyWith(styles: [null, 'turtle']),
      'one more opponent': base.withOpponents(3),
      'the start distance': base.copyWith(distance: StartDistance.far),
      'the world style': base.copyWith(worldStyle: WorldStyle.classic),
      'fog of war': base.copyWith(fogOfWar: true),
      'the city spacing': base.copyWith(citySpacing: CitySpacing.wide),
      'deep diplomacy': base.copyWith(diplomacy: DiplomacyMode.deep),
      'the event frequency': base.copyWith(events: EventFrequency.normal),
    };
    for (final e in variations.entries) {
      test('sees a different ${e.key}', () {
        expect(_free(e.value), isNot(equals(_free(base))));
      });
    }

    test('sees a different seed', () {
      expect(_free(base, seed: 2), isNot(equals(_free(base, seed: 1))));
    });

    test('sees a play style: in the saved state (aiStyles) and in the profile table', () {
      final plain = _free(const GameSetup(levels: ['hardRules']));
      final styled = _free(const GameSetup(levels: ['hardRules'], styles: ['rusher']));
      expect((styled['parts'] as Map)['aiLevels'], (plain['parts'] as Map)['aiLevels'], reason: 'the level is the same');
      expect((styled['parts'] as Map)['aiStyles'], isNot((plain['parts'] as Map)['aiStyles']));
      expect(styled['profiles'], isNot(equals(plain['profiles'])));
    });

    test('sees another country and another level in the Europe scenario', () {
      final deu = startFingerprint(startScenario());
      expect(startFingerprint(startScenario(nation: 'FRA')), isNot(equals(deu)));
      expect(startFingerprint(startScenario(levels: ['mediumEnhanced'])), isNot(equals(deu)));
    });
  });
}
