import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'report.dart';
import 'runner.dart';
import 'scenarios.dart';
import 'sim.dart';

/// The behaviour lock: plays a fixed set of games and compares a fingerprint
/// of everything that happened with the one stored in `baseline/golden.json`.
///
/// What a fingerprint holds (all of it must stay equal for a speed-up):
///  * winner, last round, checksum of the final state, the chain of the
///    checksums of every round and the number of ids drawn (the same numbers
///    `tool/determinism_check.dart` prints),
///  * `trail`: a 64-bit hash of every command that was accepted, in order (the
///    computer players' decisions, everyone's moves) and of every round mark,
///  * `stateTrail`: a 64-bit hash of the whole state (as JSON) every 25 rounds
///    and at the end, which also covers what the checksum leaves out.
///
///   dart run tool/bench/bench.dart golden [--check|--update] [--suite quick|full]
///       [--jobs N] [--only a,b] [--lines] [--exe label=path[@cwd]]
///
/// With two `--exe` programs (base first) the two play the games and are
/// compared with each other instead of with the file: a change against the
/// real base commit, not only against the stored fingerprints.
const goldenPath = 'tool/bench/baseline/golden.json';

GameSpec? specByName(String name) {
  for (final s in scenarios) {
    if (s.spec?.name == name) return s.spec;
  }
  for (final s in lockExtras) {
    if (s.name == name) return s;
  }
  return null;
}

Future<int> goldenCommand(List<String> args, List<Target> targets) async {
  final target = targets.first;
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final suite = opt('suite', 'quick');
  final update = args.contains('--update');
  final jobs = int.parse(opt('jobs', '${math.max(1, math.min(4, Platform.numberOfProcessors))}'));
  final only = opt('only', '').split(',').where((s) => s.isNotEmpty).toSet();
  if (update && (suite != 'full' || args.contains('--only'))) {
    // A partial update would leave the other entries from another code state.
    stderr.writeln('--update needs the whole lock: use `golden --suite full --update`, without --only.');
    return 2;
  }
  var specs = lockSpecs(quick: suite != 'full');
  if (only.isNotEmpty) specs = [for (final s in specs) if (only.contains(s.name)) s];
  if (specs.isEmpty) {
    stderr.writeln('no game selected');
    return 2;
  }

  if (targets.length == 2) return _compareTwo(specs, targets, jobs);
  stderr.writeln('behaviour lock: ${specs.length} games, $jobs at a time (${update ? 'update' : 'check'})');
  final results = <String, Map<String, dynamic>>{};
  final queue = [...specs];
  final failures = <String>[];
  Future<void> worker() async {
    while (queue.isNotEmpty) {
      final spec = queue.removeAt(0);
      final w = Stopwatch()..start();
      try {
        results[spec.name] = await runChild(target, 'verify', spec.name);
        stderr.writeln('  ${spec.name.padRight(22)} ${(w.elapsedMilliseconds / 1000).toStringAsFixed(1)} s');
      } catch (e) {
        failures.add('${spec.name}: $e');
      }
    }
  }

  await Future.wait([for (var i = 0; i < jobs; i++) worker()]);
  if (failures.isNotEmpty) {
    for (final f in failures) {
      stderr.writeln('FAILED $f');
    }
    return 2;
  }

  if (args.contains('--lines')) {
    // The format of tool/determinism_check.dart, to compare with it by eye.
    for (final spec in specs) {
      final b = results[spec.name]!['behaviour'] as Map<String, dynamic>;
      print('players ${spec.players} seed ${spec.seed}: winner ${b['winner']}, turn ${b['turn']}, '
          'final ${b['final']}, rounds ${b['rounds']}, ids ${b['ids']}  [${spec.name}]');
    }
  }

  final file = File(goldenPath);
  final stored = file.existsSync()
      ? jsonDecode(file.readAsStringSync()) as Map<String, dynamic>
      : <String, dynamic>{'schema': 1, 'games': <String, dynamic>{}};
  final games = Map<String, dynamic>.from(stored['games'] as Map);

  final rows = <List<String>>[];
  var bad = 0, changed = 0;
  for (final spec in specs) {
    final r = results[spec.name]!;
    final now = {
      'spec': spec.hash,
      'about': spec.description,
      'behaviour': r['behaviour'],
      'verify': r['verify'],
    };
    final old = games[spec.name] as Map<String, dynamic>?;
    String status;
    if (old == null) {
      status = update ? 'added' : 'NOT IN LOCK';
      if (!update) bad++;
    } else if (old['spec'] != spec.hash) {
      status = update ? 'scenario updated' : 'SCENARIO CHANGED';
      update ? changed++ : bad++;
    } else {
      final why = _differences(old, now);
      status = why.isEmpty ? 'identical' : (update ? 'UPDATED: $why' : 'DIFFERENT: $why');
      if (why.isNotEmpty) {
        update ? changed++ : bad++;
      }
    }
    final b = r['behaviour'] as Map<String, dynamic>;
    final v = r['verify'] as Map<String, dynamic>;
    rows.add([spec.name, '${b['winner']}', '${b['turn']}', '${v['commands']}', '${v['trail']}', status]);
    if (update) games[spec.name] = now;
  }

  print(table(['game', 'winner', 'round', 'commands', 'command trail', 'vs lock'], rows, left: {0, 1, 4, 5}));
  if (update) {
    final stale = games.keys.where((k) => !specs.any((s) => s.name == k)).toList();
    stale.forEach(games.remove); // games that are no longer in the lock
    final sorted = {for (final k in (games.keys.toList()..sort())) k: games[k]};
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('${const JsonEncoder.withIndent(' ').convert({
          'schema': 1,
          'note': 'Fingerprints of fixed games. Change them only when the game is MEANT to play differently '
              '(a rule or an AI change), never for a speed-up. See tool/bench/README.md.',
          'meta': {
            // The game code these fingerprints describe (a commit with local changes is not a reference).
            'commit': _git(['rev-parse', '--short', 'HEAD']),
            'dirty': _git(['status', '--porcelain', '--', '../../packages/game_core/lib', '../../packages/game_ai/lib']).isNotEmpty,
            'dart': Platform.version.split(' ').first,
            'time': DateTime.now().toUtc().toIso8601String(),
          },
          'games': sorted,
        })}\n');
    print('\nwrote $goldenPath (${sorted.length} games; $changed changed, ${stale.length} removed)');
    return 0;
  }
  if (bad > 0) {
    print('\nBEHAVIOUR LOCK BROKEN in $bad game(s): the game or the computer players now play differently.');
    print('If that is the aim of the change, run `golden --update` and say so in the pull request;');
    print('a speed-up must never need that.');
    return 1;
  }
  print('\nbehaviour lock holds: ${specs.length} games identical (commands, rounds and state).');
  return 0;
}

