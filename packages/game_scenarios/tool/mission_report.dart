import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

import '../test/support/blunt.dart';
import '../test/support/bot.dart';
import '../test/support/solutions.dart';
import 'mission_report_compare.dart';
import 'package:game_ai/internals.dart';

/// The table of the missions (section 16 of `docs/concept/central_ai/ConceptCentralAi.md`): three test players play
/// each mission, and what happened goes into one CSV line per mission and test player.
///
///   dart run tool/mission_report.dart [--chapters foundations,ww1] [--missions foundations_01] [--jobs N]
///       [--out report.csv]
///   dart run tool/mission_report.dart compare before.csv after.csv [--out report.md]
///
/// The test players are the model solution of the mission (`test/support/solutions.dart`), `blunt` (the whole army at
/// the nearest enemy) and `idle` (does nothing, 60 rounds). Everything is read from the states and the recorded commands
/// between the turns of the computer players, the refused commands from the line the engine prints for each turn, so
/// the computer players are not touched. The same code gives the same file apart from the column `ms`.
///
/// Columns: `result` (won, lost, open), `stars`, `rounds`, `losses` (units the player lost, as the mission counts them);
/// `first_hit` (the round in which a computer turn first hurt a unit or building of the player; empty: never);
/// `turns` (turns of computer sides at war with the player), `turns_beside` (those that began with an enemy fighter
/// within [besideTiles] tiles of one of the side's) and `turns_beside_no_attack` (of these, without any attack);
/// `enemy_units` (units those sides ever had) and `enemy_never_acted` (of these, never named by a command);
/// `agent_errors`, `refused` (commands of computer players the rules refused); `pieces` (units/orders per side in the
/// mission's definition, not counting what arrives later).
Future<void> main(List<String> args) async {
  CentralAi.install();
  String? opt(String name) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
  }

  void deliver(String text) {
    final out = opt('out');
    if (out == null) {
      stdout.write(text);
    } else {
      File(out).writeAsStringSync(text);
    }
  }

  if (args.firstOrNull == 'compare') {
    if (args.length < 3) {
      stderr.writeln('usage: mission_report.dart compare before.csv after.csv [--out report.md]');
      exit(64);
    }
    deliver(compareReports(File(args[1]).readAsStringSync(), File(args[2]).readAsStringSync()));
    return;
  }

  final chapters = opt('chapters')?.split(','), only = opt('missions')?.split(',');
  final ids = [
    for (final c in Campaign.chapters)
      if (chapters == null || chapters.contains(c.id))
        for (final m in c.missions)
          if (only == null || only.contains(m.id)) m.id,
  ];
  if (ids.isEmpty) {
    stderr.writeln('no mission chosen; chapters: ${Campaign.chapters.map((c) => c.id).join(', ')}');
    exit(64);
  }
  final jobs = int.tryParse(opt('jobs') ?? '') ?? Platform.numberOfProcessors;
  final watch = Stopwatch()..start();
  final rows = List<List<String>>.filled(ids.length, const []);
  var next = 0;
  // Each mission in an isolate of its own: nothing the engine keeps (ids, caches, counters) goes from one to the next.
  Future<void> worker() async {
    while (next < ids.length) {
      final i = next++;
      rows[i] = await _inIsolate(ids[i]);
      stderr.writeln('${ids[i]} done');
    }
  }

  await Future.wait([for (var j = 0; j < jobs; j++) worker()]);
  deliver('${[columns.join(','), for (final r in rows) ...r].join('\n')}\n');
  stderr.writeln('${ids.length} missions in ${watch.elapsed.inSeconds} s');
}

Future<List<String>> _inIsolate(String id) => Isolate.run(() => playMission(id));

/// How near an enemy counts as beside (Manhattan distance).
const besideTiles = 2;

/// The CSV lines of [id], one per test player.
List<String> playMission(String id) {
  CentralAi.install();
  Campaign.install();
  // The engine prints one line per computer turn: it names the side and what was refused.
  CentralPlayers.verbose = true;
  final chapter = Campaign.chapters.firstWhere((c) => c.missions.any((m) => m.id == id)).id;
  final pieces = _pieces(Campaign.byId(id)!);
  return [
    for (final (player, make, rounds) in <(String, void Function(Bot) Function(), int)>[
      ('solution', () => solutions[id]!(), 90),
      ('blunt', () => blunt, 90),
      ('idle', () => (Bot _) {}, 60),
    ])
      [id, chapter, player, ..._play(id, make(), rounds, pieces)].join(','),
  ];
}

String _pieces(Scenario mission) {
  final start = mission.start as PlacedStart;
  final orders = mission.objectives?.orders ?? const [];
  return [
    for (final side in start.sides)
      '${side.seat.id ?? side.seat.name}='
          '${side.pieces.where((p) => p.unit != null).length}/${orders.where((o) => o.side == side.seat.id).length}',
  ].join(';').replaceAll(',', ' ');
}

/// What a computer turn printed: who moved, how many commands were refused, whether the agent failed.
final _turnLine = RegExp(r'^\[AI\] turn \d+ (\S+) phase=.* rejected=\{(.*)\}$', dotAll: true);

