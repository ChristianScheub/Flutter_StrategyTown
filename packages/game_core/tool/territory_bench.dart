import 'dart:math';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/list_changes.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:riverpod/riverpod.dart';

/// Measures what the territory costs (concept ConceptBorder.md, 11.4) on the Europe scenario: the rebuild from scratch, the
/// reuse of an earlier territory for a new list of buildings (nothing changed, one entry replaced, the pattern of the computer
/// players: a few dozen lists per round) and a world scaled up with farms to many thousand sources. It measures, it changes
/// nothing. Compile it for times that mean something:
///
///   dart compile exe tool/territory_bench.dart -o /tmp/territory_bench && /tmp/territory_bench [--rounds 50] [--scale 10000]
///   dart compile js tool/territory_bench.dart -o /tmp/territory_bench.js && node /tmp/territory_bench.js
void main(List<String> args) {
  CentralAi.install();
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final rounds = int.parse(opt('rounds', '50'));
  final scale = int.parse(opt('scale', '10000'));
  final reps = int.parse(opt('reps', '20'));

  CentralPlayers.verbose = false;
  GameRng.seed(1);
  final c = ProviderContainer();
  final outcome = c.read(gameStarterProvider).startNow(europe2020, GameSetup(levels: ['easy']), faction: 'DEU');
  if (outcome is! GameStarted) throw StateError('the start failed');
  final notifier = c.read(gameStateProvider.notifier);
  var s = c.read(gameStateProvider);
  final human = s.playerManager.humanPlayers.single;
  notifier.updateState(s.copyWith(playerManager: s.playerManager.updatePlayer(human.copyWith(type: PlayerType.ai))));
  final ctl = c.read(gameControllerProvider);

  void report(String label, GameState state) {
    print('$label: ${state.buildings.length} buildings, ${CityArea.of(state).cities.length} cities');
    // The cores come from the cached CityArea of the state (worked out once, before the timing): the rebuild is the claims alone.
    final fresh = _median(reps, () => Territory.uncached(state));
    print('   rebuild from scratch   ${fresh.toStringAsFixed(2)} ms   (claims ${Territory.uncached(state).claimedTiles} tiles)');
    Territory.of(state);
    // A new list with every entry the same object and no note: the full comparison.
    final same = _median(reps, () => Territory.of(state.copyWith(buildings: [...state.buildings])));
    print('   new list, nothing changed, no note     ${same.toStringAsFixed(3)} ms');
    // A chain of lists, each the one before with one entry replaced and noted, as a hit wall or a trained unit makes it.
    var chain = state.copyWith(buildings: [...state.buildings]);
    Territory.of(chain);
    final hinted = _median(reps, () {
      final next = [...chain.buildings];
      final i = next.length ~/ 2;
      next[i] = next[i].copyWith(currentHealth: max(1, next[i].currentHealth - 1));
      ListChanges.replaced(next, chain.buildings, [i]);
      chain = chain.copyWith(buildings: next);
      Territory.of(chain);
    });
    print('   new list, one entry replaced, noted    ${hinted.toStringAsFixed(3)} ms');
    // 36 players, each with a list of its own that follows its own chain: the territory remembers one list, so most asks
    // compare in full.
    final lists = [for (var p = 0; p < 36; p++) state.copyWith(buildings: [...state.buildings])];
    final round = _median(reps, () {
      for (var p = 0; p < 36; p++) {
        final next = [...lists[p].buildings];
        final i = (p * 37) % next.length;
        next[i] = next[i].copyWith(currentHealth: max(1, next[i].currentHealth - 1));
        ListChanges.replaced(next, lists[p].buildings, [i]);
        lists[p] = lists[p].copyWith(buildings: next);
        Territory.of(lists[p]);
      }
    });
    print('   36 players, a list each, one round      ${round.toStringAsFixed(2)} ms');
  }

  for (var t = 0; t < rounds; t++) {
    ctl.endTurn();
  }
  s = c.read(gameStateProvider);
  report('Europe 2020 after $rounds rounds', s);

  // Scaled up: farms of level 1 on random tiles inside the area the buildings cover.
  final rng = Random(3);
  var minX = 1 << 30, maxX = -(1 << 30), minY = 1 << 30, maxY = -(1 << 30);
  for (final b in s.buildings) {
    minX = min(minX, b.position.x);
    maxX = max(maxX, b.position.x);
    minY = min(minY, b.position.y);
    maxY = max(maxY, b.position.y);
  }
  final owners = s.activePlayerIds.toList();
  final more = <Building>[...s.buildings];
  while (more.length < scale) {
    more.add(Building.create(BuildingType.farm, Position(x: minX + rng.nextInt(maxX - minX + 1), y: minY + rng.nextInt(maxY - minY + 1)),
        ownerID: owners[rng.nextInt(owners.length)]));
  }
  report('Europe scaled to $scale sources', s.copyWith(buildings: more));
}

/// The median in milliseconds of [reps] runs of [run].
double _median(int reps, void Function() run) {
  final times = <double>[];
  for (var i = 0; i < reps; i++) {
    final w = Stopwatch()..start();
    run();
    times.add(w.elapsedMicroseconds / 1000);
  }
  times.sort();
  return times[times.length ~/ 2];
}
