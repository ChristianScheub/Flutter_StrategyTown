import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/sniper.dart';
import 'support/struck.dart';
import 'package:game_ai/internals.dart';

/// Troops that wait for their cue do not let themselves be shot from afar.
void main() {
  setUpAll(() {
    Campaign.install();
    CentralPlayers.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  ridesWhenStruck('frederick_01', 'foot', 'footStruck', loss: 3);
  ridesWhenStruck('frederick_02', 'line', 'lineStruck', loss: 3);
  ridesWhenStruck('frederick_03', 'saxons', 'saxonsStruck', loss: 4);
  ridesWhenStruck('frederick_03', 'austrians', 'austriansStruck');
  ridesWhenStruck('frederick_04', 'battery', 'batteryStruck');
  ridesWhenStruck('frederick_04', 'field', 'fieldStruck');
  ridesWhenStruck('frederick_05', 'saxons', 'saxonsStruck');
  ridesWhenStruck('frederick_06', 'wing', 'wingStruck', loss: 3);
  // Army and reserve of Prague are free once hit: the trigger is the end of their order to hold.
  ridesWhenStruck('frederick_06', 'army', 'until:armyStands');
  ridesWhenStruck('frederick_06', 'reserve', 'until:reserveStands');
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
  for (final ambush in const ['first', 'long', 'second', 'third']) {
    ridesWhenStruck('hannibal_05', ambush, ambush);
  }
  ridesWhenStruck('frederick_07', 'battery', 'batteryStruck');
  ridesWhenStruck('frederick_07', 'ridge', 'ridgeStruck');
  ridesWhenStruck('frederick_07', 'horse', 'horseStruck');
  ridesWhenStruck('frederick_09', 'garrison', 'garrisonStruck');
  for (final section in const ['left', 'centre', 'right', 'horse']) {
    ridesWhenStruck('frederick_10', 'austria.$section', '${section}Struck');
  }

  test('a group that has sallied goes back to its post when nobody is near', () {
    final bot = Bot('frederick_06');
    final ids = bot.state.scenario!.objectives!.tags['wing']!.toSet();
    // The wing sets off at its third loss.
    final fallen = ids.take(3).toSet();
    bot.state = bot.state.copyWith(units: [for (final u in bot.state.units) if (!fallen.contains(u.id)) u]);
    // Pushed off their places, with the player's army far away.
    bot.state = bot.state.copyWith(units: [
      for (final u in bot.state.units)
        ids.contains(u.id) ? u.copyWith(position: Position(x: u.position.x + 3, y: u.position.y - 3)) : u,
    ]);
    bot.play((_) {}, rounds: 4);
    expect(bot.state.scenario!.objectives!.fired, contains('wingStruck'));
    const post = Area(22, 5, 23, 16);
    final left = [for (final u in bot.state.units) if (ids.contains(u.id)) u];
    expect(left, isNotEmpty);
    expect(left.where((u) => !post.contains(u.position)), isEmpty);
  });
}
