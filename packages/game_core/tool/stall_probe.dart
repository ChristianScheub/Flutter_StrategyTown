/// Why does a game not end? Plays games and prints every [--every] rounds what
/// each player has, trained and lost, and whether they are at war.
///
///   dart run tool/stall_probe.dart [--levels hardRules@turtle,hardRules]
///       [--seed 100001] [--rounds 2000] [--every 200] [--distance medium]
///       [--off massArmy,breakPeace,towerCap] [--cap 20]
library;

import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_profile.dart';
import 'package:riverpod/riverpod.dart';

import 'player_spec.dart';

void main(List<String> args) {
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final levels = opt('levels', 'hardRules,hardRules').split(',');
  final seed = int.parse(opt('seed', '100001'));
  final rounds = int.parse(opt('rounds', '2000'));
  final every = int.parse(opt('every', '200'));
  AiExperiment.off.addAll(opt('off', '').split(',').where((x) => x.isNotEmpty));
  AiExperiment.maxTowerLevel = int.parse(opt('cap', '${AiExperiment.maxTowerLevel}'));
  TurnOrchestrator.verbose = false;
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
  notifier.setDiplomacyDeep(true);
  final controller = c.read(gameControllerProvider);
  final trained = {for (final id in ids) id: 0}, lost = {for (final id in ids) id: 0};
  var warRounds = 0;
  var alive = <String, String>{};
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
      if (!now.containsKey(e.key)) lost[e.value] = lost[e.value]! + 1;
    }
    alive = now;
    if (state.diplomacy.status(ids[0], ids[1]) == DiplomaticStatus.war) warRounds++;
    if (state.turn % every == 0 || state.isGameOver) {
      stdout.writeln('round ${state.turn}: war ${warRounds} of the last $every, ${clock.elapsed.inSeconds}s');
      for (var p = 0; p < ids.length; p++) {
        final id = ids[p];
        final r = state.getPlayerResources(id);
        stdout.writeln('  ${levels[p].padRight(22)}'
            ' cities ${state.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length}'
            ' barracks ${state.buildings.where((b) => b.ownerID == id && b.type == BuildingType.barracks).length}'
            ' soldiers ${now.values.where((o) => o == id).length}'
            ' top tower ${state.buildings.where((b) => b.ownerID == id && b.type == BuildingType.defensiveTower).fold(0, (a, b) => b.level > a ? b.level : a)}'
            ' trained ${trained[id]} lost ${lost[id]} food ${r.getAmount(ResourceType.food)}');
        trained[id] = 0;
        lost[id] = 0;
      }
      warRounds = 0;
    }
  }
  stdout.writeln(state.isGameOver ? 'winner ${state.winnerIds} in round ${state.turn}' : 'open after ${state.turn} rounds');
  exit(0);
}
