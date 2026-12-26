import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/sniper.dart';
import 'support/struck.dart';

/// Troops that wait for their cue do not let themselves be shot from afar.
void main() {
  setUpAll(() {
    Campaign.install();
    TurnOrchestrator.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  ridesWhenStruck('frederick_06', 'reserve', 'reserveStruck');
  ridesWhenStruck('napoleon_03', 'charge2', 'struck2');
  ridesWhenStruck('napoleon_03', 'charge3', 'struck3');
  ridesWhenStruck('napoleon_05', 'russian', 'guardStruck');
  ridesWhenStruck('napoleon_07', 'fresh', 'freshStruck');
  ridesWhenStruck('napoleon_01', 'fort', 'fortStruck');
  ridesWhenStruck('napoleon_03', 'camp', 'campStruck');
  ridesWhenStruck('napoleon_05', 'allies.columns', 'columnsStruck');
  ridesWhenStruck('napoleon_05', 'allies.centre', 'centreStruck');
  ridesWhenStruck('napoleon_05', 'allies.guard', 'headquartersStruck');
  ridesWhenStruck('napoleon_07', 'reserve', 'reserveStruck');
  ridesWhenStruck('napoleon_08', 'far', 'wakes');
  ridesWhenStruck('napoleon_10', 'hougoumont', 'hougoumontStruck');
  ridesWhenStruck('napoleon_10', 'lahaye', 'lahayeStruck');
  ridesWhenStruck('napoleon_10', 'ridge', 'ridgeStruck');

  // Reacting is not enough: shooting such a body from as far as the guns reach must cost the guns.
  const bodies = {
    'napoleon_01': ['fort'],
    'napoleon_03': ['charge2', 'charge3', 'camp'],
    'napoleon_05': ['allies.columns', 'allies.centre', 'allies.guard', 'russian'],
    'napoleon_07': ['reserve', 'fresh'],
    'napoleon_08': ['far'],
    'napoleon_10': ['hougoumont', 'lahaye', 'ridge'],
  };
  for (final MapEntry(key: id, value: groups) in bodies.entries) {
    for (final group in groups) {
      test('$id: $group is not shot down for free', () {
        final got = snipe(Bot(id), group);
        expect(got.fallen * 3 <= got.of || got.gunsLost * 2 >= got.guns, isTrue, reason: '$got');
      });
    }
  }
}
