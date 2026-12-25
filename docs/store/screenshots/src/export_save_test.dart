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

/// The names the free game gives its computer players (leaders of history), as the app writes them in [lang].
List<String> computerNames(String lang) {
  final all = jsonDecode(File('assets/i18n/translations.json').readAsStringSync()) as Map<String, dynamic>;
  final names = (all[lang] as Map<String, dynamic>)['leader'] as Map<String, dynamic>;
  return [for (final id in ['richard', 'leonidas', 'ramses']) names[id] as String];
}

GameState named(GameState s, String lang) {
  final names = computerNames(lang);
  final players = Map<String, Player>.of(withHuman(s, me).playerManager.players);
  var computer = 0;
  for (final p in players.values.toList()) {
    if (p.id == me) {
      players[p.id] = p.copyWith(name: 'Player');
    } else {
      computer++;
      players[p.id] = p.copyWith(name: names[computer - 1]);
    }
  }
  return s.copyWith(playerManager: PlayerManager(players: players));
}

int gap(Position a, Position b) {
  final dx = (a.x - b.x).abs(), dy = (a.y - b.y).abs();
  return dx > dy ? dx : dy;
}

/// The player's troop that stands next to an enemy at war and outnumbers it most, so that an attack is worth
/// showing: one of its units and the score (own troop against the weakest neighbouring enemy troop).
(Unit?, double) front(GameState s) {
  final troops = <(Position, String), List<Unit>>{};
  for (final u in s.units) {
    if (u.attackValue > 0) troops.putIfAbsent((u.position, u.ownerID), () => []).add(u);
  }
  Unit? best;
  var most = 0.0;
  for (final MapEntry(key: (at, owner), value: own) in troops.entries) {
    if (owner != me || own.length < 8) continue;
    final strength = own.fold<int>(0, (sum, u) => sum + u.attackValue);
    for (final MapEntry(key: (there, other), value: enemy) in troops.entries) {
      if (other == me || s.diplomacy.status(me, other) != DiplomaticStatus.war || gap(at, there) != 1) continue;
      final score = strength / enemy.fold<int>(0, (sum, u) => sum + u.currentHealth);
      if (score > most) (best, most) = (own.first, score);
    }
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
    final played = diplomacyGame(seed: 5, rounds: 100);
    // The camera on the player's densest town: most buildings within three tiles.
    final own = played.buildings.where((b) => b.ownerID == me).toList();
    int around(Position p) => own.where((b) => gap(b.position, p) <= 3).length;
    final town = own.where((b) => b.type == BuildingType.cityCenter).reduce((a, b) => around(a.position) >= around(b.position) ? a : b);
    final realm = played.copyWith(cameraPosition: town.position);
    for (final lang in ['de', 'en']) {
      await write(named(realm, lang), '$out/realm_$lang.json');
    }

    // Of a few seeded games, the one with the most promising attack.
    (GameState, Unit, double)? war;
    for (var seed = 1; seed <= 16; seed++) {
      for (final rounds in [80, 100, 120]) {
        final s = diplomacyGame(seed: seed, rounds: rounds);
        if (s.isGameOver) continue;
        final (unit, score) = front(s);
        if (unit != null && score > (war?.$3 ?? 0)) war = (s, unit, score);
      }
    }
    final (state, unit, score) = war!;
    for (final lang in ['de', 'en']) {
      await write(named(state, lang).copyWith(cameraPosition: unit.position), '$out/front_$lang.json');
    }
    // ignore: avoid_print
    print('front: ${unit.runtimeType} at ${unit.position} score $score, round ${state.turn}');
  }, timeout: const Timeout(Duration(minutes: 20)));
}
