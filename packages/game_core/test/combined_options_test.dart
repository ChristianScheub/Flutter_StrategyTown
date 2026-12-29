import 'dart:convert';
import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';
import 'package:game_ai/internals.dart';

/// The start options of the new-game screen used together: near start, a city
/// gap of 12, three computer players on Medium.
void main() {
  CentralAi.install();
  test('near start, city gap 12 run through 150 rounds', () {
    GameRng.seed(5);
    CentralPlayers.verbose = false;
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 3, distance: StartDistance.near, cityGap: 12);
    final notifier = c.read(gameStateProvider.notifier);
    for (final id in c.read(gameStateProvider).playerManager.playerIds.toList()) {
      notifier.setAiPlayerProfile(id, AiDifficulty.medium.profile);
    }
    expect(c.read(gameStateProvider).cityGap, 12);
    final ctl = c.read(gameControllerProvider);
    var deeds = 0;
    for (var t = 0; t < 150; t++) {
      if (c.read(gameStateProvider).isGameOver) break;
      ctl.endTurn();
      // Incidents run out after some rounds: look at them as they come.
      deeds = max(deeds, c.read(gameStateProvider).diplomacy.incidents.length);
    }
    final end = c.read(gameStateProvider);
    final centres = end.buildings.where((b) => b.type == BuildingType.cityCenter).toList();
    expect(centres.length, greaterThan(3), reason: 'they still settle');
    for (var i = 0; i < centres.length; i++) {
      for (var j = i + 1; j < centres.length; j++) {
        expect(centres[i].position.manhattanDistance(centres[j].position), greaterThanOrEqualTo(12));
      }
    }
    expect(deeds, greaterThan(0), reason: 'deeds were recorded');
    // The option and the incidents survive a save.
    final back = GameState.fromJson(jsonDecode(jsonEncode(end.toJson())) as Map<String, dynamic>);
    expect(back.cityGap, 12);
    expect(back.diplomacy.incidents.length, end.diplomacy.incidents.length);
  }, timeout: const Timeout(Duration(minutes: 10)));

  test('setup and state JSON hold the city spacing, and old saves load, also those with the removed diplomacy switch', () {
    const setup = GameSetup(citySpacing: CitySpacing.wide);
    final j = setup.toJson();
    expect(j['citySpacing'], 'wide');
    expect(j.containsKey('diplomacy'), isFalse);
    expect(GameSetup.fromJson(j), setup);
    expect(GameSetup.fromJson({...j, 'diplomacy': 'classic'}), setup);
    expect(GameSetup.fromJson({...j, 'diplomacy': 'deep'}), setup);
    expect(GameSetup.fromJson({'levels': ['easy']}).citySpacing, CitySpacing.close);
    final s = GameState.empty().copyWith(cityGap: 12);
    final sj = jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>;
    expect(sj['cityGap'], 12);
    expect(sj.containsKey('diplomacyDeep'), isFalse);
    expect(GameState.fromJson(sj).cityGap, 12);
    expect(jsonEncode(GameState.fromJson({...sj, 'diplomacyDeep': true}).toJson()), jsonEncode(GameState.fromJson(sj).toJson()));
    sj.remove('cityGap');
    expect(GameState.fromJson(sj).cityGap, 0);
  });
}
