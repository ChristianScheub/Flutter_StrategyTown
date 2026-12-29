import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

import 'package:game_ai/internals.dart';
import 'package:game_core/testing/city_area.dart' show city, land, pos;

void main() {
  CentralAi.install();
  setUp(() => GameRng.seed(1));

  group('the distance between cities', () {
    Unit settler(int x, int y, {String owner = 'player'}) => UnitFactory.createUnit(UnitType.settler, pos(x, y), ownerID: owner);

    test('without a gap only the land of a city is closed to a new city', () {
      final s = land(buildings: [city(0, 0)], units: [settler(6, 0)]);
      expect(s.cityGap, 0);
      expect(BuildRules.foundCity(s, 'player', s.units.first.id).ok, isTrue);
    });

    test('with a gap of 12 a city needs 12 tiles from every city centre, its own or not', () {
      for (final (x, ok) in [(6, false), (11, false), (12, true), (20, true)]) {
        final s = land(buildings: [city(0, 0)], units: [settler(x, 0)]).copyWith(cityGap: 12);
        final r = BuildRules.foundCity(s, 'player', s.units.first.id);
        expect(r.ok, ok, reason: 'x=$x');
        if (!ok) expect(r.error, ActionError.cityGap);
      }
      // A foreign city counts too; |dx| + |dy| is the distance, so a diagonal is far.
      final theirs = land(buildings: [city(0, 0, owner: 'ai_player')], units: [settler(7, 4)]).copyWith(cityGap: 12);
      expect(BuildRules.foundCity(theirs, 'player', theirs.units.first.id).error, ActionError.cityGap);
      final diagonal = land(buildings: [city(0, 0, owner: 'ai_player')], units: [settler(7, 5)]).copyWith(cityGap: 12);
      expect(BuildRules.foundCity(diagonal, 'player', diagonal.units.first.id).ok, isTrue);
    });

    test('the land of a city still answers first', () {
      final s = land(buildings: [city(0, 0)], units: [settler(2, 0)]).copyWith(cityGap: 12);
      expect(BuildRules.foundCity(s, 'player', s.units.first.id).error, ActionError.tooCloseToCity);
    });

    test('the gap is saved with the game and an old save without it loads with none', () {
      final s = land().copyWith(cityGap: 9);
      final json = jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>;
      expect(GameState.fromJson(json).cityGap, 9);
      expect(land().toJson().containsKey('cityGap'), isFalse, reason: 'the default adds nothing to a save');
      json.remove('cityGap');
      expect(GameState.fromJson(json).cityGap, 0);
    });
  });

  group('the setup', () {
    test('keeps the spacing in JSON and loads an old setup as Close', () {
      const setup = GameSetup(distance: StartDistance.huge, citySpacing: CitySpacing.wide);
      expect(GameSetup.fromJson(setup.toJson()), setup);
      expect(GameSetup.fromJson({'levels': ['easy']}).citySpacing, CitySpacing.close);
      expect(const GameSetup().toJson().containsKey('citySpacing'), isFalse);
    });

    test('the spacing and the start distance only grow', () {
      expect([for (final c in CitySpacing.values) c.gap], [0, 9, 12, 16]);
      final radii = [for (final d in StartDistance.values) d.radius];
      expect(radii, [...radii]..sort());
      expect(StartDistance.huge.radius, 70);
    });
  });

  group('computer players', () {
    test('keep the gap when they settle (two players, 120 rounds)', () {
      CentralPlayers.verbose = false;
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 2, distance: StartDistance.near, cityGap: 12);
      final notifier = c.read(gameStateProvider.notifier);
      final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
      for (final id in ids) {
        notifier.setAiPlayerProfile(id, AiDifficulty.medium.profile);
      }
      expect(c.read(gameStateProvider).cityGap, 12);
      final ctl = c.read(gameControllerProvider);
      for (var t = 0; t < 120; t++) {
        ctl.endTurn();
      }
      final centres = c.read(gameStateProvider).buildings.where((b) => b.type == BuildingType.cityCenter).toList();
      expect(centres.length, greaterThan(2), reason: 'they still settle');
      for (var i = 0; i < centres.length; i++) {
        for (var j = i + 1; j < centres.length; j++) {
          expect(centres[i].position.manhattanDistance(centres[j].position), greaterThanOrEqualTo(12));
        }
      }
    }, timeout: const Timeout(Duration(minutes: 3)));
  });
}
