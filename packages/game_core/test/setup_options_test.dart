// Every value of every option of the set-up (concept 17: "a round-trip over all
// SetupOption values: JSON, apply, enforce"): it survives JSON, and a start applies it to
// the game state, the same way for a free game and for the Europe scenario. In PR 3a the
// options became one pure apply function each and in PR 6 the enum `SetupOption` (the last group:
// what it copies); this test keeps the effect of each option fixed through that move. ("Enforce" arrives with
// `SetupPolicy` in PR 7.)
import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'support/games.dart';

GameSetup _json(GameSetup s) => GameSetup.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);

/// Expects [back] to be the set-up [original] says (same JSON, same style per opponent).
/// (`==` is not used: `copyWith` pads `styles` with nulls and the constructor does not, so two
/// set-ups that play the same can differ under `==`; see `GameSetup.styleOf`.)
void _expectSame(GameSetup back, GameSetup original) {
  expect(back.toJson(), original.toJson());
  expect([for (var i = 0; i < original.opponents; i++) back.styleOf(i)], [for (var i = 0; i < original.opponents; i++) original.styleOf(i)]);
}

void main() {
  group('every value of every option survives JSON', () {
    final settings = <String, List<GameSetup>>{
      'map size': [for (final v in MapSize.values) const GameSetup().copyWith(mapSize: v)],
      'start distance': [for (final v in StartDistance.values) const GameSetup().copyWith(distance: v)],
      'city spacing': [for (final v in CitySpacing.values) const GameSetup().copyWith(citySpacing: v)],
      'diplomacy': [for (final v in DiplomacyMode.values) const GameSetup().copyWith(diplomacy: v)],
      'world style': [for (final v in WorldStyle.values) const GameSetup().copyWith(worldStyle: v)],
      'events': [for (final v in EventFrequency.values) const GameSetup().copyWith(events: v)],
      'sky': [for (final v in EventFrequency.values) const GameSetup().copyWith(sky: v)],
      'fog of war': [const GameSetup(fogOfWar: true), const GameSetup()],
    };
    for (final e in settings.entries) {
      test(e.key, () {
        for (final s in e.value) {
          _expectSame(_json(s), s);
        }
      });
    }

    test('a setup with everything set, and a scenario with a country', () {
      const all = GameSetup(
        levels: ['hardRules', 'medium', 'easy'],
        styles: ['rusher', null, 'turtle'],
        mapSize: MapSize.large,
        distance: StartDistance.huge,
        fogOfWar: true,
        citySpacing: CitySpacing.vast,
        diplomacy: DiplomacyMode.deep,
        worldStyle: WorldStyle.classic,
        events: EventFrequency.wild,
        sky: EventFrequency.rare,
      );
      _expectSame(_json(all), all);
      const europe = GameSetup(scenario: 'europe', nation: 'POL', levels: ['mediumEnhanced'], fogOfWar: true);
      _expectSame(_json(europe), europe);
    });
  });

  group('a start applies every value of every option to the game', () {
    // The options that are fields of the game state, by what the state says after the start.
    for (final scenario in [false, true]) {
      final kind = scenario ? 'the Europe scenario' : 'a free game';
      Game start({
        bool fog = false,
        CitySpacing spacing = CitySpacing.close,
        DiplomacyMode diplomacy = DiplomacyMode.classic,
        EventFrequency events = EventFrequency.off,
        EventFrequency sky = EventFrequency.off,
      }) =>
          scenario
              ? startScenario(fog: fog, spacing: spacing, diplomacy: diplomacy, events: events, sky: sky)
              : startFree(setup: GameSetup(fogOfWar: fog, citySpacing: spacing, diplomacy: diplomacy, events: events, sky: sky));

      test('fog of war: $kind', () {
        expect(start().live.fogOfWar, isFalse);
        expect(start(fog: true).live.fogOfWar, isTrue);
      });

      test('city spacing: $kind', () {
        for (final v in CitySpacing.values) {
          expect(start(spacing: v).live.cityGap, v.gap, reason: v.name);
        }
      });

      test('diplomacy: $kind', () {
        for (final v in DiplomacyMode.values) {
          expect(start(diplomacy: v).live.diplomacyDeep, v == DiplomacyMode.deep, reason: v.name);
        }
      });

      test('events: $kind', () {
        for (final v in EventFrequency.values) {
          expect(start(events: v).live.eventFrequency, v, reason: v.name);
        }
      });

      test('the sky strikes only when events are on: $kind', () {
        for (final v in EventFrequency.values) {
          expect(start(events: EventFrequency.normal, sky: v).live.skyFrequency, v, reason: 'events on, sky ${v.name}');
          expect(start(events: EventFrequency.off, sky: v).live.skyFrequency, EventFrequency.off, reason: 'events off, sky ${v.name}');
        }
      });
    }

    test('the world style is the map of a free game (the Europe map has its own)', () {
      for (final v in WorldStyle.values) {
        expect(startFree(setup: GameSetup(worldStyle: v)).live.map.style, v, reason: v.name);
      }
      expect(startScenario().live.map.scenario, TileMap.europeScenario);
    });

    test('the start distance sets how far the players start apart (a free game)', () {
      double spread(StartDistance d) {
        final ps = startFree(setup: GameSetup(distance: d), seed: 2).live.units.where((u) => u.type == UnitType.settler).map((u) => u.position).toList();
        return ps.first.manhattanDistance(ps.last).toDouble();
      }

      expect(spread(StartDistance.far), greaterThan(spread(StartDistance.near)));
    });

    test('the map size and the number of opponents do not change the game state beyond the players', () {
      final small = startFree(setup: const GameSetup(mapSize: MapSize.small), seed: 3).live;
      final large = startFree(setup: const GameSetup(mapSize: MapSize.large), seed: 3).live;
      expect(jsonEncode(small.toJson()), jsonEncode(large.toJson()), reason: 'the map size is a view setting of the screen, not of the game');
    });
  });
  group('SetupOption copies one option and leaves the rest', () {
    // Every option away from its default, so that a copy that takes too much or too little shows.
    const other = GameSetup(
      levels: ['hardRules', 'medium', 'hard'],
      styles: ['turtle', null, 'rusher'],
      mapSize: MapSize.large,
      distance: StartDistance.far,
      fogOfWar: true,
      citySpacing: CitySpacing.wide,
      diplomacy: DiplomacyMode.deep,
      worldStyle: WorldStyle.classic,
      events: EventFrequency.wild,
      sky: EventFrequency.rare,
    );
    const base = GameSetup();
    // What is no option (the map and the faction of a scenario) is in `other` too, to see that no copy takes it.
    final otherWithIds = other.copyWith(scenario: 'europe', nation: 'FRA');

    /// What the option is in [s], as a value that `==` compares.
    Object valueOf(SetupOption o, GameSetup s) => switch (o) {
          SetupOption.rivals => [s.levels, [for (var i = 0; i < s.opponents; i++) s.styleOf(i)]],
          SetupOption.distance => s.distance,
          SetupOption.citySpacing => s.citySpacing,
          SetupOption.startZoom => s.mapSize,
          SetupOption.fogOfWar => s.fogOfWar,
          SetupOption.worldStyle => s.worldStyle,
          SetupOption.diplomacy => s.diplomacy,
          SetupOption.events => s.events,
          SetupOption.sky => s.sky,
        };

    for (final option in SetupOption.values) {
      test(option.name, () {
        final copied = option.copy(otherWithIds, base);
        for (final o in SetupOption.values) {
          expect(valueOf(o, copied), valueOf(o, o == option ? other : base), reason: '${option.name} copied: ${o.name}');
        }
        // And the other way round: nothing of the set-up that is not an option is touched.
        expect(copied.scenario, base.scenario);
        expect(copied.nation, base.nation);
      });
    }

    test('all of them together make the set-up', () {
      var all = base;
      for (final o in SetupOption.values) {
        all = o.copy(other, all);
      }
      expect(all.toJson(), other.toJson());
    });
  });
}
