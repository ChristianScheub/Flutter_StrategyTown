import 'dart:async';

import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:riverpod/riverpod.dart';

/// Profiles what the player waits for when the computer plays their side in Europe 2020: every round is the one the
/// app plays (the computer logic plays the human's country, then every computer country moves in turn, then the round
/// ends), timed in its parts. It measures, it changes nothing in the game. No files, no `dart:io`, so it also compiles
/// with dart2js and runs under node (`node --cpu-prof` then shows the functions).
///
/// The settings are compile-time defines (`dart run -DROUNDS=20 tool/europe_prof.dart`,
/// `dart compile exe -DLEVEL=hardRules ...`, `dart compile js -O1 --no-minify -DROUNDS=20 ...`):
///
///   SEED       the seed of the game (1)
///   WARMUP     rounds played first without measuring and without the logs (0), to reach a later stage of the game
///   ROUNDS     the rounds to measure (20)
///   LEVEL      the level of every computer country (easy)
///   SIDE       the level that plays the human's side, empty: the human's side does nothing (hardRules)
///   FOG        fog of war on (false)
///   EVENTLOG   the event log on (true: `GameEventLog.enabled`; the app has it only with `--dart-define=EVENT_LOG=true`)
///   VERBOSE    the `[AI]` line per computer turn (true: the default of `TurnOrchestrator.verbose`; in the app like EVENTLOG)
///   SECTIONS   time the parts of the agent turn (false)
///   FACTION    the human's country (DEU)
///   CHECKSUMS  print the checksum of the state after every round (false): two builds that play the same game print the same
///              line, so `diff` shows the first round where a change moved the game; the last one is printed in any case
const _seed = int.fromEnvironment('SEED', defaultValue: 1);
const _warmup = int.fromEnvironment('WARMUP', defaultValue: 0);
const _rounds = int.fromEnvironment('ROUNDS', defaultValue: 20);
const _level = String.fromEnvironment('LEVEL', defaultValue: 'easy');
const _side = String.fromEnvironment('SIDE', defaultValue: 'hardRules');
const _fog = bool.fromEnvironment('FOG', defaultValue: false);
const _eventLog = bool.fromEnvironment('EVENTLOG', defaultValue: true);
const _verbose = bool.fromEnvironment('VERBOSE', defaultValue: true);
const _sections = bool.fromEnvironment('SECTIONS', defaultValue: false);
const _faction = String.fromEnvironment('FACTION', defaultValue: 'DEU');
const _checksums = bool.fromEnvironment('CHECKSUMS', defaultValue: false);

int _lines = 0, _chars = 0;
final _root = Zone.root;
void _out(String text) => _root.print(text);

Future<void> main() async {
  // What the game prints (event lines, `[AI]` lines) is counted, not shown, so that the report stays readable.
  await runZonedGuarded(_run, (error, stack) {
    _out('FAILED: $error\n$stack');
  }, zoneSpecification: ZoneSpecification(print: (self, parent, zone, line) {
    _lines++;
    _chars += line.length + 1;
  }));
}

String _ms(int micros) => (micros / 1000).toStringAsFixed(micros < 10000 ? 1 : 0).padLeft(6);

