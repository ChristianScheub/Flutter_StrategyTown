/// How well does a turtle wall itself in? Plays games and reports every
/// [--every] rounds, for each player whose seat has the turtle style, how many
/// of its city groups (cities that lie near each other) stand inside a ring of
/// walls that is closed on the map, how many walls and towers it has built and
/// when the first ring was closed.
///
///   dart run tool/fort_probe.dart [--levels hardRules@turtle,hardRules]
///       [--seed 100001] [--rounds 300] [--every 50] [--distance far]
///
/// Several seeds in a row: `--seeds 100001,100002,100003` (a summary at the end).
library;

import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/fortify_module.dart';
import 'package:game_core/src/agents/rule_based/ring_planner.dart';
import 'package:riverpod/riverpod.dart';

import 'player_spec.dart';

/// The cities of [id] in groups, the way the turtle forms its rings.
List<List<Building>> groupsOf(GameState state, String id) {
  final cities = [for (final b in state.buildings) if (b.ownerID == id && b.type == BuildingType.cityCenter) b];
  final out = <List<Building>>[];
  final done = <Building>{};
  for (final a in cities) {
    if (done.contains(a)) continue;
    final group = [a];
    done.add(a);
    for (var i = 0; i < group.length; i++) {
      for (final b in cities) {
        if (!done.contains(b) && group[i].position.manhattanDistance(b.position) <= FortifyModule.groupGap) {
          done.add(b);
          group.add(b);
        }
      }
    }
    out.add(group);
  }
  return out;
}

class Result {
  int firstClosed = -1;
  int closedAtEnd = 0, groupsAtEnd = 0, citiesInside = 0, citiesAtEnd = 0, walls = 0, towers = 0;
}

Result play(List<String> levels, int seed, int rounds, int every, StartDistance distance, {bool quiet = false}) {
  TurnOrchestrator.verbose = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: levels.length, distance: distance);
  final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
  final notifier = c.read(gameStateProvider.notifier);
  for (var i = 0; i < ids.length; i++) {
    notifier.setAiPlayerProfile(ids[i], parsePlayerSpec(levels[i]));
  }
  notifier.setFogOfWar(true);
  notifier.setDiplomacyDeep(true);
  final controller = c.read(gameControllerProvider);
  final turtles = [for (var i = 0; i < ids.length; i++) if (levels[i].endsWith('@turtle')) ids[i]];
  final result = Result();
  var state = c.read(gameStateProvider);
  for (var i = 0; i < rounds && !state.isGameOver; i++) {
    controller.endTurn();
    state = c.read(gameStateProvider);
    final report = state.turn % every == 0 || state.isGameOver || i == rounds - 1;
    // Cheap enough to ask every 10 rounds.
    if (!report && (state.turn % 10 != 0 || result.firstClosed >= 0)) continue;
    for (final id in turtles) {
      final groups = groupsOf(state, id);
      final closed = [for (final g in groups) if (RingPlanner.isClosed(state, id, g)) g];
      if (closed.isNotEmpty && result.firstClosed < 0) result.firstClosed = state.turn;
      if (report) {
        final mine = state.buildings.where((b) => b.ownerID == id).toList();
        result
          ..groupsAtEnd = groups.length
          ..closedAtEnd = closed.length
          ..citiesAtEnd = groups.fold(0, (a, g) => a + g.length)
          ..citiesInside = closed.fold(0, (a, g) => a + g.length)
          ..walls = mine.where((b) => b.type == BuildingType.wall).length
          ..towers = mine.where((b) => b.type == BuildingType.defensiveTower).length;
        if (!quiet) {
          stdout.writeln('round ${state.turn} $id: cities ${result.citiesAtEnd} in ${groups.length} groups, '
              'closed rings ${closed.length} (${result.citiesInside} cities inside), walls ${result.walls}, towers ${result.towers}'
              '${result.firstClosed >= 0 ? ', first ring closed in round ${result.firstClosed}' : ''}');
        }
      }
    }
  }
  return result;
}

void main(List<String> args) {
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final levels = opt('levels', 'hardRules@turtle,hardRules').split(',');
  final seeds = opt('seeds', opt('seed', '100001')).split(',').map(int.parse).toList();
  final rounds = int.parse(opt('rounds', '300'));
  final every = int.parse(opt('every', '50'));
  final distance = StartDistance.values.byName(opt('distance', 'far'));
  final results = <int, Result>{};
  for (final seed in seeds) {
    stdout.writeln('--- seed $seed');
    results[seed] = play(levels, seed, rounds, every, distance);
  }
  if (seeds.length > 1) {
    stdout.writeln('--- summary after $rounds rounds');
    var anyClosed = 0;
    for (final e in results.entries) {
      final r = e.value;
      if (r.firstClosed >= 0) anyClosed++;
      stdout.writeln('seed ${e.key}: ${r.closedAtEnd} of ${r.groupsAtEnd} groups closed '
          '(${r.citiesInside} of ${r.citiesAtEnd} cities inside), first ring in round ${r.firstClosed}, '
          '${r.walls} walls, ${r.towers} towers');
    }
    stdout.writeln('at least one closed ring in $anyClosed of ${seeds.length} games');
  }
  exit(0);
}
