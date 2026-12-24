import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:riverpod/riverpod.dart';

/// PROTOTYPE, not for merging: can the computer players of a late Europe 2020 round use several cores?
/// MODE=measure  sequential rounds: time per country and module, apply-only replay, and what each country would order
///               when deciding from the state at the start of the round.
/// MODE=parallel K long-lived isolates with their own replica; all countries decide from the round's start state.
/// MODE=duel     every other country decides from a stale state (WAVE countries at a time), who ends stronger.
const _mode = String.fromEnvironment('MODE', defaultValue: 'measure');
const _seed = int.fromEnvironment('SEED', defaultValue: 1);
const _warmup = int.fromEnvironment('WARMUP', defaultValue: 80);
const _rounds = int.fromEnvironment('ROUNDS', defaultValue: 50);
const _every = int.fromEnvironment('EVERY', defaultValue: 5); // speculate in every n-th round
const _level = 'hardRules';
const _block = 3000; // ids set aside for one country's turn

Future<void> main(List<String> args) async {
  await runZonedGuarded(() async {
    if (_mode == 'measure') await _measure();
    if (_mode == 'parallel') await _parallel(args.map(int.parse).toList());
    if (_mode == 'duel') _duel(int.parse(args[0]), int.parse(args[1]), int.parse(args[2]));
  }, (e, st) => _out('FAILED $e\n$st'),
      zoneSpecification: ZoneSpecification(print: (s, p, z, line) {
        if (line.contains('failed')) stdout.writeln(line);
      }));
}

void _out(String s) => stdout.writeln(s);
String _ms(num micros) => (micros / 1000).toStringAsFixed(0);

typedef Game = ({GameState state, String human, TurnOrchestrator orch});

Game _start(int seed) {
  TurnOrchestrator.verbose = false;
  GameEventLog.enabled = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  c.read(gameStarterProvider).startNow(europe2020, const GameSetup(levels: [_level]), faction: 'DEU');
  final s = c.read(gameStateProvider);
  return (state: s, human: s.playerManager.humanPlayers.single.id, orch: TurnOrchestrator());
}

/// The turn order of a round: the autopilot's side, then the computer countries, rotating.
List<String> _order(GameState s, String human) {
  final ids = [for (final p in s.playerManager.allPlayers) if (p.isAI && !s.isEliminated(p.id)) p.id];
  final first = s.turn % ids.length;
  return [human, for (var i = 0; i < ids.length; i++) ids[(first + i) % ids.length]];
}

typedef Cmd = ({GameCommand c, int ids});

/// One sequential round as the app plays it; [perCountry] gets the microseconds and commands of every turn.
GameState _sequential(Game g, GameState s, {Map<String, int>? perCountry, List<Cmd>? log, Map<String, List<Cmd>>? byId}) {
  List<Cmd> current = [];
  AgentSession.observer = (c, ids) => current.add((c: c, ids: ids));
  final watch = Stopwatch()..start();
  void done(String id) {
    perCountry?[id] = watch.elapsedMicroseconds;
    byId?[id] = current;
    log?.addAll(current);
    current = [];
    watch.reset();
  }

  final order = _order(s, g.human);
  s = g.orch.playPlayer(s, g.human, profile: AiSeat.resolve(_level));
  done(g.human);
  var k = 1;
  for (final step in g.orch.runAiPlayersSteps(s)) {
    s = step;
    done(order[k++]);
  }
  AgentSession.observer = null;
  return s;
}

/// [id] takes its turn on [s]; the commands the rules accepted.
(List<Cmd>, int, GameState) _decide(TurnOrchestrator orch, GameState s, String id) {
  final cmds = <Cmd>[];
  AgentSession.observer = (c, ids) => cmds.add((c: c, ids: ids));
  final session = AgentSession(s, id);
  final watch = Stopwatch()..start();
  orch.allRuleLogic[id]!.playTurn(session);
  final us = watch.elapsedMicroseconds;
  AgentSession.observer = null;
  return (cmds, us, session.real);
}

Future<TurnOrchestrator> _cloneOf(TurnOrchestrator o) => Isolate.run(() => o);

/// Commands as text, with ids made during the turn numbered by first appearance.
List<String> _norm(List<Cmd> cmds, Set<String> known) {
  final names = <String, String>{};
  return [
    for (final c in cmds)
      jsonEncode(CommandCodec.toJson(c.c).map((k, v) => MapEntry(
          k, (k.endsWith('Id') && k != 'playerId' && v is String && !known.contains(v)) ? names.putIfAbsent(v, () => 'new${names.length}') : v)))
  ];
}

