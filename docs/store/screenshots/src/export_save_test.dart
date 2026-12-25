// Writes the browser storage of two seeded, well-developed games for the store screenshots (shoot.mjs):
// "realm" looks at the player's largest city, "front" at the spot where the player's army meets an enemy at war.
// The players are named as the app names them in a free game. capture.sh copies this file into
// flutter_app/test/screenshots/ for the run.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/services/storage/save_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'scenario.dart';

const me = 'ai_player_1';

GameState named(GameState s) {
  final players = Map<String, Player>.of(withHuman(s, me).playerManager.players);
  var computer = 0;
  for (final p in players.values.toList()) {
    if (p.id == me) {
      players[p.id] = p.copyWith(name: 'Player');
    } else {
      computer++;
      players[p.id] = p.copyWith(name: computer == 1 ? 'Computer' : 'Computer $computer');
    }
  }
  return s.copyWith(playerManager: PlayerManager(players: players));
}

int gap(Position a, Position b) {
  final dx = (a.x - b.x).abs(), dy = (a.y - b.y).abs();
  return dx > dy ? dx : dy;
}

/// The player's fighting unit that has the most enemies at war close by, and how many.
(Unit?, int) front(GameState s) {
  Unit? best;
  var most = 0;
  final enemies = [
    for (final u in s.units)
      if (u.ownerID != me && s.diplomacy.status(me, u.ownerID) == DiplomaticStatus.war) u
  ];
  for (final u in s.units) {
    if (u.ownerID != me || u.attackValue == 0) continue;
    final near = enemies.where((e) => gap(e.position, u.position) <= 3).length;
    if (near > most) (best, most) = (u, near);
  }
  return (best, most);
}

Future<void> write(GameState state, String file) async {
  SharedPreferences.setMockInitialValues({});
  SaveStore.pinned = const PrefsSaveStore();
  expect(await SaveGameService.saveGame(state, name: 'Quick Save'), isTrue);
  final prefs = await SharedPreferences.getInstance();
  File(file).writeAsStringSync(jsonEncode({for (final k in prefs.getKeys()) 'flutter.$k': jsonEncode(prefs.get(k))}));
}

void main() {
  test('export', () async {
    const out = String.fromEnvironment('OUT');
    final realm = named(diplomacyGame(seed: 5, rounds: 100));
    await write(realm, '$out/realm.json');

    // The first of a few seeded games in which the armies stand face to face.
    (GameState, Unit, int)? war;
    for (var seed = 1; seed <= 12 && (war == null || war.$3 < 6); seed++) {
      for (final rounds in [90, 120]) {
        final s = diplomacyGame(seed: seed, rounds: rounds);
        if (s.isGameOver) continue;
        final (unit, count) = front(s);
        if (unit != null && count > (war?.$3 ?? 0)) war = (s, unit, count);
      }
    }
    final (state, unit, count) = war!;
    await write(named(state).copyWith(cameraPosition: unit.position), '$out/front.json');
    // ignore: avoid_print
    print('front: ${unit.runtimeType} at ${unit.position} against $count, round ${state.turn}');
  }, timeout: const Timeout(Duration(minutes: 20)));
}
