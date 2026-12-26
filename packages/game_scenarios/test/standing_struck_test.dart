import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/struck.dart';

/// Troops that wait for their cue do not let themselves be shot from afar.
void main() {
  setUpAll(() {
    Campaign.install();
    TurnOrchestrator.verbose = false;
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
  ridesWhenStruck('frederick_06', 'army', 'armyStruck');
  ridesWhenStruck('frederick_06', 'reserve', 'reserveStruck');
  ridesWhenStruck('frederick_07', 'battery', 'batteryStruck');
  ridesWhenStruck('frederick_07', 'ridge', 'ridgeStruck');
  ridesWhenStruck('frederick_07', 'horse', 'horseStruck');
  ridesWhenStruck('frederick_09', 'garrison', 'garrisonStruck');
  for (final section in const ['left', 'centre', 'right', 'horse']) {
    ridesWhenStruck('frederick_10', 'austria.$section', '${section}Struck');
  }

  test('a group that has sallied goes back to its post when nobody is near', () {
    final bot = Bot('frederick_06');
    final ids = bot.state.scenario!.objectives!.tags['reserve']!.toSet();
    final wounded = ids.first;
    bot.state = bot.state.copyWith(units: [
      for (final u in bot.state.units) u.id == wounded ? u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: u.maxHealth - 1)) : u,
    ]);
    // Pushed off their places, with the player's army far away.
    bot.state = bot.state.copyWith(units: [
      for (final u in bot.state.units)
        ids.contains(u.id) ? u.copyWith(position: Position(x: u.position.x + 3, y: u.position.y - 3)) : u,
    ]);
    bot.play((_) {}, rounds: 4);
    expect(bot.state.scenario!.objectives!.fired, contains('reserveStruck'));
    const post = Area(24, 23, 30, 24);
    final left = [for (final u in bot.state.units) if (ids.contains(u.id)) u];
    expect(left, isNotEmpty);
    expect(left.where((u) => !post.contains(u.position)), isEmpty);
  });
}