// ---------------------------------------------------------------------------------------------- measure

Future<void> _measure() async {
  final g = _start(_seed);
  var s = g.state;
  final wall = Stopwatch()..start();
  for (var t = 1; t <= _warmup; t++) {
    s = TurnService.finishRound(_sequential(g, s), recordRound: true);
  }
  _out('warm-up $_warmup rounds ${wall.elapsed.inSeconds} s; units ${s.units.length} buildings ${s.buildings.length}');
  RuleBasedAgent.measure = true;
  PathFinder.measure = true;
  var total = 0, endT = 0, replayApply = 0, replayEnd = 0, commands = 0, bad = 0;
  var sum = 0, maxSum = 0, lpt4 = 0, lpt2 = 0, wave4 = 0, wave8 = 0, serialApplyInTurns = 0;
  final perId = <String, int>{};
  // speculation
  var spCountries = 0, spIdentical = 0, spCmds = 0, spRejected = 0, spWithReject = 0, spTime = 0, spLiveTime = 0, spApply = 0;
  var identicalTime = 0;
  final rejectedBy = <String, int>{}, issuedBy = <String, int>{};
  for (var r = 0; r < _rounds; r++) {
    final s0 = s;
    final ids0 = GameRng.idCalls;
    final order = _order(s0, g.human);
    Map<String, List<Cmd>>? spec;
    final specTimes = <String, int>{};
    if (r % _every == 0) {
      final shadow = await _cloneOf(g.orch);
      RuleBasedAgent.measure = false;
      PathFinder.measure = false;
      spec = {};
      for (var k = 0; k < order.length; k++) {
        GameRng.advanceIdsTo(ids0 + k * _block);
        final (cmds, us, _) = _decide(shadow, s0, order[k]);
        spec[order[k]] = cmds;
        specTimes[order[k]] = us;
      }
      // Apply all of them in turn order.
      GameRng.restoreIdStream(_seed, ids0);
      var cur = s0;
      final w = Stopwatch()..start();
      for (final id in order) {
        var rej = 0;
        for (final c in spec[id]!) {
          GameRng.advanceIdsTo(c.ids);
          final res = executeCommand(cur, c.c);
          issuedBy[c.c.type] = (issuedBy[c.c.type] ?? 0) + 1;
          if (res.ok) {
            cur = res.state;
          } else {
            rej++;
            rejectedBy[c.c.type] = (rejectedBy[c.c.type] ?? 0) + 1;
          }
        }
        spCmds += spec[id]!.length;
        spRejected += rej;
        if (rej > 0) spWithReject++;
      }
      spApply += w.elapsedMicroseconds;
      GameRng.restoreIdStream(_seed, ids0);
      RuleBasedAgent.measure = true;
      PathFinder.measure = true;
    }

    final times = <String, int>{};
    final log = <Cmd>[];
    final byId = <String, List<Cmd>>{};
    final watch = Stopwatch()..start();
    s = _sequential(g, s0, perCountry: times, log: log, byId: byId);
    final played = watch.elapsedMicroseconds;
    final before = s;
    s = TurnService.finishRound(s, recordRound: true);
    final end = watch.elapsedMicroseconds - played;
    total += played + end;
    endT += end;
    commands += log.length;

    // The same round from the commands alone (what a replica has to do).
    final idsAfter = GameRng.idCalls;
    GameRng.restoreIdStream(_seed, ids0);
    var cur = s0;
    final w = Stopwatch()..start();
    for (final c in log) {
      GameRng.advanceIdsTo(c.ids);
      cur = executeCommand(cur, c.c).state;
    }
    final a = w.elapsedMicroseconds;
    replayApply += a;
    final endState = TurnService.finishRound(cur);
    replayEnd += w.elapsedMicroseconds - a;
    if (GameRecorder.checksum(endState) != GameRecorder.checksum(s)) bad++;
    if (GameRecorder.checksum(cur) != GameRecorder.checksum(before)) bad++;
    GameRng.restoreIdStream(_seed, idsAfter);

    if (spec != null) {
      final known = {for (final u in s0.units) u.id, for (final b in s0.buildings) b.id};
      for (final id in order) {
        spCountries++;
        spTime += specTimes[id]!;
        spLiveTime += times[id]!;
        final x = _norm(spec[id]!, known), y = _norm(byId[id]!, known);
        if (x.length == y.length && Iterable.generate(x.length).every((i) => x[i] == y[i])) {
          spIdentical++;
          identicalTime += times[id]!;
        }
      }
    }

    // What side by side could give, from this round's times.
    final v = [for (final id in order) times[id]!];
    for (final id in order) {
      perId[id] = (perId[id] ?? 0) + times[id]!;
    }
    sum += v.fold(0, (a, b) => a + b);
    maxSum += v.reduce((a, b) => a > b ? a : b);
    int lpt(int n) {
      final load = List.filled(n, 0);
      for (final x in [...v]..sort((a, b) => b - a)) {
        var m = 0;
        for (var i = 1; i < n; i++) {
          if (load[i] < load[m]) m = i;
        }
        load[m] += x;
      }
      return load.reduce((a, b) => a > b ? a : b);
    }

    lpt4 += lpt(4);
    lpt2 += lpt(2);
    for (var i = 0; i < v.length; i += 4) {
      wave4 += v.sublist(i, i + 4 > v.length ? v.length : i + 4).reduce((a, b) => a > b ? a : b);
    }
    for (var i = 0; i < v.length; i += 8) {
      final part = v.sublist(i, i + 8 > v.length ? v.length : i + 8)..sort((a, b) => b - a);
      final load = [0, 0, 0, 0];
      for (final x in part) {
        load.sort();
        load[0] += x;
      }
      load.sort();
      wave8 += load.last;
    }
    if ((r + 1) % 10 == 0) _out('round ${s.turn - 1}: ${_ms(played + end)} ms, commands ${log.length}, units ${s.units.length}');
  }
  final n = _rounds;
  _out('');
  _out('rounds ${_warmup + 1}-${_warmup + _rounds}: units ${s.units.length} buildings ${s.buildings.length}, checksum ${GameRecorder.checksum(s)}, replay mismatches $bad');
  _out('per round (ms): total ${_ms(total / n)}  turns ${_ms(sum / n)}  end ${_ms(endT / n)}  | replay: apply ${_ms(replayApply / n)} end ${_ms(replayEnd / n)}  commands ${commands ~/ n}');
  _out('per round (ms) turns: largest country ${_ms(maxSum / n)}, 2 workers ${_ms(lpt2 / n)}, 4 workers ${_ms(lpt4 / n)}, waves of 4 ${_ms(wave4 / n)}, waves of 8 ${_ms(wave8 / n)}');
  _out('modules (ms per round, nested counted twice):');
  final names = RuleBasedAgent.timings.keys.toList()..sort((a, b) => RuleBasedAgent.timings[b]!.compareTo(RuleBasedAgent.timings[a]!));
  for (final m in names) {
    _out('  ${m.padRight(12)} ${_ms(RuleBasedAgent.timings[m]! / n)}');
  }
  _out('  path search: paths ${_ms(PathFinder.pathMicros / n)} (${PathFinder.pathCalls ~/ n}), reaches ${_ms(PathFinder.reachMicros / n)} (${PathFinder.reachCalls ~/ n})');
  _out('countries (ms per round, share of turns):');
  final ids = perId.keys.toList()..sort((a, b) => perId[b]!.compareTo(perId[a]!));
  for (final id in ids) {
    final name = s.playerManager.getPlayer(id)?.name ?? id;
    final units = s.units.where((u) => u.ownerID == id).length;
    _out('  ${name.padRight(16)} ${_ms(perId[id]! / n).padLeft(5)} ${(100 * perId[id]! / sum).toStringAsFixed(1).padLeft(5)} %  units $units');
  }
  _out('speculation on the round start state (every ${_every}th round): countries $spCountries, identical orders $spIdentical '
      '(${(100 * identicalTime / spLiveTime).toStringAsFixed(1)} % of the time), commands $spCmds, rejected $spRejected '
      '(${(100 * spRejected / spCmds).toStringAsFixed(1)} %), countries with a rejection $spWithReject, decide time ${_ms(spTime)} vs live ${_ms(spLiveTime)} ms');
  for (final t in issuedBy.keys) {
    _out('  ${t.padRight(18)} issued ${issuedBy[t]} rejected ${rejectedBy[t] ?? 0}');
  }
}