/// Names the parts of the fingerprint that differ.
String _differences(Map<String, dynamic> a, Map<String, dynamic> b) {
  final out = <String>[];
  final ba = a['behaviour'] as Map<String, dynamic>, bb = b['behaviour'] as Map<String, dynamic>;
  for (final k in bb.keys) {
    if ('${ba[k]}' != '${bb[k]}') out.add('$k ${ba[k]} -> ${bb[k]}');
  }
  final va = a['verify'] as Map<String, dynamic>, vb = b['verify'] as Map<String, dynamic>;
  for (final k in vb.keys) {
    if (k == 'checkpoints') continue; // only there to tell where the trail parts
    if ('${va[k]}' != '${vb[k]}') out.add(k == 'trail' ? 'trail${_divergence(va, vb)}' : k);
  }
  return out.join(', ');
}

/// Two programs play the same games; every fingerprint must be equal.
Future<int> _compareTwo(List<GameSpec> specs, List<Target> targets, int jobs) async {
  stderr.writeln('behaviour lock, ${targets[0].label} against ${targets[1].label}: ${specs.length} games, $jobs at a time');
  final results = <String, List<Map<String, dynamic>>>{};
  final queue = [...specs];
  final failures = <String>[];
  Future<void> worker() async {
    while (queue.isNotEmpty) {
      final spec = queue.removeAt(0);
      try {
        final pair = await Future.wait([for (final t in targets) runChild(t, 'verify', spec.name)]);
        results[spec.name] = pair;
        stderr.writeln('  ${spec.name}');
      } catch (e) {
        failures.add('${spec.name}: $e');
      }
    }
  }

  await Future.wait([for (var i = 0; i < math.max(1, jobs ~/ 2); i++) worker()]);
  if (failures.isNotEmpty) {
    failures.forEach(stderr.writeln);
    return 2;
  }
  final rows = <List<String>>[];
  var bad = 0;
  for (final spec in specs) {
    final a = results[spec.name]![0], b = results[spec.name]![1];
    final why = _differences({'behaviour': a['behaviour'], 'verify': a['verify']},
        {'behaviour': b['behaviour'], 'verify': b['verify']});
    if (why.isNotEmpty) bad++;
    final v = b['verify'] as Map<String, dynamic>;
    rows.add([spec.name, '${v['commands']}', '${v['trail']}', why.isEmpty ? 'identical' : 'DIFFERENT: $why']);
  }
  print(table(['game', 'commands', 'command trail', '${targets[1].label} vs ${targets[0].label}'], rows, left: {0, 2, 3}));
  if (bad > 0) {
    print('\n$bad game(s) are played differently: ${targets[1].label} is not behaviour-neutral.');
    return 1;
  }
  print('\nidentical: ${specs.length} games, every command, round and state.');
  return 0;
}

/// Where the command trails of two runs part ways, as far as the checkpoints
/// (every 10 rounds) tell: a difference in the first rounds is usually a real
/// change of play, one very late often a close decision that tipped over.
String _divergence(Map<String, dynamic> a, Map<String, dynamic> b) {
  final ca = a['checkpoints'] as Map<String, dynamic>?, cb = b['checkpoints'] as Map<String, dynamic>?;
  if (ca == null || cb == null) return '';
  final rounds = ca.keys.map(int.parse).toList()..sort();
  var previous = 0;
  for (final r in rounds) {
    if ('${ca['$r']}' != '${cb['$r']}') return previous == 0 ? ' first differs by round $r' : ' first differs in rounds ${previous + 1}-$r';
    previous = r;
  }
  return ' first differs after round $previous';
}

String _git(List<String> args) {
  try {
    final r = Process.runSync('git', args);
    return r.exitCode == 0 ? (r.stdout as String).trim() : '';
  } catch (_) {
    return '';
  }
}
