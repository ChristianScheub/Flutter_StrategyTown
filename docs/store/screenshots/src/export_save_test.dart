// Writes the browser storage of two seeded, well-developed games for the store screenshots (shoot.mjs):
// "realm" looks at the player's largest city, "front" at the spot where the player's army meets an enemy at war.
// The players are named as the app names them in a free game. capture.sh copies this file into
// flutter_app/test/screenshots/ for the run.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_city_frontend/services/storage/save_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../packages/game_scenarios/test/support/bot.dart';
import '../../../packages/game_scenarios/test/support/solutions_hannibal.dart';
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

/// The header shows the running research; on a phone only a short name is not cut off. One university keeps working,
/// on a technology with a short name in both languages.
GameState shortResearch(GameState s, String player) {
  final research = s.researchOf(player);
  const short = ['trade', 'radar', 'flight', 'drill', 'masonry', 'writing', 'archery', 'tools', 'milling'];
  final tech = short.firstWhere((t) => !research.completed.contains(t), orElse: () => 'trade');
  final university = research.active.keys.firstOrNull ?? 'university';
  return s.copyWith(research: {...s.research, player: research.copyWith(active: {university: ActiveResearch(tech, 2)})});
}

/// The medieval Europe scenario, every realm played by the computer for [rounds] rounds, then taken over as France and
/// seen at its city with the most water around it.
Future<GameState> europe(int rounds) async {
  GameRng.seed(5);
  TurnOrchestrator.verbose = false;
  final c = ProviderContainer(overrides: [
    mapBytesLoaderProvider.overrideWithValue((key) async => File(key.replaceFirst(RegExp(r'^packages/[^/]+/'), '')).readAsBytesSync()),
  ]);
  final start = europeMedieval.start as SiteStart;
  await Maps.ensureLoaded(start.mapId, layerId: start.regions, loader: c.read(mapBytesLoaderProvider));
  expect(c.read(gameStarterProvider).startNow(europeMedieval, europeMedieval.setup.preset, faction: 'FRA'), isA<GameStarted>());
  final human = c.read(gameStateProvider).currentPlayerId;
  final notifier = c.read(gameStateProvider.notifier);
  for (final id in c.read(gameStateProvider).playerManager.playerIds) {
    notifier.setAiPlayerProfile(id, AiDifficulty.medium.profile);
  }
  for (var i = 0; i < rounds && !c.read(gameStateProvider).isGameOver; i++) {
    c.read(gameControllerProvider).endTurn();
  }
  final s = c.read(gameStateProvider);
  c.dispose();
  int water(Position p) {
    var n = 0;
    for (var dx = -4; dx <= 4; dx++) {
      for (var dy = -4; dy <= 4; dy++) {
        if (s.map.getTileAt(p.x + dx, p.y + dy).type == TileType.water) n++;
      }
    }
    return n;
  }

  // A coast, not the open sea: water on about a third of the view.
  int score(Position p) => -(water(p) - 27).abs();
  final towns = s.buildings.where((b) => b.ownerID == human && b.type == BuildingType.cityCenter).toList();
  final town = towns.reduce((a, b) => score(a.position) >= score(b.position) ? a : b);
  // ignore: avoid_print
  print('europe: round ${s.turn}, ${towns.length} towns, water ${water(town.position)} at ${town.position}');
  return shortResearch(s, human).copyWith(cameraPosition: town.position);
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
    // Chapter 7 done up to its finale, as the chapter card shows it.
    Campaign.install();
    final stars = {
      for (final c in Campaign.chapters)
        for (final m in c.missions)
          if (c.id != 'ww1' && c.id != 'ww2' && c.id != 'modern' && m.id != 'napoleon_10') m.id: 2
    };
    // The great battle of chapter 3 (Cannae) is played by its test player, and saved in the round in which the most troops
    // stand face to face, the camera in the thick of it.
    GameRng.seed(5);
    TurnOrchestrator.verbose = false;
    final bot = Bot('hannibal_10');
    final player = hannibalSolutions['hannibal_10']!();
    var cannae = bot.state;
    var middle = const Position(x: 0, y: 0);
    var most = 0;
    bot.play((b) {
      final s = b.state;
      final foes = [for (final u in s.units) if (DiplomacyRules.atWar(s, b.me, u.ownerID)) u.position];
      final ours = [for (final u in s.units) if (u.ownerID == b.me) u.position];
      for (final at in ours) {
        final close = ours.where((p) => gap(p, at) <= 3).length;
        final against = foes.where((p) => gap(p, at) <= 3).length;
        final touching = ours.where((p) => gap(p, at) <= 3 && foes.any((f) => gap(f, p) <= 1)).length;
        final score = min(close, against) * 2 + touching * 3;
        if (score > most) (cannae, middle, most) = (s, at, score);
      }
      player(b);
    }, rounds: 90);
    // ignore: avoid_print
    print('cannae: round ${cannae.turn}, camera ${middle.x},${middle.y}, score $most');
    for (final lang in ['de', 'en']) {
      await write(cannae.copyWith(cameraPosition: middle), '$out/cannae_$lang.json');
      File('$out/campaign_$lang.json').writeAsStringSync(jsonEncode({
        'flutter.setting_campaign_stars': jsonEncode(jsonEncode(stars)),
        'flutter.setting_campaign_chapter': jsonEncode('napoleon'),
      }));
    }
    final old = await europe(40);
    for (final lang in ['de', 'en']) {
      await write(old, '$out/europe_$lang.json');
    }
    final played = diplomacyGame(seed: 5, rounds: 100);
    // The camera on the player's densest town: most buildings within three tiles.
    final own = played.buildings.where((b) => b.ownerID == me).toList();
    int around(Position p) => own.where((b) => gap(b.position, p) <= 3).length;
    final town = own.where((b) => b.type == BuildingType.cityCenter).reduce((a, b) => around(a.position) >= around(b.position) ? a : b);
    final realm = played.copyWith(cameraPosition: town.position);
    for (final lang in ['de', 'en']) {
      await write(named(shortResearch(realm, me), lang), '$out/realm_$lang.json');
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
      await write(named(shortResearch(state, me), lang).copyWith(cameraPosition: unit.position), '$out/front_$lang.json');
    }
    // ignore: avoid_print
    print('front: ${unit.runtimeType} at ${unit.position} score $score, round ${state.turn}');
  }, timeout: const Timeout(Duration(minutes: 20)));
}
