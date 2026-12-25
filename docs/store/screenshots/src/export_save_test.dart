// Writes the browser storage of a seeded, well-developed game for the store screenshots (shoot.mjs).
// capture.sh copies this file into flutter_app/test/screenshots/ for the run.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/services/storage/save_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'scenario.dart';

void main() {
  test('export', () async {
    const rounds = int.fromEnvironment('ROUNDS', defaultValue: 120);
    const seed = int.fromEnvironment('SEED', defaultValue: 5);
    SharedPreferences.setMockInitialValues({});
    SaveStore.pinned = const PrefsSaveStore();
    final state = withHuman(diplomacyGame(seed: seed, rounds: rounds), 'ai_player_1');
    expect(await SaveGameService.saveGame(state, name: 'Quick Save'), isTrue);
    final prefs = await SharedPreferences.getInstance();
    final storage = {for (final k in prefs.getKeys()) 'flutter.$k': jsonEncode(prefs.get(k))};
    File(const String.fromEnvironment('OUT')).writeAsStringSync(jsonEncode(storage));
    // ignore: avoid_print
    print('round ${state.turn}, cities ${state.buildings.where((b) => b.ownerID == 'ai_player_1' && b.type.name == 'cityCenter').length}, over ${state.isGameOver}');
  }, timeout: const Timeout(Duration(minutes: 20)));
}
