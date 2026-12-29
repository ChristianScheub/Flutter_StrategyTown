import 'dart:async';
import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:riverpod/riverpod.dart';
import 'package:game_ai/internals.dart';

/// What carrying out the computer players' commands costs, without any deciding: WARMUP rounds are played as in
/// `europe_prof.dart` (side and countries `hardRules`), then the commands of ROUNDS rounds are recorded and applied
/// again REPEAT times with `executeCommand`. Prints the time a command type and checks the round checksums.
///
///   dart compile exe -DROUNDS=10 tool/replay_prof.dart -o /tmp/replay && /tmp/replay
const _seed = int.fromEnvironment('SEED', defaultValue: 1);
const _warmup = int.fromEnvironment('WARMUP', defaultValue: 80);
const _rounds = int.fromEnvironment('ROUNDS', defaultValue: 10);
const _repeat = int.fromEnvironment('REPEAT', defaultValue: 3);
const _level = String.fromEnvironment('LEVEL', defaultValue: 'hardRules');

typedef _Round = ({GameState start, int ids, List<({GameCommand c, int ids})> log, int checksum});

final _root = Zone.root;
void _out(String text) => _root.print(text);

void main() {
  CentralAi.install();
  runZonedGuarded(_run, (e, s) => _out('FAILED: $e\n$s'),
      zoneSpecification: ZoneSpecification(print: (self, parent, zone, line) {}));
}

void _run() {
  CentralPlayers.verbose = false;
  GameEventLog.enabled = false;
  GameRng.seed(_seed);
  final c = ProviderContainer();
  c.read(gameStarterProvider).startNow(europe2020, const GameSetup(levels: [_level]), faction: 'DEU');
  var s = c.read(gameStateProvider);
  final human = s.playerManager.humanPlayers.single.id;
  final orch = CentralPlayers();
  GameState play(GameState s) {
    s = orch.playPlayer(s, human, profile: AiSeat.resolve(_level)?.profile);
    for (final step in orch.runAiPlayersSteps(s)) {
      s = step;
    }
    return s;
  }

  for (var t = 1; t <= _warmup; t++) {
    s = TurnService.finishRound(play(s), recordRound: true);
  }
  final rounds = <_Round>[];
  for (var r = 0; r < _rounds; r++) {
    final recorder = GameRecorder.start(s);
    final ids = GameRng.idCalls;
    final end = play(s);
    recorder.stop();
    final log = [
      for (final line in recorder.lines.skip(1))
        if (jsonDecode(line) case {'e': 'cmd', 'i': final int i, 'c': final Map<String, dynamic> command})
          (c: CommandCodec.fromJson(command), ids: i),
    ];
    rounds.add((start: s, ids: ids, log: log, checksum: GameRecorder.checksum(end)));
    s = TurnService.finishRound(end, recordRound: true);
  }
  final commands = rounds.fold<int>(0, (a, r) => a + r.log.length);
  _out('rounds ${_warmup + 1}-${_warmup + _rounds}: units ${s.units.length} buildings ${s.buildings.length}, '
      'commands ${commands ~/ _rounds} a round, last checksum ${GameRecorder.checksum(s)}');
  _out('replaying $_repeat times');

  final micros = <String, int>{}, count = <String, int>{};
  var total = 0, mismatches = 0;
  final watch = Stopwatch();
  for (var k = 0; k < _repeat; k++) {
    for (final round in rounds) {
      GameRng.restoreIdStream(_seed, round.ids);
      var state = round.start;
      for (final entry in round.log) {
        GameRng.advanceIdsTo(entry.ids);
        watch
          ..reset()
          ..start();
        state = executeCommand(state, entry.c).state;
        final us = watch.elapsedTicks;
        total += us;
        micros[entry.c.type] = (micros[entry.c.type] ?? 0) + us;
        count[entry.c.type] = (count[entry.c.type] ?? 0) + 1;
      }
      if (GameRecorder.checksum(state) != round.checksum) mismatches++;
    }
  }
  double ms(int ticks) => ticks * 1000 / watch.frequency / _repeat / _rounds;
  _out('apply: ${ms(total).toStringAsFixed(0)} ms a round, checksum mismatches $mismatches');
  _out('type                 count/round   ms/round   us/command');
  for (final type in micros.keys.toList()..sort((a, b) => micros[b]! - micros[a]!)) {
    final n = count[type]! / _repeat / _rounds;
    _out('${type.padRight(20)} ${n.toStringAsFixed(0).padLeft(11)} ${ms(micros[type]!).toStringAsFixed(1).padLeft(10)} '
        '${(ms(micros[type]!) * 1000 / n).toStringAsFixed(1).padLeft(12)}');
  }
}
