import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

import 'start_era.dart';
import 'package:game_ai/internals.dart';

/// Plays one game between AI levels and prints a timeline to study it: every
/// change of diplomacy, every city that changes hands, eliminations, and every
/// [--every] rounds a line per player (phase, doctrine, cities, army, losses
/// so far and what killed them: units or towers).
///
///   dart run tool/ai_duel.dart --seed 3 --players 3 --distance medium
///       --levels mediumNext,medium,medium [--turns 600] [--every 20] [--attacks]
///       [--save-at 300 --save file.json] [--load file.json] [--fog]
///       [--start-era N] [--tech id,id]
///
/// `--save-at`/`--save` write the game at that round; `--load` starts from such
/// a file instead of a new game (the levels are given to its players in order).
///
/// `--attacks` also prints every round's number of attacks per player.
///
/// Research (arsenal concept, stage 3): a line when a player enters an era it has not stood in before (`enters era V Modern`) and
/// one for every technology of the last era that it completes, and at the end one line per player with the cost of each technology of
/// the last era in rounds of its income (`StatsService` production per round at the end of the game: the cost of each resource over
/// the production of it, the largest of the three is the number and the resource is named), the way to tell whether the AIs can
/// afford the era (`docs/era-research.md`).
///
/// `--start-era N` and `--tech ids` start every player with `EraPresets.techsFor(N)` and/or those technologies and what they
/// require, and research goes on (see start_era.dart); a save made with them (`--save-at`) holds the seeded research, so
/// the saves of the late-era scenarios of the benchmark (`tool/bench/README.md`) are made this way.
void main(List<String> args) {
  CentralAi.install();
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final seed = int.parse(opt('seed', '1'));
  final players = int.parse(opt('players', '2'));
  final turns = int.parse(opt('turns', '600'));
  final every = int.parse(opt('every', '20'));
  final distance = StartDistance.values.firstWhere((d) => d.name == opt('distance', 'medium'));
  final levels = opt('levels', 'medium').split(',');
  final off = opt('off', '');
  if (off.isNotEmpty) AiExperiment.off.addAll(off.split(','));
  final SeededResearch? seeded;
  try {
    seeded = SeededResearch.fromArgs(args);
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exit(64);
  }

  CentralPlayers.verbose = false;
  GameEventLog.enabled = true;
  GameEventLog.echo = false;
  GameEventLog.includeMoves = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players, distance: distance);
  final load = opt('load', '');
  if (load.isNotEmpty) {
    c.read(gameStateProvider.notifier)
        .updateState(GameState.fromJson(jsonDecode(File(load).readAsStringSync()) as Map<String, dynamic>));
  }
  final saveAt = int.parse(opt('save-at', '-1'));
  final savePath = opt('save', '');
  final notifier = c.read(gameStateProvider.notifier);
  final ctl = c.read(gameControllerProvider);
  final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
  String short(String id) => id.replaceFirst('ai_player_', '#');
  final levelOf = <String, String>{};
  for (var i = 0; i < ids.length; i++) {
    final name = levels[i < levels.length ? i : levels.length - 1];
    final level = AiDifficulty.byName(name) ?? AiDifficulty.easy;
    levelOf[ids[i]] = name;
    // The way a game takes: the state names the level. A level that is not built yet has no such way.
    if (!ctl.setAiDifficultyFor(ids[i], level.name)) notifier.setAiPlayerProfile(ids[i], level.profile);
    if (!level.profile.handicap.isNone && load.isEmpty) {
      notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), ids[i], level.profile.handicap));
    }
  }
  // `--fog`: fog of war, every player knows only what it sees and has seen.
  if (args.contains('--fog')) notifier.setFogOfWar(true);
  print('seed $seed, $players players, ${distance.name}${args.contains('--fog') ? ', fog of war' : ''}: '
      '${ids.map((id) => '${short(id)}=${levelOf[id]}').join(' ')}${seeded == null ? '' : ', ${seeded.description}'}');

  // Eras entered and technologies of the last era completed, to tell when a player gets there and how fast it goes on.
  final lastEra = EraRules.eras.last.number;
  final eraSeen = <String, int>{};
  final lastEraDone = {for (final id in ids) id: <String>{}};
  final lostToUnits = {for (final id in ids) id: 0};
  final lostToTowers = {for (final id in ids) id: 0};
  final kills = {for (final id in ids) id: 0};
  final citiesTaken = {for (final id in ids) id: 0};
  // Kills per player and attacking unit type (towers count as 'tower').
  final killsByType = {for (final id in ids) id: <String, int>{}};
  final attackLine = RegExp(r'^\[EVENT\] t\d+ (\S+) attack (\w+) ');
  String? lastAttacker, lastAttackType;
  var seen = 0;
  var lastRelations = <String, String>{};
  final killed = RegExp(r'KILLED (\w+) \(.*?\) of (\S+) \(by (.*)\)');
  final captured = RegExp(r'CAPTURED cityCenter (\(.*?\)) (\S+) -> (\S+)');

  for (var turn = 0; turn < turns; turn++) {
    var s = c.read(gameStateProvider);
    if (s.isGameOver) break;
    final before = s.activePlayerIds.toSet();
    // The log keeps a limited number of entries: start each round empty.
    GameEventLog.entries.clear();
    seen = 0;
    const mark = 0;
    // Every round again: a player without a library forgets its technologies at the end of the round.
    if (seeded != null) notifier.updateState(seeded.seed(s));
    ctl.endTurn();
    s = c.read(gameStateProvider);
    final attacks = <String, int>{};
    for (final e in GameEventLog.entries.skip(seen < mark ? mark : seen)) {
      final a = attackLine.firstMatch(e);
      if (a != null) {
        lastAttacker = a.group(1);
        lastAttackType = a.group(2);
      } else if (!e.contains('  KILLED') && !e.contains('  HIT') && !e.contains('  DAMAGED') &&
          !e.contains('  CAPTURED') && !e.contains('  DESTROYED')) {
        lastAttacker = null;
      }
      final k = killed.firstMatch(e);
      if (k != null && ids.contains(k.group(2))) {
        final civil = const {'settler', 'farmer', 'lumberjack', 'miner', 'architect'}.contains(k.group(1));
        if (civil) continue;
        final by = k.group(3)!;
        if (by.startsWith('tower') || by.startsWith('fortress') || by.startsWith('flak')) {
          lostToTowers[k.group(2)!] = lostToTowers[k.group(2)!]! + 1;
          final owner = by.split(' ')[1];
          if (killsByType.containsKey(owner)) killsByType[owner]!['tower'] = (killsByType[owner]!['tower'] ?? 0) + 1;
          if (kills.containsKey(owner)) kills[owner] = kills[owner]! + 1;
        } else {
          lostToUnits[k.group(2)!] = lostToUnits[k.group(2)!]! + 1;
          if (kills.containsKey(by)) kills[by] = kills[by]! + 1;
          if (killsByType.containsKey(by) && lastAttacker == by && lastAttackType != null) {
            killsByType[by]![lastAttackType] = (killsByType[by]![lastAttackType] ?? 0) + 1;
          }
        }
      }
      final cap = captured.firstMatch(e);
      if (cap != null) {
        if (citiesTaken.containsKey(cap.group(3))) citiesTaken[cap.group(3)!] = citiesTaken[cap.group(3)!]! + 1;
        print('  t${s.turn} city ${cap.group(1)} ${short(cap.group(2)!)} -> ${short(cap.group(3)!)}');
      }
      if (args.contains('--attacks') && e.contains(' attack ')) {
        final who = e.split(' ')[2];
        attacks[who] = (attacks[who] ?? 0) + 1;
      }
    }
    seen = GameEventLog.entries.length;
    if (attacks.isNotEmpty) print('  t${s.turn} attacks ${attacks.entries.map((e) => '${short(e.key)}:${e.value}').join(' ')}');
    final relations = {
      for (final e in s.diplomacy.relations.entries) e.key: e.value.status.name,
    };
    for (final e in relations.entries) {
      if (lastRelations[e.key] != e.value) {
        print('  t${s.turn} ${e.key.split('|').map(short).join('-')} ${lastRelations[e.key] ?? 'peace'} -> ${e.value}');
      }
    }
    lastRelations = relations;
    for (final id in before.difference(s.activePlayerIds.toSet())) {
      print('  t${s.turn} ${short(id)} (${levelOf[id]}) is out');
    }
    for (final id in s.activePlayerIds) {
      final era = EraRules.eraOf(s, id);
      if (era > (eraSeen[id] ?? 1)) print('  t${s.turn} ${short(id)} (${levelOf[id]}) enters era ${EraRules.romanOf(era)} ${EraRules.nameOf(era)}');
      if (era > (eraSeen[id] ?? 0)) eraSeen[id] = era;
      for (final t in TechTree.standard.technologies) {
        if (t.era == lastEra && s.researchOf(id).completed.contains(t.id) && lastEraDone[id]!.add(t.id)) {
          print('  t${s.turn} ${short(id)} (${levelOf[id]}) completes ${t.id}, technology ${lastEraDone[id]!.length} of era ${EraRules.romanOf(lastEra)}');
        }
      }
    }
    if (s.turn == saveAt && savePath.isNotEmpty) {
      File(savePath).writeAsStringSync(jsonEncode(s.toJson()));
      print('  saved round ${s.turn} to $savePath');
    }
    if (s.turn % every == 0) {
      final phases = notifier.centralPlayers.phases;
      final doctrines = notifier.centralPlayers.doctrines;
      for (final id in s.activePlayerIds) {
        final army = s.units.where((u) => u.ownerID == id && u.isCombatUnit && u.type != UnitType.commander).toList();
        final strength = army.fold(0.0, (a, u) => a + AiView.strengthOf(u));
        final cities = s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length;
        final towers = s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.defensiveTower).length;
        final air = s.units.where((u) => u.ownerID == id && u.isAir && u.isCombatUnit).length;
        final buildings = s.buildings.where((b) => b.ownerID == id).length;
        final food = s.getPlayerResources(id).getAmount(ResourceType.food);
        int count(BuildingType t) => s.buildings.where((b) => b.ownerID == id && b.type == t).length;
        final arch = s.units.where((u) => u.ownerID == id && u.type == UnitType.architect).length;
        final res = s.getPlayerResources(id);
        print('  t${s.turn} ${short(id)} ${levelOf[id]} [${phases[id]}/${doctrines[id] ?? '-'}] cities $cities buildings $buildings food $food air $air '
            'army ${army.length} (str ${strength.round()}) towers $towers techs ${s.researchOf(id).completed.length} '
            'lib ${count(BuildingType.library)} uni ${count(BuildingType.university)} arch $arch '
            'wood ${res.getAmount(ResourceType.wood)} stone ${res.getAmount(ResourceType.stone)} iron ${res.getAmount(ResourceType.iron)} '
            'kills ${kills[id]} lost ${lostToUnits[id]}+${lostToTowers[id]}(towers) cities taken ${citiesTaken[id]}');
      }
    }
  }
  for (final id in ids) {
    final e = killsByType[id]!.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    print('  kills of ${short(id)} by type: ${e.map((x) => '${x.key} ${x.value}').join(', ')}');
  }
  final end = c.read(gameStateProvider);
  // What a technology of the last era costs in rounds of the income of each player (the line of PR 3.3, stage 3).
  final lastTechs = [for (final t in TechTree.standard.technologies) if (t.era == lastEra) t];
  if (lastTechs.isNotEmpty) {
    for (final id in end.activePlayerIds) {
      final production = StatsService.of(end, id).production;
      String rounds(Technology t) {
        var worst = 0.0;
        var which = '';
        for (final c in t.cost.entries) {
          final p = production[c.key] ?? 0;
          final r = p <= 0 ? double.infinity : c.value / p;
          if (r > worst) {
            worst = r;
            which = c.key.name;
          }
        }
        return worst.isInfinite ? '${t.id} never ($which)' : '${t.id} ${worst.toStringAsFixed(1)} ($which)';
      }

      final income = [for (final r in const [ResourceType.wood, ResourceType.stone, ResourceType.iron]) '${r.name} ${production[r] ?? 0}'].join(', ');
      print('  era ${EraRules.romanOf(lastEra)} costs in rounds of the income of ${short(id)} (${levelOf[id]}) at t${end.turn} [$income per round]: '
          '${lastTechs.map(rounds).join(', ')}');
    }
  }
  final winners = end.isGameOver ? end.winnerIds : const <String>[];
  print('end t${end.turn}: ${winners.isEmpty ? 'no winner' : winners.map((w) => '${short(w)} (${levelOf[w]})').join(' + ')}');
  exit(0);
}