// ---------------------------------------------------------------------------------------------- parallel

void _idsOf(int round, int k) => GameRng.seedIds(Object.hash(_seed, round, k) & 0x3fffffff);

void _worker((SendPort, GameState, TurnOrchestrator, String) init) {
  final (out, start, orch, _) = init;
  var s = start;
  TurnOrchestrator.verbose = false;
  GameEventLog.enabled = false;
  GameRng.seed(_seed);
  final inbox = ReceivePort();
  out.send(inbox.sendPort);
  runZonedGuarded(() {
    inbox.listen((m) {
      if (m is List<(String, int)>) {
        final w = Stopwatch()..start();
        for (final (id, k) in m) {
          _idsOf(s.turn, k);
          final (cmds, us, _) = _decide(orch, s, id);
          out.send((k, cmds, us));
        }
        out.send(('decided', w.elapsedMicroseconds));
      } else if (m is (List<(int, Cmd)>, bool)) {
        final w = Stopwatch()..start();
        var block = -1;
        for (final (k, c) in m.$1) {
          if (k != block) _idsOf(s.turn, block = k);
          GameRng.advanceIdsTo(c.ids);
          s = executeCommand(s, c.c).state;
        }
        s = TurnService.finishRound(s);
        out.send(('committed', w.elapsedMicroseconds, m.$2 ? GameRecorder.checksum(s) : 0));
      } else if (m == null) {
        inbox.close();
        Isolate.exit();
      }
    });
  }, (e, st) => stdout.writeln('worker failed $e\n$st'));
}

