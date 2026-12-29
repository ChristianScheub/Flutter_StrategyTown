import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:riverpod/riverpod.dart';

import 'start_era.dart';
import 'package:game_ai/internals.dart';

/// What `--mode` takes. `determinism_sets.sh` reads this line in the tool of the base: a set whose mode is not named here
/// is skipped there.
const determinismModes = ['free', 'combat', 'full', 'missions'];

/// Plays fixed games between AI players and prints, per game, the winner, the
/// final turn, the checksum of the final state and a combined checksum of every
/// round. Two runs of the same code give the same lines; a change that is
/// meant to leave the game untouched (e.g. a speed-up) must not change them.
///
///   dart run tool/determinism_check.dart [--seeds 7,11,52] [--players 2,3,4]
///       [--turns 150] [--distance near] [--levels medium,easy,veryEasy]
///       [--events off|rare|normal|wild] [--sky off|rare|normal|wild] [--fog]
///       [--start-era N] [--tech id,id]  (every player starts with `EraPresets.techsFor(N)` and/or those technologies and
///                        what they require, and research goes on: see start_era.dart; without them nothing changes)
///
///   --mode combat   the first seat is a person: in every turn the combat autopilot gives its troops orders, then the
///                   computer logic of the first level plays the rest (economy, settlers). It defends only in even seeds.
///   --mode full     the first seat is a person whose side is played by `playSide` ("Full") on the first level.
///   --mode missions every mission of the campaign for `--turns` rounds (30); a small driver plays the person's side (see
///                   `_drive`). One line each: `mission <id>: ...`.
///
/// After the result line of each game it prints one more line, `eras players N seed S: <the highest
/// era any player reached>`. It is no result line: `determinism_base_vs_head.sh` compares only the lines
/// that start with `players` or `mission`, so no comparison sees it; the agent reads it to decide which determinism
/// sets a content pull request can reach (section 16 of docs/concept/arsenal/ConceptArsenal.md).
void main(List<String> args) {
  CentralAi.install();
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final mode = opt('mode', 'free');
  if (!determinismModes.contains(mode)) {
    stderr.writeln('unknown --mode $mode (there are: ${determinismModes.join(', ')})');
    exit(64);
  }
  if (mode == 'missions') {
    CentralPlayers.verbose = false;
    _playMissions(int.parse(opt('turns', '30')));
    return;
  }
  final side = mode == 'combat' || mode == 'full';

  final seeds = opt('seeds', '7,11,52').split(',').map(int.parse).toList();
  final playerCounts = opt('players', '2,3,4').split(',').map(int.parse).toList();
  final turns = int.parse(opt('turns', '150'));
  final distance = StartDistance.values.firstWhere((d) => d.name == opt('distance', 'near'));
  final levels = opt('levels', 'medium,easy,veryEasy').split(',');
  // Random events (off by default: the checksums are then the game's as ever).
  final events = EventFrequency.values.firstWhere((e) => e.name == opt('events', 'off'));
  // Meteorites (only with events on) and fog of war (so that the fog event can come).
  final sky = EventFrequency.values.firstWhere((e) => e.name == opt('sky', 'off'));
  final fog = args.contains('--fog');
  final SeededResearch? seeded;
  try {
    seeded = SeededResearch.fromArgs(args);
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exit(64);
  }

  CentralPlayers.verbose = false;
  final total = Stopwatch()..start();
  for (final players in playerCounts) {
    for (final seed in seeds) {
      final watch = Stopwatch()..start();
      GameRng.seed(seed);
      final c = ProviderContainer();
      if (side) {
        c.read(initGameForGuiServiceProvider).initCustomGame(playerConfigs: [
          PlayerConfig.human('Person'),
          for (var i = 1; i < players; i++) PlayerConfig.ai('AI Player $i'),
        ], distance: distance);
      } else {
        c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players, distance: distance);
      }
      final notifier = c.read(gameStateProvider.notifier);
      notifier.setEventFrequency(events);
      notifier.setSkyFrequency(sky);
      if (fog) notifier.setFogOfWar(true);
      final ctl = c.read(gameControllerProvider);
      final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
      // (the person's seat keeps no profile: `playSide` is told the level)
      for (var i = side ? 1 : 0; i < ids.length; i++) {
        final level =
            AiDifficulty.byName(levels[i < levels.length ? i : levels.length - 1]) ?? AiDifficulty.easy;
        // The way a game takes: the state names the level, so this checks what players play.
        if (!ctl.setAiDifficultyFor(ids[i], level.name)) throw StateError('level ${level.name} cannot be set');
        if (!level.profile.handicap.isNone) {
          notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), ids[i], level.profile.handicap));
        }
      }
      final me = ids.first;
      final combat = combatAgent();
      var orders = 0;
      var rounds = 0x811c9dc5;
      for (var t = 0; t < turns; t++) {
        if (c.read(gameStateProvider).isGameOver) break;
        // Every round again: a player without a library forgets its technologies at the end of the round.
        if (seeded != null) notifier.updateState(seeded.seed(c.read(gameStateProvider)));
        if (mode == 'combat') {
          final turn = playCombatTurn(c.read(gameStateProvider), me,
              agent: combat, dispatch: ctl.dispatch, defendOnly: seed.isEven);
          orders += turn.accepted.values.fold<int>(0, (a, b) => a + b);
        }
        if (side) ctl.playSide(me, levels.first);
        ctl.endTurn();
        rounds = ((rounds ^ GameRecorder.checksum(c.read(gameStateProvider))) * 0x01000193) & 0xffffffff;
      }
      final end = c.read(gameStateProvider);
      final winner = end.isGameOver && end.winnerIds.isNotEmpty ? end.winnerIds.join('+') : 'none';
      print('players $players seed $seed: winner $winner, turn ${end.turn}, '
          'final ${GameRecorder.checksum(end)}, rounds $rounds, ids ${GameRng.idCalls}${mode == 'combat' ? ', orders $orders' : ''}'
          '  (${watch.elapsedMilliseconds} ms)');
      var highestEra = 0;
      for (final id in end.playerManager.playerIds) {
        final era = EraRules.eraOf(end, id);
        if (era > highestEra) highestEra = era;
      }
      print('eras players $players seed $seed: $highestEra');
      c.dispose();
    }
  }
  print('total ${total.elapsedMilliseconds} ms');
}

