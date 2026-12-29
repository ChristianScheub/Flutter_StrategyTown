// A real save from before the missions were rebuilt: its computer sides still follow the old script, which is gone.
// It is refused with a message, and it is neither deleted nor written over.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/services/storage/save_codec.dart';
import 'package:flutter_city_frontend/services/storage/save_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Frederick's first mission, as the app of commit 8e4f6945 saved it at its start.
final _old = File('test/storage/fixtures/frederick_01_before_rebuild.save').readAsStringSync();

void main() {
  setUpAll(Campaign.install);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SaveGameService.lastLoadProblem = null;
  });

  test('its old roles can still be read', () {
    final json = SaveGameService.decodeSharingStrings(SaveCodec.unpack(_old)) as Map<String, dynamic>;
    expect(GameState.fromJson(json).scenario!.seats.values.toSet(), {SeatRole.guard, SeatRole.assault});
  });

  test('it is not loaded, says that the mission was rebuilt and stays as it was', () async {
    final store = await SaveStore.instance();
    await store.write('game_save_1', _old);
    await store.writeList('game_save_list', [
      jsonEncode({'key': 'game_save_1', 'name': 'old', 'timestamp': '2026-01-01T10:00:00'}),
    ]);
    expect(await SaveGameService.loadGame('game_save_1'), isNull);
    expect(SaveGameService.lastLoadProblem, LoadProblem.removedMission);
    expect(SaveGameService.loadMessage('failed'),
        'This mission was rebuilt, so this save no longer loads. Start it again.');
    expect(await store.read('game_save_1'), _old);
  });
}