Future<void> _parallel(List<int> counts) async {
  final g = _start(_seed);
  var s = g.state;
  for (var t = 1; t < _warmup; t++) {
    s = TurnService.finishRound(_sequential(g, s), recordRound: true);
  }
  final times = <String, int>{};
  s = TurnService.finishRound(_sequential(g, s, perCountry: times), recordRound: true);
  _out('warm-up done: units ${s.units.length} buildings ${s.buildings.length} cores ${Platform.numberOfProcessors}');
  final start = s;
  final ids0 = GameRng.idCalls;
  final copies = [for (var i = 0; i <= counts.length; i++) await _cloneOf(g.orch)];

  // Sequential, from the same state.
  GameRng.restoreIdStream(_seed, ids0);
  var sw = Stopwatch()..start();
  var cur = start;
  final seqGame = (state: start, human: g.human, orch: copies.removeLast());
  for (var r = 0; r < _rounds; r++) {
    cur = TurnService.finishRound(_sequential(seqGame, cur));
  }
  _out('sequential: ${_ms(sw.elapsedMicroseconds / _rounds)} ms a round; units ${cur.units.length}; rss ${ProcessInfo.currentRss >> 20} MB');

  for (final n in counts) {
    final orch = copies.removeLast();
    final rss0 = ProcessInfo.currentRss >> 20;
    // Countries to workers, the heaviest of the last warm-up round first.
    final order0 = _order(start, g.human);
    final load = List.filled(n, 0);
    final owner = <String, int>{};
    for (final id in [...order0]..sort((a, b) => times[b]! - times[a]!)) {
      var m = 0;
      for (var i = 1; i < n; i++) {
        if (load[i] < load[m]) m = i;
      }
      load[m] += times[id]!;
      owner[id] = m;
    }
    final sendTo = <SendPort>[];
    final streams = <StreamIterator<dynamic>>[];
    sw = Stopwatch()..start();
    for (var i = 0; i < n; i++) {
      final port = ReceivePort();
      await Isolate.spawn(_worker, (port.sendPort, start, orch, g.human));
      final it = StreamIterator<dynamic>(port);
      await it.moveNext();
      sendTo.add(it.current as SendPort);
      streams.add(it);
    }
    final spawn = sw.elapsedMilliseconds;
    var s = start;
    var rejected = 0, commands = 0, decideMax = 0, decideSum = 0, commitMax = 0, applyMain = 0, endMain = 0, mism = 0, rssMax = 0;
    final wall = Stopwatch()..start();
    for (var r = 0; r < _rounds; r++) {
      final order = _order(s, g.human);
      for (var i = 0; i < n; i++) {
        sendTo[i].send([for (var k = 0; k < order.length; k++) if (owner[order[k]] == i) (order[k], k)]);
      }
      final got = <int, List<Cmd>>{};
      final accepted = <(int, Cmd)>[];
      var next = 0;
      void apply() {
        final w = Stopwatch()..start();
        while (got.containsKey(next)) {
          _idsOf(s.turn, next);
          for (final c in got[next]!) {
            GameRng.advanceIdsTo(c.ids);
            final res = executeCommand(s, c.c);
            commands++;
            if (res.ok) {
              s = res.state;
              accepted.add((next, c));
            } else {
              rejected++;
            }
          }
          next++;
        }
        applyMain += w.elapsedMicroseconds;
      }

      var slowest = 0, slowCommit = 0;
      final checks = <int>[];
      await Future.wait([
        for (var i = 0; i < n; i++)
          () async {
            while (await streams[i].moveNext()) {
              final m = streams[i].current;
              if (m is (int, List<Cmd>, int)) {
                got[m.$1] = m.$2;
                apply();
              } else if (m is (String, int, int)) {
                // the commit of the round before, done just before deciding
                if (m.$2 > slowCommit) slowCommit = m.$2;
                checks.add(m.$3);
              } else if (m is (String, int)) {
                decideSum += m.$2;
                if (m.$2 > slowest) slowest = m.$2;
                break;
              }
            }
          }()
      ]);
      decideMax += slowest;
      commitMax += slowCommit;
      final verify = r == _rounds - 1;
      for (final p in sendTo) {
        p.send((accepted, verify));
      }
      final w = Stopwatch()..start();
      s = TurnService.finishRound(s);
      endMain += w.elapsedMicroseconds;
      if (ProcessInfo.currentRss >> 20 > rssMax) rssMax = ProcessInfo.currentRss >> 20;
      if (verify) {
        final mine = GameRecorder.checksum(s);
        for (final it in streams) {
          await it.moveNext();
          if ((it.current as (String, int, int)).$3 != mine) mism++;
        }
      }
    }
    _out('$n workers: ${_ms(wall.elapsedMicroseconds / _rounds)} ms a round; per round: slowest worker deciding ${_ms(decideMax / _rounds)} '
        '(all workers summed ${_ms(decideSum / _rounds)}), replica update ${_ms(commitMax / (_rounds - 1))}, main apply ${_ms(applyMain / _rounds)}, '
        'main end ${_ms(endMain / _rounds)}; commands ${commands ~/ _rounds}, rejected ${(100 * rejected / commands).toStringAsFixed(1)} %; '
        'units ${s.units.length}; replica mismatches $mism; spawn $spawn ms; rss $rss0 -> max $rssMax MB');
    for (final p in sendTo) {
      p.send(null);
    }
  }
  exit(0);
}

