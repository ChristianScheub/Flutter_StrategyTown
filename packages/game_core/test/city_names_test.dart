// A city gets its name once and keeps it as long as it stands (rules/city_names.dart).
import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_core/testing/city_area.dart' show land, pos;

/// Founds a city of the player with a new settler on [x], [y], by the command of the game.
GameState found(GameState s, int x, int y) {
  final settler = UnitFactory.createUnit(UnitType.settler, pos(x, y), ownerID: 'player');
  final r = executeCommand(s.copyWith(units: [...s.units, settler]), FoundCity('player', settler.id));
  expect(r.ok, isTrue, reason: '${r.error}');
  return r.state;
}

String idAt(GameState s, int x, int y) => s.buildings.firstWhere((b) => b.position == pos(x, y)).id;
String nameAt(GameState s, int x, int y) => CityArea.of(s).nameOf(idAt(s, x, y));
Building cityAt(GameState s, int x, int y) => s.buildings.firstWhere((b) => b.position == pos(x, y));

GameState reloaded(GameState s) => GameState.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);

void main() {
  setUp(() => GameRng.seed(1));

  // (0, 0) and (10, 10) are given the same name of the list, so the younger city takes the next one.
  GameState twins() => found(found(land(), 0, 0), 10, 10);

  test('a city keeps its name when an older city with the same name is torn down', () {
    final s = twins();
    expect(nameAt(s, 0, 0), 'Riverford');
    expect(nameAt(s, 10, 10), 'Eastmarsh');
    final after = s.withoutBuilding(cityAt(s, 0, 0));
    expect(nameAt(after, 10, 10), 'Eastmarsh');
  });

  test('a new city takes a name no standing city has, also one that became free', () {
    final s = twins();
    final after = found(s.withoutBuilding(cityAt(s, 0, 0)), -10, -10);
    expect(nameAt(after, 10, 10), 'Eastmarsh');
    expect(nameAt(after, -10, -10), 'Riverford');
  });

  test('the name is saved with the city and survives loading', () {
    final s = twins();
    final after = reloaded(s.withoutBuilding(cityAt(s, 0, 0)));
    expect(nameAt(after, 10, 10), 'Eastmarsh');
  });

  test('a save without names gets the names its cities show today, and keeps them', () {
    final json = jsonDecode(jsonEncode(twins().toJson())) as Map<String, dynamic>;
    for (final b in json['buildings'] as List<dynamic>) {
      (b as Map<String, dynamic>).remove('cityName');
    }
    final loaded = GameState.fromJson(json);
    expect(nameAt(loaded, 0, 0), 'Riverford');
    expect(nameAt(loaded, 10, 10), 'Eastmarsh');
    expect(nameAt(loaded.withoutBuilding(cityAt(loaded, 0, 0)), 10, 10), 'Eastmarsh');
  });

  test('a captured city keeps its name', () {
    final s = twins();
    final taken = CityFall.take(s, idAt(s, 10, 10), 'ai_player');
    expect(cityAt(taken, 10, 10).ownerID, 'ai_player');
    expect(nameAt(taken.withoutBuilding(cityAt(taken, 0, 0)), 10, 10), 'Eastmarsh');
    expect(taken.events.captures.single.cityName, 'Eastmarsh');
  });

  test('a city keeps its name when it grows, shrinks or is handed on', () {
    final s = twins();
    final old = cityAt(s, 10, 10);
    for (final b in [old.upgrade(), BuildRules.atLevel(old.upgrade().upgrade(), 2), old.copyWith(ownerID: 'ai_player')]) {
      final changed = s.copyWith(buildings: [for (final c in s.buildings) c.id == old.id ? b : c]);
      expect(nameAt(changed.withoutBuilding(cityAt(changed, 0, 0)), 10, 10), 'Eastmarsh');
    }
  });

  test('a player who remembers a city through the fog remembers it by its name', () {
    final s = twins();
    final json = jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>;
    for (final b in json['buildings'] as List<dynamic>) {
      (b as Map<String, dynamic>).remove('cityName');
    }
    json['fogOfWar'] = true;
    json['fogMemory'] = {
      'ai_player': {idAt(s, 10, 10): {'round': 1, 'building': cityAt(s, 10, 10).toJson()..remove('cityName')}},
    };
    final loaded = GameState.fromJson(json);
    final seen = loaded.fogMemory['ai_player']!.buildings.values.single.building as CityCenter;
    expect(seen.cityName, 'Eastmarsh');
  });

  test('the name is no part of the round checksum, so games and recordings stay as they were', () {
    final named = twins();
    final json = jsonDecode(jsonEncode(named.toJson())) as Map<String, dynamic>;
    final unnamed = named.copyWith(buildings: [
      for (final b in json['buildings'] as List<dynamic>) GameState.buildingFromJson((b as Map<String, dynamic>)..remove('cityName')),
    ]);
    expect(GameRecorder.checksum(named), GameRecorder.checksum(unnamed));
    expect(GameRecorder.checksumOfText(named), GameRecorder.checksumOfText(unnamed));
  });

  test('a replay of a recording names the cities as the game did', () {
    final settlers = [for (final at in [pos(0, 0), pos(10, 10)]) UnitFactory.createUnit(UnitType.settler, at, ownerID: 'player')];
    var s = land(units: settlers);
    final recorder = GameRecorder.start(s);
    addTearDown(recorder.stop);
    for (final u in settlers) {
      s = executeCommand(s, FoundCity('player', u.id)).state;
    }
    recorder.stop();
    final replayed = GameRecorder.replay(recorder.toText()).state;
    expect([nameAt(replayed, 0, 0), nameAt(replayed, 10, 10)], [nameAt(s, 0, 0), nameAt(s, 10, 10)]);
  });
}
