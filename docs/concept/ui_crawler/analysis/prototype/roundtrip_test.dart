// Does a game come back from a save as it was? A universal check: it covers new state fields without being told.
import 'dart:convert';

import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

void diff(Object? a, Object? b, String at, List<String> out) {
  if (out.length > 5) return;
  if (a is Map && b is Map) {
    for (final k in {...a.keys, ...b.keys}) {
      diff(a[k], b[k], '$at.$k', out);
    }
  } else if (a is List && b is List && a.length == b.length) {
    for (var i = 0; i < a.length; i++) {
      diff(a[i], b[i], '$at[$i]', out);
    }
  } else if (a != b) {
    out.add('$at differs');
  }
}

void main() {
  Campaign.install();
  for (final scenario in [null, ...ScenarioCatalog.all, ...Campaign.missions]) {
    test('save and load: ${scenario?.id ?? 'free game'}', () async {
      SharedPreferences.setMockInitialValues({});
      TurnOrchestrator.verbose = false;
      GameRng.seed(3);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      if (scenario == null) {
        c.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: const GameSetup(levels: ['medium', 'medium']));
      } else {
        expect(c.read(gameStarterProvider).startNow(scenario, const GameSetup(levels: ['easy'])), isA<GameStarted>());
      }
      for (var i = 0; i < 5; i++) {
        c.read(gameControllerProvider).endTurn();
      }
      final state = c.read(gameStateProvider);
      expect(await SaveGameService.saveGame(state, name: 'x'), isTrue);
      final loaded = await SaveGameService.loadGame(((await SaveGameService.getSaveList()).first['key'] ?? '') as String);
      expect(loaded, isNotNull);
      final differences = <String>[];
      diff(jsonDecode(jsonEncode(state.toJson())), jsonDecode(jsonEncode(loaded!.toJson())), 'state', differences);
      expect(differences, isEmpty);
    });
  }
}
