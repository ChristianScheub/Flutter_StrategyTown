// What a scenario says about the set-up (concept 6.2.4, D-29): the preset, the options it fixes and the ones it hides.
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

void main() {
  const wild = GameSetup(
    levels: ['hardRules', 'medium'],
    styles: ['turtle', null],
    fogOfWar: true,
    citySpacing: CitySpacing.wide,
    events: EventFrequency.wild,
    sky: EventFrequency.wild,
  );

  Scenario withPolicy(SetupPolicy policy, {StartKind? start}) => Scenario(
        id: 'policy_test',
        title: 'Policy test',
        start: start ?? const SiteStart(mapId: Maps.europe, regions: Maps.europeModern, defaultFaction: 'DEU', cities: CityCount.byStrength([], otherwise: 5)),
        setup: policy,
      );

  group('SetupPolicy', () {
    test('the free policy leaves a set-up as it is', () {
      expect(SetupPolicy.free.enforce(wild), wild);
      expect(identical(SetupPolicy.free.enforce(wild), wild), isTrue);
    });

    test('enforce takes every fixed option from the preset and nothing else', () {
      const policy = SetupPolicy(
        preset: GameSetup(fogOfWar: false, events: EventFrequency.off, citySpacing: CitySpacing.normal),
        fixed: {SetupOption.fogOfWar, SetupOption.events},
      );
      final enforced = policy.enforce(wild);
      expect(enforced.fogOfWar, isFalse);
      expect(enforced.events, EventFrequency.off);
      // The rest stays what the player chose (the spacing is in the preset but not fixed).
      expect(enforced.citySpacing, CitySpacing.wide);
      expect(enforced.sky, EventFrequency.wild);
      expect(enforced.levels, wild.levels);
    });

    test('does not mind being enforced twice', () {
      const policy = SetupPolicy(preset: GameSetup(events: EventFrequency.off), fixed: {SetupOption.events});
      expect(policy.enforce(policy.enforce(wild)), policy.enforce(wild));
    });
  });

  group('Scenario', () {
    test('resolves a set-up through its policy: a fixed option has the preset value whatever the screen says', () {
      final scenario = withPolicy(const SetupPolicy(preset: GameSetup(fogOfWar: false), fixed: {SetupOption.fogOfWar}));
      final plan = scenario.resolve(wild, faction: 'FRA') as SitePlan;
      expect(plan.setup.fogOfWar, isFalse);
      expect(plan.setup.events, wild.events, reason: 'the others are the player\'s');
      expect(plan.setup.citySpacing, CitySpacing.close, reason: 'a start at sites has no city spacing');
      expect(plan.factionId, 'FRA');
    });

    test('the free game and Europe 2020 have a free policy', () {
      expect(Scenario.free.setup, same(SetupPolicy.free));
      expect(europe2020.setup.fixed, isEmpty);
      expect(europe2020.setup.hidden, isEmpty);
      final plan = europe2020.resolve(wild, faction: 'POL') as SitePlan;
      expect(plan.setup, wild.copyWith(citySpacing: CitySpacing.close));
    });

    test('a start at sites hides what it cannot use, a circle start only what the policy hides', () {
      expect(withPolicy(SetupPolicy.free).hiddenOptions, {SetupOption.rivals, SetupOption.distance, SetupOption.worldStyle, SetupOption.citySpacing});
      expect(withPolicy(const SetupPolicy(hidden: {SetupOption.events, SetupOption.sky})).hiddenOptions,
          {SetupOption.rivals, SetupOption.distance, SetupOption.worldStyle, SetupOption.citySpacing, SetupOption.events, SetupOption.sky});
      expect(Scenario.free.hiddenOptions, isEmpty);
      expect(withPolicy(const SetupPolicy(hidden: {SetupOption.sky}), start: const CircleStart()).hiddenOptions, {SetupOption.sky});
    });
  });
}