Future<void> _run() async {
  // The warm-up rounds run without logs and timers (the state is the same with or without them).
  TurnOrchestrator.verbose = _warmup == 0 && _verbose;
  GameEventLog.enabled = _warmup == 0 && _eventLog;
  GameEventLog.printTogether = true;
  RuleBasedAgent.measure = _warmup == 0 && _sections;
  PathFinder.measure = _warmup == 0 && _sections;
  GameRng.seed(_seed);

  final c = ProviderContainer();
  final startWatch = Stopwatch()..start();
  final outcome = c.read(gameStarterProvider).startNow(
      europe2020, GameSetup(levels: [_level], fogOfWar: _fog), faction: _faction);
  if (outcome is! GameStarted) {
    _out('start FAILED');
    return;
  }
  final startMs = startWatch.elapsedMilliseconds;
  final notifier = c.read(gameStateProvider.notifier);
  var s0 = c.read(gameStateProvider);
  final human = s0.playerManager.humanPlayers.single.id;
  final profile = _side.isEmpty ? null : AiSeat.resolve(_side);
  final orch = TurnOrchestrator();
  _out('Europe 2020, seed $_seed, countries ${s0.playerManager.allPlayers.length}, computer level $_level, '
      'human side ${profile == null ? 'idle' : _side}, fog $_fog, event log $_eventLog, [AI] lines $_verbose, '
      'buildings ${s0.buildings.length}, units ${s0.units.length}; start $startMs ms');
  _out('');
  _out('round  side(ms)  countries(ms)  slowest country      (ms)   end(ms)  flush(ms)  total(ms)  lines  chars');

  final totals = <String, int>{'side': 0, 'countries': 0, 'end': 0, 'flush': 0};
  final perPlayer = <String, int>{};
  final sums = <String>[];
  final wall = Stopwatch()..start();
  var playedRounds = 0;
  var breaths = 0, everyStep = 0; // later pauses of the measured rounds: as `nextTurnAsync` makes them, and after every step
  for (var t = 1; t <= _warmup + _rounds; t++) {
    var s = c.read(gameStateProvider);
    if (s.isGameOver) {
      _out('game over after round ${t - 1}');
      break;
    }
    if (_warmup > 0 && t == _warmup + 1) {
      final w = c.read(gameStateProvider);
      _out('warm-up of $_warmup rounds done in ${wall.elapsedMilliseconds} ms: round ${w.turn}, buildings ${w.buildings.length}, '
          'units ${w.units.length}, wars ${w.diplomacy.relations.values.where((r) => r.status.name == 'war').length}');
      TurnOrchestrator.verbose = _verbose;
      GameEventLog.enabled = _eventLog;
      RuleBasedAgent.measure = _sections;
      PathFinder.measure = _sections;
      _lines = 0;
      _chars = 0;
      wall.reset();
    }
    final measured = t > _warmup;
    final linesBefore = _lines, charsBefore = _chars;
    final sw = Stopwatch()..start();

    // 1. The computer plays the human's country (the app's full mode: `playSide`).
    if (profile != null) {
      s = orch.playPlayer(s, human, profile: profile);
      notifier.updateState(s);
    }
    final side = sw.elapsedMicroseconds;
    sw.reset();

    // 2. Every computer country moves in turn (the app's `runAiPlayersSteps`), each one timed.
    final ids = s.playerManager.allPlayers.where((p) => p.isAI && !s.isEliminated(p.id)).map((p) => p.id).toList();
    final first = ids.isEmpty ? 0 : s.turn % ids.length;
    var last = s;
    var k = 0, worst = 0;
    // The later pauses of `nextTurnAsync` (after the one before the first step): one whenever a slice of work has been done.
    var pauses = 0, sinceBreath = 0;
    var worstId = '-';
    final lap = Stopwatch()..start();
    for (final step in orch.runAiPlayersSteps(s)) {
      last = step;
      final us = lap.elapsedMicroseconds;
      lap.reset();
      sinceBreath += us;
      if (sinceBreath >= TurnService.slice.inMicroseconds) {
        pauses++;
        sinceBreath = 0;
      }
      if (ids.isNotEmpty && k < ids.length) {
        final id = ids[(first + k) % ids.length];
        perPlayer[id] = (perPlayer[id] ?? 0) + us;
        if (us > worst) {
          worst = us;
          worstId = id;
        }
      }
      k++;
    }
    final countries = sw.elapsedMicroseconds;
    sw.reset();

    // 3. The end of the round (towers, resources, research, fog, statistics) and the new state.
    final next = TurnService.finishRound(last, recordRound: true);
    final finish = sw.elapsedMicroseconds;
    sw.reset();
    notifier.updateState(next);
    final update = sw.elapsedMicroseconds;
    sw.reset();

    // 4. The event lines are printed together once the microtask runs (as the app does between two frames).
    await Future<void>.delayed(Duration.zero);
    final flush = sw.elapsedMicroseconds;

    if (_checksums) sums.add('${c.read(gameStateProvider).turn}:${GameRecorder.checksum(c.read(gameStateProvider))}');
    if (!measured) {
      perPlayer.clear();
      continue;
    }
    final total = side + countries + finish + update + flush;
    totals['side'] = totals['side']! + side;
    totals['countries'] = totals['countries']! + countries;
    totals['end'] = totals['end']! + finish + update;
    totals['flush'] = totals['flush']! + flush;
    playedRounds++;
    breaths += pauses;
    everyStep += k;
    final name = (c.read(gameStateProvider).playerManager.getPlayer(worstId)?.name ?? worstId).padRight(14);
    _out('${'$t'.padLeft(5)}  ${_ms(side)}    ${_ms(countries)}       $name ${_ms(worst)}  ${_ms(finish + update)}   ${_ms(flush)}   '
        '${_ms(total)}  ${'${_lines - linesBefore}'.padLeft(13)}  ${(_chars - charsBefore).toString().padLeft(6)}');
  }

  final all = totals.values.fold<int>(0, (a, b) => a + b);
  _out('');
  _out('--- ${playedRounds} rounds, ${(all / 1000).round()} ms of work, ${wall.elapsedMilliseconds} ms of wall time ---');
  for (final e in totals.entries) {
    _out('  ${e.key.padRight(10)} ${_ms(e.value)} ms  ${(100 * e.value / (all == 0 ? 1 : all)).toStringAsFixed(1).padLeft(5)} %  '
        '${_ms(e.value ~/ (playedRounds == 0 ? 1 : playedRounds))} ms a round');
  }
  _out('  printed: $_lines lines, ${(_chars / 1024).round()} KiB (${(_chars / 1024 / (playedRounds == 0 ? 1 : playedRounds)).round()} KiB a round)');
  final countriesTotal = totals['countries']!;
  final top = perPlayer.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  final fin = c.read(gameStateProvider);
  String nameOf(String id) => fin.playerManager.getPlayer(id)?.name ?? id;
  _out('  the countries that took the most time (of ${(countriesTotal / 1000).round()} ms):');
  for (final e in top.take(8)) {
    final cities = fin.buildings.where((b) => b.ownerID == e.key && b.type == BuildingType.cityCenter).length;
    final units = fin.units.where((u) => u.ownerID == e.key).length;
    _out('    ${nameOf(e.key).padRight(16)} ${_ms(e.value)} ms  ${(100 * e.value / (countriesTotal == 0 ? 1 : countriesTotal)).toStringAsFixed(1).padLeft(5)} %  cities $cities  units $units');
  }
  if (_sections) {
    final names = RuleBasedAgent.timings.keys.toList()..sort((a, b) => RuleBasedAgent.timings[b]!.compareTo(RuleBasedAgent.timings[a]!));
    _out('  parts of the agent turn (all agents, nested parts are counted twice):');
    for (final n in names.take(16)) {
      _out('    ${n.padRight(14)} ${_ms(RuleBasedAgent.timings[n]!)} ms');
    }
    _out('  path search: ${PathFinder.pathCalls} paths ${(PathFinder.pathMicros / 1000).round()} ms, '
        '${PathFinder.reachCalls} reaches ${(PathFinder.reachMicros / 1000).round()} ms');
  }
  if (_checksums) _out('  checksums by round: ${sums.join(' ')}');
  _out('  checksum of the last state: ${GameRecorder.checksum(fin)} (round ${fin.turn})');
  _out('  agent errors ${TurnOrchestrator.agentErrors}; at the end: buildings ${fin.buildings.length}, units ${fin.units.length}, round ${fin.turn}');
  final rounds = playedRounds == 0 ? 1 : playedRounds;
  final first = TurnService.firstBreath.inMilliseconds, later = TurnService.breath.inMilliseconds;
  _out('  waiting the app adds on top: $first ms before the first step + ${(breaths / rounds).toStringAsFixed(1)} pauses of $later ms a round = '
      '${(first + later * breaths / rounds).round()} ms (slice ${TurnService.slice.inMilliseconds} ms; a pause after every computer country '
      'would be ${(everyStep / rounds).toStringAsFixed(1)} pauses; a browser may round a 0 ms pause up to 4 ms)');
}