/// Every mission as the app starts it, [turns] rounds or until it is decided.
void _playMissions(int turns) {
  Campaign.install();
  final total = Stopwatch()..start();
  for (final mission in Campaign.missions) {
    final watch = Stopwatch()..start();
    GameRng.seed(5);
    final c = ProviderContainer();
    final started = c.read(gameStarterProvider).startNow(mission, const GameSetup());
    if (started is! GameStarted) {
      stderr.writeln('mission ${mission.id} did not start: $started');
      exit(1);
    }
    final ctl = c.read(gameControllerProvider);
    var rounds = 0x811c9dc5;
    for (var t = 0; t < turns && !c.read(gameStateProvider).isGameOver; t++) {
      _drive(() => c.read(gameStateProvider), ctl.dispatch, ScenarioStart.humanId);
      if (!c.read(gameStateProvider).isGameOver) ctl.endTurn();
      rounds = ((rounds ^ GameRecorder.checksum(c.read(gameStateProvider))) * 0x01000193) & 0xffffffff;
    }
    final end = c.read(gameStateProvider);
    final verdict = end.scenario!.objectives!.verdict;
    final result = verdict == null ? 'open' : (verdict.won ? 'won ${verdict.stars}' : 'lost');
    print('mission ${mission.id}: $result, turn ${end.turn}, '
        'final ${GameRecorder.checksum(end)}, rounds $rounds, ids ${GameRng.idCalls}'
        '  (${watch.elapsedMilliseconds} ms)');
    c.dispose();
  }
  print('total ${total.elapsedMilliseconds} ms');
}

int _distance(Position a, Position b) => (a.x - b.x).abs() + (a.y - b.y).abs();

/// The person's side of a mission, as simple as can be: every unit strikes what it reaches, else it walks at the nearest
/// enemy (and strikes from there). Not a test player: it only has to get the mission's sides to act.
void _drive(GameState Function() read, ActionResult Function(GameCommand) dispatch, String me) {
  Unit? unit(String id) => GameState.unitById(read().units, id);
  for (final id in [for (final u in read().units) if (u.ownerID == me) u.id]) {
    final first = unit(id);
    if (first == null || first.ownerID != me || !(first.isCombatUnit || first.isAir)) continue;
    bool strike() {
      final u = unit(id);
      if (u == null) return false;
      final based = AirBases.isBased(u);
      final range = based ? AirFlight.radiusOf(read(), u) : 4;
      // Units before buildings, the weakest first.
      final targets = [
        for (final o in read().units)
          if (o.ownerID != me && _distance(o.position, u.position) <= range) (o.position, o.currentHealth),
        for (final b in read().buildings)
          if (b.ownerID != me && _distance(b.position, u.position) <= range) (b.position, 1000 + b.currentHealth),
      ]..sort((a, b) => a.$2.compareTo(b.$2));
      return targets.any((t) => dispatch(based ? AirAttack(me, [id], t.$1) : Attack(me, id, t.$1)).ok);
    }

    var struck = false;
    for (var shot = 0; shot < 4 && strike(); shot++) {
      struck = true;
    }
    final u = unit(id);
    if (struck || u == null || AirBases.isBased(u)) continue;
    final state = read();
    final enemies = [
      for (final o in state.units)
        if (o.ownerID != me && DiplomacyRules.atWar(state, me, o.ownerID)) o.position,
      for (final b in state.buildings)
        if (b.ownerID != me && DiplomacyRules.atWar(state, me, b.ownerID)) b.position,
    ];
    if (enemies.isEmpty) continue;
    final goal = enemies.reduce((a, b) => _distance(b, u.position) < _distance(a, u.position) ? b : a);
    var path = PathFinder.path(state, u, goal);
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)]) {
      path ??= PathFinder.path(state, u, Position(x: goal.x + dx, y: goal.y + dy));
    }
    if (path == null) continue;
    for (var i = path.length - 1; i >= 0; i--) {
      if (dispatch(MoveUnit(me, id, path[i])).ok) break;
    }
    for (var shot = 0; shot < 4 && strike(); shot++) {}
  }
}
