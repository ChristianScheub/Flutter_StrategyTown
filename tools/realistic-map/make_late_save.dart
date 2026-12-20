// Makes a late-game save for measuring the realistic map: computer players play a few
// hundred rounds on a generated realistic world, then the first one becomes the human
// player (`human_player_1`), so the app can load the file as a saved game and show a
// big nation (many buildings, units, walls) to look at.
//
// Usage (from the repository root):
//   (cd packages/game_core && dart pub get)
//   dart run --packages=packages/game_core/.dart_tool/package_config.json \
//     tools/realistic-map/make_late_save.dart --seed 7 --players 3 --turns 150 --out late.json
//
// Then load it in the browser with tools/realistic-map/measure/load_save.js.
import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

void main(List<String> args) {
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final seed = int.parse(opt('seed', '7'));
  final players = int.parse(opt('players', '3'));
  final turns = int.parse(opt('turns', '150'));
  final distance = StartDistance.values.firstWhere((d) => d.name == opt('distance', 'near'));
  final out = opt('out', 'late_save.json');

  TurnOrchestrator.verbose = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initAITestGame(
        aiPlayerCount: players,
        distance: distance,
        worldStyle: WorldStyle.realistic,
      );
  final ctl = c.read(gameControllerProvider);
  final watch = Stopwatch()..start();
  for (var i = 0; i < turns; i++) {
    if (c.read(gameStateProvider).isGameOver) break;
    ctl.endTurn();
    if ((i + 1) % 25 == 0) {
      final s = c.read(gameStateProvider);
      stderr.writeln('round ${s.turn}: ${watch.elapsed.inSeconds} s, buildings ${s.buildings.length}, units ${s.units.length}');
    }
  }

  final state = c.read(gameStateProvider);
  // The nation with the most buildings becomes the human one.
  final counts = <String, int>{};
  for (final b in state.buildings) {
    counts[b.ownerID] = (counts[b.ownerID] ?? 0) + 1;
  }
  final chosen = (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
  stderr.writeln('chosen $chosen with ${counts[chosen]} buildings');

  var text = jsonEncode(state.toJson());
  // Swap the chosen id with the first one, then name the first one the human player.
  const tmp = '__swap__';
  final first = state.playerManager.playerIds.first;
  if (chosen != first) {
    text = text.replaceAll('"$first"', '"$tmp"').replaceAll('"$chosen"', '"$first"').replaceAll('"$tmp"', '"$chosen"');
  }
  text = text.replaceAll('"$first"', '"${PlayerIds.human}"');
  final json = jsonDecode(text) as Map<String, dynamic>;
  final p = (json['playerManager'] as Map<String, dynamic>)['players'] as Map<String, dynamic>;
  final me = p[PlayerIds.human] as Map<String, dynamic>;
  me['type'] = 'human';
  me['name'] = 'Player';
  json['currentPlayerId'] = PlayerIds.human;
  // Look at the nation's first city.
  for (final b in json['buildings'] as List) {
    final m = b as Map<String, dynamic>;
    if (m['ownerID'] == PlayerIds.human && m['type'].toString().contains('cityCenter')) {
      json['cameraPosition'] = m['position'];
      break;
    }
  }
  File(out).writeAsStringSync(jsonEncode(json));
  stderr.writeln('wrote $out (${File(out).lengthSync()} bytes), round ${json['turn']}');
}