/// Plays one game; the cells from `result` to `ms`.
List<Object> _play(String id, void Function(Bot) policy, int rounds, String pieces) {
  GameRng.seed(5);
  CentralPlayers.agentErrors = 0;
  final watch = Stopwatch()..start();
  final bot = Bot(id);
  final me = bot.me;
  String? mover;
  var refused = 0;
  int? firstHit;
  var turns = 0, beside = 0, besideNoAttack = 0;
  final enemyUnits = <String>{}, acted = <String>{};

  void note(GameState s) {
    for (final u in s.units) {
      if (u.ownerID != me && DiplomacyRules.atWar(s, me, u.ownerID)) enemyUnits.add(u.id);
    }
  }

  final recorder = GameRecorder.start(bot.state, deferState: true);
  var read = 1;
  // The commands recorded since the last call.
  List<Map<String, dynamic>> commands() {
    final lines = recorder.linesSoFar;
    final found = [
      for (; read < lines.length; read++)
        if (lines[read].startsWith('{"e":"cmd"')) (jsonDecode(lines[read]) as Map<String, dynamic>)['c'] as Map<String, dynamic>,
    ];
    for (final c in found) {
      acted.addAll([
        for (final key in const ['unitId', 'spyId']) if (c[key] case String unit) unit,
        for (final key in const ['unitIds', 'passengerIds']) if (c[key] case List units) ...units.cast<String>(),
      ]);
    }
    return found;
  }

  runZoned(() {
    for (var i = 0; i < rounds && !bot.state.isGameOver; i++) {
      policy(bot);
      if (bot.state.isGameOver) break;
      note(bot.state);
      commands(); // the player's own
      var before = bot.state;
      var after = before;
      mover = null;
      // With computer players in the game every step is the turn of one of them, and its line must have named it.
      final computers = before.playerManager.allPlayers.any((p) => p.isAI && !before.isEliminated(p.id));
      for (final step in bot.orchestrator.runAiPlayersSteps(before)) {
        after = step;
        final issued = commands();
        final side = mover;
        if (side == null && computers) {
          throw StateError('$id, round ${before.turn}: a computer player moved, but no "[AI] turn" line of the engine '
              'was recognised. The columns turns, beside and refused would silently be 0: adapt _turnLine of '
              'tool/mission_report.dart to what CentralPlayers prints.');
        }
        if (side != null && DiplomacyRules.atWar(before, me, side)) {
          turns++;
          if (_enemyBeside(before, side)) {
            beside++;
            if (!issued.any((c) => c['playerId'] == side && (c['type'] == 'attack' || c['type'] == 'airAttack'))) {
              besideNoAttack++;
            }
          }
        }
        if (firstHit == null && _hurt(before, step, me)) firstHit = before.turn;
        note(step);
        before = step;
        mover = null;
      }
      bot.state = TurnService.finishRound(after);
      note(bot.state);
    }
  }, zoneSpecification: ZoneSpecification(print: (self, parent, zone, line) {
    final turn = _turnLine.firstMatch(line);
    if (turn != null) {
      mover = turn.group(1);
      refused += RegExp(r': (\d+)(?=,|$)').allMatches(turn.group(2)!).fold(0, (s, m) => s + int.parse(m.group(1)!));
    } else if (line.contains(' failed: ')) {
      parent.print(zone, '$id: $line');
    }
  }));
  recorder.stop();

  final verdict = bot.verdict;
  final lost = bot.state.scenario!.objectives!.lost[me] ?? const <String, int>{};
  final unitNames = {for (final t in UnitType.values) t.name};
  return [
    verdict == null ? 'open' : (verdict.won ? 'won' : 'lost'),
    verdict?.stars ?? 0,
    verdict?.round ?? bot.state.turn,
    lost.entries.where((e) => unitNames.contains(e.key)).fold<int>(0, (s, e) => s + e.value),
    firstHit ?? '',
    turns,
    beside,
    besideNoAttack,
    enemyUnits.length,
    enemyUnits.difference(acted).length,
    CentralPlayers.agentErrors,
    refused,
    pieces,
    watch.elapsedMilliseconds,
  ];
}

/// Whether an enemy fighter stands within [besideTiles] of a fighter of [side].
bool _enemyBeside(GameState state, String side) {
  bool fighter(Unit u) => u.combatCapability != null && !state.isEmbarked(u.id);
  final own = [for (final u in state.units) if (u.ownerID == side && fighter(u)) u.position];
  return state.units.any((u) =>
      u.ownerID != side &&
      fighter(u) &&
      DiplomacyRules.atWar(state, side, u.ownerID) &&
      own.any((p) => p.manhattanDistance(u.position) <= besideTiles));
}

/// Whether a unit or building of [me] has less health in [after] than in [before], or is gone.
bool _hurt(GameState before, GameState after, String me) {
  final units = {for (final u in after.units) u.id: u.currentHealth};
  final buildings = {for (final b in after.buildings) if (b.ownerID == me) b.id: b.currentHealth};
  return before.units.any((u) => u.ownerID == me && (units[u.id] ?? -1) < u.currentHealth) ||
      before.buildings.any((b) => b.ownerID == me && (buildings[b.id] ?? -1) < b.currentHealth);
}