// ---------------------------------------------------------------------------------------------- duel

/// Countries of group [group] (by their place in the player list, odd or even) decide from the state at the start of
/// their wave of [wave] turns, the others from the live state; [until] rounds. wave 1 = the game as it is.
void _duel(int seed, int wave, int group) {
  var g = _start(seed);
  var s = g.state;
  const until = int.fromEnvironment('UNTIL', defaultValue: 100);
  final players = [for (final p in s.playerManager.allPlayers) p.id];
  bool stale(String id) => players.indexOf(id) % 2 == group;
  // create the agents
  s = TurnService.finishRound(_sequential(g, s));
  var issued = 0, rejected = 0;
  for (var t = 2; t <= until && !s.isGameOver; t++) {
    final order = _order(s, g.human).where((id) => !s.isEliminated(id)).toList();
    var seen = s;
    for (var k = 0; k < order.length; k++) {
      final id = order[k];
      if (k % wave == 0) seen = s;
      if (s.isEliminated(id)) continue;
      final own = stale(id) && !seen.isEliminated(id);
      _idsOf(s.turn, k);
      final (cmds, _, after) = _decide(g.orch, own ? seen : s, id);
      if (!own || identical(seen, s)) {
        s = after;
        continue;
      }
      _idsOf(s.turn, k);
      for (final c in cmds) {
        GameRng.advanceIdsTo(c.ids);
        final res = executeCommand(s, c.c);
        issued++;
        if (res.ok) {
          s = res.state;
        } else {
          rejected++;
        }
      }
    }
    s = TurnService.finishRound(s);
  }
  final score = {for (final x in StatsService.ofEach(s, players.where((p) => !s.isEliminated(p)).toList())) x.playerId: x};
  String sumOf(bool st) {
    var sc = 0.0, cities = 0, army = 0.0, alive = 0;
    for (final id in players) {
      final x = score[id];
      if (stale(id) != st || x == null) continue;
      alive++;
      sc += x.total;
      cities += x.cities;
      army += x.armyStrength;
    }
    return 'alive $alive cities $cities score ${sc.round()} army ${army.round()}';
  }

  _out('DUEL seed $seed wave $wave group $group round ${s.turn}: stale[${sumOf(true)}] live[${sumOf(false)}] '
      'stale commands $issued rejected ${issued == 0 ? 0 : (100 * rejected / issued).toStringAsFixed(1)} %');
}
