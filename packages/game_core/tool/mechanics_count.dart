import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:riverpod/riverpod.dart';
import 'package:game_ai/internals.dart';

/// Counts which mechanics the computer players really use in played games: every command they give (by kind, with the
/// unit, building or technology it names), and the unit and building types they ever had. One level per run, all slots
/// play it, so the numbers are "per player and game".
///
///   dart run tool/mechanics_count.dart [--level hardRules] [--seed 1] [--games 1] [--players 4] [--turns 400]
///       [--radius 40] [--fog] [--events normal] [--scenario europe2020] [--out file.json]
///
/// With `--scenario` the countries of a scenario play it, all on the level (the human's country too).
///
/// The output is one JSON object: counts (summed over all players and games) and `players`, the number of player-games.
void main(List<String> args) {
  CentralAi.install();
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final level = AiDifficulty.byName(opt('level', 'hardRules'))!;
  final seed0 = int.parse(opt('seed', '1'));
  final games = int.parse(opt('games', '1'));
  final players = int.parse(opt('players', '4'));
  final turns = int.parse(opt('turns', '400'));
  final radius = int.tryParse(opt('radius', ''));
  final fog = args.contains('--fog');
  final events = EventFrequency.values.firstWhere((e) => e.name == opt('events', 'normal'));
  final out = opt('out', '');
  final scenario = opt('scenario', '');

  CentralPlayers.verbose = false;
  GameEventLog.enabled = false;

  final counts = <String, int>{};
  void add(String key, [int n = 1]) => counts[key] = (counts[key] ?? 0) + n;

  for (var g = 0; g < games; g++) {
    GameRng.seed(seed0 + g);
    final c = ProviderContainer();
    final notifier = c.read(gameStateProvider.notifier);
    if (scenario.isEmpty) {
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players, radius: radius);
    } else {
      final def = ScenarioCatalog.byId(scenario)!;
      final started = c.read(gameStarterProvider).startNow(def, GameSetup(levels: [level.name], fogOfWar: fog));
      if (started is! GameStarted) throw StateError('start of $scenario failed: $started');
      final human = c.read(gameStateProvider).playerManager.humanPlayers.firstOrNull;
      if (human != null) {
        final s = c.read(gameStateProvider);
        notifier.updateState(s.copyWith(playerManager: s.playerManager.updatePlayer(human.copyWith(type: PlayerType.ai))));
        // The way a game takes: the state names the level. A level that is not built yet has no such way.
        if (!c.read(gameControllerProvider).setAiDifficultyFor(human.id, level.name)) notifier.setAiPlayerProfile(human.id, level.profile);
      }
    }
    final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
    if (scenario.isEmpty) {
      for (final id in ids) {
        // The way a game takes: the state names the level. A level that is not built yet has no such way.
        if (!c.read(gameControllerProvider).setAiDifficultyFor(id, level.name)) notifier.setAiPlayerProfile(id, level.profile);
        if (!level.profile.handicap.isNone) {
          notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), id, level.profile.handicap));
        }
      }
      if (fog) notifier.setFogOfWar(true);
      if (events != EventFrequency.off) notifier.setEventFrequency(events);
    }
    final recorder = GameRecorder.start(c.read(gameStateProvider));
    recorder.lines.clear();
    final ctl = c.read(gameControllerProvider);
    final seenUnits = <String>{}, seenBuildings = <String>{};
    var round = 0;
    for (; round < turns; round++) {
      if (c.read(gameStateProvider).isGameOver) break;
      ctl.endTurn();
      for (final line in recorder.lines) {
        final m = jsonDecode(line) as Map<String, dynamic>;
        if (m['e'] != 'cmd') continue;
        final cmd = m['c'] as Map<String, dynamic>;
        final type = cmd['type'] as String;
        add('cmd:$type');
        switch (type) {
          case 'trainUnit':
            add('train:${cmd['unitType']}');
          case 'buildAt' || 'buildWithUnit' || 'buildOnWater':
            add('build:${cmd['buildingType']}');
          case 'startResearch':
            add('research:${cmd['techId']}');
          case 'propose':
            // What the first player (a scenario's human country) is offered by the others.
            if (cmd['other'] == ids.first) add('offered:first ${cmd['kind']}');
            add('propose:${cmd['kind']}${cmd['terms'] != null ? '+terms' : ''}');
          case 'respond':
            add('respond:${cmd['accept'] == true ? 'yes' : 'no'}');
          case 'moveUnit':
            if (cmd['covert'] == true) add('cmd:moveCovert');
        }
      }
      recorder.lines.clear();
      final s = c.read(gameStateProvider);
      for (final u in s.units) {
        if (seenUnits.add(u.id)) add('had:${u.type.name}');
      }
      for (final b in s.buildings) {
        if (seenBuildings.add(b.id)) add('stood:${b.type.name}');
      }
    }
    recorder.stop();
    final end = c.read(gameStateProvider);
    add('players', ids.length);
    add('rounds', end.turn);
    add('over:${end.isGameOver ? 'yes' : 'no'}');
    if (end.isGameOver) add('victory:${end.victoryKind?.name}');
    for (final id in ids) {
      add('end:cities', end.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length);
      add('end:techs', end.researchOf(id).completed.length);
      for (final u in end.units) {
        if (u.ownerID == id) add('alive:${u.type.name}');
      }
    }
    stderr.writeln('${level.name} seed ${seed0 + g} done at round ${end.turn}');
    c.dispose();
  }
  final text = const JsonEncoder.withIndent(' ').convert({for (final k in counts.keys.toList()..sort()) k: counts[k]});
  if (out.isEmpty) {
    print(text);
  } else {
    File(out).writeAsStringSync(text);
  }
  exit(0);
}
