/// Why does a game not end? Plays games and prints every [--every] rounds what
/// each player has, trained and lost, and whether they are at war.
///
///   dart run tool/stall_probe.dart [--levels hardRules@turtle,hardRules]
///       [--seed 100001] [--rounds 2000] [--every 200] [--distance medium]
///       [--submarine-opening] (one submarine on the nearest free water per player)
///       [--off massArmy,breakPeace] [--levy 12]
library;

import 'dart:io';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

import 'player_spec.dart';

void main(List<String> args) {
  CentralAi.install();
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final levels = opt('levels', 'hardRules,hardRules').split(',');
  final seed = int.parse(opt('seed', '100001'));
  final rounds = int.parse(opt('rounds', '2000'));
  final every = int.parse(opt('every', '200'));
  AiExperiment.off.addAll(opt('off', '').split(',').where((x) => x.isNotEmpty));
  AiExperiment.maxExtraRecruits = int.parse(opt('levy', '${AiExperiment.maxExtraRecruits}'));
  CentralPlayers.verbose = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initAITestGame(
      aiPlayerCount: levels.length, distance: StartDistance.values.byName(opt('distance', 'medium')));
  final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
  final notifier = c.read(gameStateProvider.notifier);
  for (var i = 0; i < ids.length; i++) {
    final profile = parsePlayerSpec(levels[i]);
    notifier.setAiPlayerProfile(ids[i], profile);
    if (!profile.handicap.isNone) {
      notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), ids[i], profile.handicap));
    }
  }
  notifier.setFogOfWar(true);
  if (args.contains('--submarine-opening')) {
    final start = c.read(gameStateProvider);
    final units = [...start.units];
    for (final id in ids) {
      final home = start.units.firstWhere((u) => u.ownerID == id && u.type == UnitType.settler).position;
      final water = _water(start, home, units);
      units.add(UnitFactory.createUnit(UnitType.submarine, water, ownerID: id));
      stdout.writeln('$id submarine at $water');
    }
    notifier.updateState(start.copyWith(units: units));
  }
  final controller = c.read(gameControllerProvider);
  final trained = {for (final id in ids) id: 0}, lost = {for (final id in ids) id: 0};
  var warRounds = 0;
  // Cities that changed hands, and soldiers that stood near an enemy city.
  var captures = 0;
  var cityOwner = <Position, String>{};
  var alive = <String, String>{};
  // Where each fighter stood last, and how many of the lost stood in the fire
  // of an enemy tower (range 5, one step of slack for the way in).
  var positions = <String, Position>{};
  final underFire = {for (final id in ids) id: 0};
  final clock = Stopwatch()..start();
  var state = c.read(gameStateProvider);
  for (var i = 0; i < rounds && !state.isGameOver; i++) {
    controller.endTurn();
    state = c.read(gameStateProvider);
    final now = {
      for (final u in state.units)
        if (u.isCombatUnit && u.type != UnitType.commander && ids.contains(u.ownerID)) u.id: u.ownerID
    };
    for (final e in now.entries) {
      if (!alive.containsKey(e.key)) trained[e.value] = trained[e.value]! + 1;
    }
    for (final e in alive.entries) {
      if (now.containsKey(e.key)) continue;
      lost[e.value] = lost[e.value]! + 1;
      final at = positions[e.key]!;
      if (state.buildings.any((b) =>
          b.type == BuildingType.defensiveTower && b.ownerID != e.value && b.position.manhattanDistance(at) <= 6)) {
        underFire[e.value] = underFire[e.value]! + 1;
      }
    }
    positions = {
      for (final u in state.units)
        if (now.containsKey(u.id)) u.id: u.position
    };
    alive = now;
    final cities = {
      for (final b in state.buildings)
        if (b.type == BuildingType.cityCenter) b.position: b.ownerID
    };
    for (final e in cities.entries) {
      if (cityOwner[e.key] != null && cityOwner[e.key] != e.value) captures++;
    }
    cityOwner = cities;
    if (ids.any((a) => ids.any((b) => a != b && state.diplomacy.status(a, b) == DiplomaticStatus.war))) {
      warRounds++;
    }
    if (state.turn % every == 0 || state.isGameOver) {
      stdout.writeln('round ${state.turn}: war $warRounds of the last $every, cities taken $captures, '
          '${clock.elapsed.inSeconds}s');
      captures = 0;
      for (var p = 0; p < ids.length; p++) {
        final id = ids[p];
        final r = state.getPlayerResources(id);
        stdout.writeln('  ${levels[p].padRight(22)}'
            ' cities ${state.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length}'
            ' barracks ${state.buildings.where((b) => b.ownerID == id && b.type == BuildingType.barracks).length}'
            ' soldiers ${now.values.where((o) => o == id).length}'
            ' top tower ${state.buildings.where((b) => b.ownerID == id && b.type == BuildingType.defensiveTower).fold(0, (a, b) => b.level > a ? b.level : a)}'
            ' trained ${trained[id]} lost ${lost[id]} (${underFire[id]} in tower fire) food ${r.getAmount(ResourceType.food)}');
        underFire[id] = 0;
        final enemyCities = [for (final e in cityOwner.entries) if (e.value != id) e.key];
        final allies = state.diplomacy.alliesOf(id);
        if (allies.isNotEmpty) {
          stdout.writeln('    allied with ${allies.map((o) => levels[ids.indexOf(o)]).join(', ')}');
        }
        final near = state.units
            .where((u) => u.ownerID == id && u.isCombatUnit && u.type != UnitType.commander)
            .where((u) => enemyCities.any((c) => c.manhattanDistance(u.position) <= 6))
            .length;
        stdout.writeln('    near an enemy city $near, siege '
            '${state.units.where((u) => u.ownerID == id && u.isCombatUnit && u.isSiege).length}, walls '
            '${state.buildings.where((b) => b.ownerID == id && b.type == BuildingType.wall).length}, towers '
            '${state.buildings.where((b) => b.ownerID == id && b.type == BuildingType.defensiveTower).length}');
        trained[id] = 0;
        lost[id] = 0;
      }
      warRounds = 0;
    }
  }
  stdout.writeln(state.isGameOver ? 'winner ${state.winnerIds} in round ${state.turn}' : 'open after ${state.turn} rounds');
  exit(0);
}


Position _water(GameState state, Position home, List<Unit> units) {
  for (var radius = 1; radius <= 80; radius++) {
    for (var y = -radius; y <= radius; y++) {
      final dx = radius - y.abs();
      for (final x in [-dx, dx]) {
        final p = Position(x: home.x + x, y: home.y + y);
        if (state.map.isValidPosition(p) && state.map.getTile(p).type == TileType.water &&
            state.getBuildingAt(p) == null && !units.any((u) => u.position == p)) {
          return p;
        }
      }
    }
  }
  throw StateError('No free water within 80 tiles of $home');
}
