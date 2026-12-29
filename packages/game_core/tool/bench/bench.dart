import 'dart:convert';
import 'dart:io';

import 'engine_ops.dart';
import 'fixed_calls.dart';
import 'golden.dart';
import 'report.dart';
import 'runner.dart';
import 'scenarios.dart';
import 'selftest.dart';
import 'sim.dart';
import 'package:game_core/game_core.dart' show CentralAi;

/// Benchmark of the game: how long the computer players and the engine take,
/// in tables, plus the lock that tells whether the game still plays as before.
///
///   dart run tool/bench/bench.dart                 quick suite, tables, compared with the baseline
///   dart run tool/bench/bench.dart run --suite full --reps 5 --out result.json
///   dart run tool/bench/bench.dart golden          does the game still play exactly as before?
///   dart run tool/bench/bench.dart compare base.json head.json
///   dart run tool/bench/bench.dart modules [--only a,b]   only the time per AI module (military, hunt, diplomacy ...)
///   dart run tool/bench/bench.dart list
///   dart run tool/bench/bench.dart selftest       checks of this tool itself (by hand; not in `dart test`, not in a pipeline)
///
/// For numbers that mean something compile it first (`bash tool/bench/run.sh`
/// does): `dart compile exe tool/bench/bench.dart -o /tmp/bench`.
/// Run from `packages/game_core`.
const baselineDir = 'tool/bench/baseline';

Future<void> main(List<String> args) async {
  CentralAi.install();
  final cmd = args.isEmpty || args.first.startsWith('--') ? 'run' : args.first;
  final rest = args.isEmpty || args.first.startsWith('--') ? args : args.sublist(1);
  int code;
  try {
    switch (cmd) {
      case 'run':
        code = await runCommand(rest);
      case 'golden':
        final t = _explicitTargets(rest);
        code = await goldenCommand(rest, t.isEmpty ? [selfTarget()] : t);
      case 'compare':
        code = compareCommand(rest);
      case 'list':
        code = listCommand();
      case 'selftest':
        code = selftestCommand();
      case 'modules':
        code = await modulesCommand(rest);
      case 'child':
        code = childCommand(rest);
      default:
        stderr.writeln('unknown command "$cmd" (run, golden, compare, list)');
        code = 64;
    }
  } finally {
    cleanUp();
  }
  // A normal end lets a profiler (cpuprof.dart) catch the program at its exit.
  if (code != 0) exit(code);
}

String _opt(List<String> args, String name, String fallback) {
  final i = args.indexOf('--$name');
  return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
}

List<Target> _explicitTargets(List<String> args) => [
      for (var i = 0; i < args.length - 1; i++)
        if (args[i] == '--exe') parseTarget(args[i + 1]),
    ];

int listCommand() {
  final rows = [
    for (final s in scenarios) [s.name, s.quick ? 'quick' : 'full', s.kind.name, s.about],
  ];
  print(table(['scenario', 'suite', 'kind', 'what it is'], rows, left: {0, 1, 2, 3}));
  print('\nbehaviour lock: ${lockSpecs(quick: true).length} games (quick), ${lockSpecs(quick: false).length} (full)');
  return 0;
}

int compareCommand(List<String> args) {
  if (args.length < 2) {
    stderr.writeln('usage: compare <base.json> <head.json>');
    return 64;
  }
  final base = jsonDecode(File(args[0]).readAsStringSync()) as Map<String, dynamic>;
  final head = jsonDecode(File(args[1]).readAsStringSync()) as Map<String, dynamic>;
  print(renderRun(head, base: base));
  print(headline(head, base));
  // A ratio of the fixed-call scenarios over its bound, or an exact counter that differs, fails the gate (concept N-02 (3)).
  return gateFails(head, base) ? 1 : 0;
}

/// The program that plays one game or one set of engine operations in a
/// process of its own (called by [runCommand] and the lock).
int childCommand(List<String> args) {
  final mode = args[0], name = args[1];
  final out = _opt(args, 'out', '');
  Map<String, dynamic> result;
  if (mode == 'engine') {
    final sc = scenarioByName(name)!;
    result = runEngineOps(sc.save!);
  } else if (mode == 'calls') {
    final scenario = scenarioByName(name)!;
    result = runFixedCalls(scenario.save!, stripTech: scenario.stripTech);
  } else {
    final spec = specByName(name);
    if (spec == null) {
      stderr.writeln('no game called "$name"');
      return 64;
    }
    result = playGame(spec, const {'timing': Mode.timing, 'profile': Mode.profile, 'verify': Mode.verify}[mode]!);
  }
  File(out).writeAsStringSync(jsonEncode(result));
  return 0;
}

Future<int> runCommand(List<String> args) async {
  final suite = _opt(args, 'suite', 'quick');
  var reps = int.parse(_opt(args, 'reps', '3'));
  final only = _opt(args, 'only', '').split(',').where((s) => s.isNotEmpty).toSet();
  final profile = !args.contains('--no-profile');
  final outPath = _opt(args, 'out', '');
  var targets = _explicitTargets(args);
  if (targets.isEmpty) targets = [selfTarget()];
  final ab = targets.length == 2;
  if (ab && reps.isOdd) {
    reps += 1; // the two programs must be first equally often
    stderr.writeln('repetitions made even for the alternating order: $reps');
  }
  if (targets.length > 2) {
    stderr.writeln('at most two --exe targets (base first, then head)');
    return 64;
  }
  final selected = [
    for (final s in scenarios)
      if ((suite == 'full' || s.quick) && (only.isEmpty || only.contains(s.name))) s,
  ];
  if (selected.isEmpty) {
    stderr.writeln('no scenario selected (see `list`)');
    return 64;
  }

  final timed = <String, Map<String, List<Map<String, dynamic>>>>{
    for (final t in targets) t.label: {for (final s in selected) s.name: []},
  };
  final profiled = <String, Map<String, Map<String, dynamic>>>{for (final t in targets) t.label: {}};
  final wall = Stopwatch()..start();
  stderr.writeln('${selected.length} scenarios x $reps repetitions${profile ? ' + one profile run each' : ''}'
      '${ab ? ', two programs run alternately' : ''}; one process per run, nothing else should be using the machine.');

  for (var rep = 0; rep < reps; rep++) {
    for (final sc in selected) {
      // With two programs the order alternates, so that a drift of the
      // machine (heat, other load) does not favour one of them.
      final order = ab && rep.isOdd ? targets.reversed.toList() : targets;
      for (final t in order) {
        final w = Stopwatch()..start();
        final r = await runChild(t, switch (sc.kind) { Kind.engine => 'engine', Kind.calls => 'calls', Kind.game => 'timing' }, sc.name);
        timed[t.label]![sc.name]!.add(r);
        stderr.writeln('  [${rep + 1}/$reps] ${sc.name.padRight(20)} ${t.label.padRight(6)} ${(w.elapsedMilliseconds / 1000).toStringAsFixed(1)} s');
      }
    }
  }
  if (profile) {
    for (final sc in selected.where((s) => s.kind == Kind.game)) {
      for (final t in targets) {
        profiled[t.label]![sc.name] = await runChild(t, 'profile', sc.name);
        stderr.writeln('  [profile] ${sc.name.padRight(20)} ${t.label}');
      }
    }
  }

  final results = <String, Map<String, dynamic>>{};
  for (final t in targets) {
    final sc = <String, dynamic>{};
    for (final s in selected) {
      final reps_ = timed[t.label]![s.name]!;
      sc[s.name] = {
        'kind': s.kind.name,
        'specHash': s.hash,
        'about': s.about,
        ...switch (s.kind) {
          Kind.engine => aggregateEngine(reps_),
          Kind.calls => aggregateCalls(reps_),
          Kind.game => aggregateGame(reps_, profiled[t.label]![s.name]),
        },
      };
    }
    results[t.label] = {
      'schema': 1,
      'meta': machineMeta(t, suite: suite, reps: reps),
      'scenarios': sc,
    };
    if (outPath.isNotEmpty) {
      final path = ab ? '${outPath.replaceAll(RegExp(r'\.json$'), '')}.${t.label}.json' : outPath;
      File(path).parent.createSync(recursive: true);
      File(path).writeAsStringSync('${const JsonEncoder.withIndent(' ').convert(results[t.label])}\n');
      stderr.writeln('wrote $path');
    }
  }
  stderr.writeln('done in ${(wall.elapsedMilliseconds / 1000).toStringAsFixed(0)} s\n');

  if (ab) {
    final base = results[targets[0].label]!, head = results[targets[1].label]!;
    print('# ${targets[1].label} compared with ${targets[0].label}\n');
    print(renderRun(head, base: base));
    print(renderPaired(timed[targets[0].label]!, timed[targets[1].label]!, targets[0].label, targets[1].label));
    print(headline(head, base));
    return _brokenBehaviour(head, base) || gateFails(head, base) ? 1 : 0;
  }

  final run = results[targets.first.label]!;
  final mode = (run['meta'] as Map<String, dynamic>)['mode'];
  Map<String, dynamic>? base;
  final baseFile = File('$baselineDir/$mode.json');
  if (!args.contains('--no-baseline') && baseFile.existsSync()) {
    base = jsonDecode(baseFile.readAsStringSync()) as Map<String, dynamic>;
  }
  Map<String, dynamic>? golden;
  final goldenFile = File(goldenPath);
  if (goldenFile.existsSync()) golden = jsonDecode(goldenFile.readAsStringSync()) as Map<String, dynamic>;
  print(renderRun(run, base: base, golden: golden));
  if (base != null) print(headline(run, base));
  final problems = behaviourProblems(run, golden);
  if (args.contains('--update-baseline')) {
    if (problems.isNotEmpty) {
      print('\nnot writing the baseline: the game did not play as the lock says (see above).');
      return 1;
    }
    baseFile.parent.createSync(recursive: true);
    baseFile.writeAsStringSync('${const JsonEncoder.withIndent(' ').convert(run)}\n');
    print('\nwrote ${baseFile.path}');
  }
  return problems.isEmpty ? 0 : 1;
}

/// Whether the two programs played any scenario differently.
bool _brokenBehaviour(Map<String, dynamic> head, Map<String, dynamic> base) {
  final hs = head['scenarios'] as Map<String, dynamic>, bs = base['scenarios'] as Map<String, dynamic>;
  var broken = false;
  for (final e in hs.entries) {
    final b = bs[e.key];
    if (b == null || e.value['kind'] != 'game') continue;
    if ('${e.value['behaviour']}' != '${b['behaviour']}') {
      print('!! ${e.key}: the two programs played different games (${b['behaviour']} vs ${e.value['behaviour']})');
      broken = true;
    }
  }
  return broken;
}

/// Only the time per AI module (one profile run per game, ~1 minute for the
/// quick suite): the quick way to see where the computer players spend their
/// time, and what a change did to each module. With two `--exe` programs they
/// are compared with each other, otherwise with the stored baseline.
Future<int> modulesCommand(List<String> args) async {
  final suite = _opt(args, 'suite', 'quick');
  final reps = int.parse(_opt(args, 'reps', '1'));
  final only = _opt(args, 'only', '').split(',').where((s) => s.isNotEmpty).toSet();
  var targets = _explicitTargets(args);
  if (targets.isEmpty) targets = [selfTarget()];
  if (targets.length > 2) {
    stderr.writeln('at most two --exe targets (base first, then head)');
    return 64;
  }
  final selected = [
    for (final s in scenarios)
      if (s.kind == Kind.game && (suite == 'full' || s.quick) && (only.isEmpty || only.contains(s.name))) s,
  ];
  if (selected.isEmpty) {
    stderr.writeln('no game scenario selected (see `list`)');
    return 64;
  }
  final results = <String, Map<String, dynamic>>{};
  for (final t in targets) {
    final sc = <String, dynamic>{};
    for (final s in selected) {
      Map<String, dynamic>? best;
      for (var i = 0; i < reps; i++) {
        stderr.writeln('  profile ${s.name.padRight(20)} ${t.label}${reps > 1 ? ' ${i + 1}/$reps' : ''}');
        final r = await runChild(t, 'profile', s.name);
        if (best == null) {
          best = r;
        } else {
          // the least time per module over the repetitions (the same game each time)
          final mods = Map<String, dynamic>.from(best['modulesMs'] as Map);
          for (final m in (r['modulesMs'] as Map<String, dynamic>).entries) {
            final old = (mods[m.key] as num?)?.toDouble();
            if (old == null || (m.value as num) < old) mods[m.key] = m.value;
          }
          best['modulesMs'] = mods;
          if ((r['totalMs'] as num) < (best['totalMs'] as num)) best['totalMs'] = r['totalMs'];
        }
      }
      sc[s.name] = {
        'kind': 'game',
        'specHash': s.hash,
        'about': s.about,
        'behaviour': best!['behaviour'],
        'modulesMs': best['modulesMs'],
        'profileTotalMs': best['totalMs'],
      };
    }
    results[t.label] = {'meta': machineMeta(t, suite: suite, reps: reps), 'scenarios': sc};
  }
  final run = results[targets.last.label]!;
  Map<String, dynamic>? base;
  if (targets.length == 2) {
    base = results[targets.first.label];
  } else {
    final mode = (run['meta'] as Map<String, dynamic>)['mode'];
    final baseFile = File('$baselineDir/$mode.json');
    if (!args.contains('--no-baseline') && baseFile.existsSync()) {
      base = jsonDecode(baseFile.readAsStringSync()) as Map<String, dynamic>;
    }
  }
  final meta = run['meta'] as Map<String, dynamic>;
  print('## AI modules, ${meta['mode']}, ${meta['suite']} suite, one profile run per game'
      '  (Dart ${meta['dart']}, ${meta['cpus']} cpus, commit ${meta['commit']}${meta['dirty'] == true ? ' + local changes' : ''})');
  if (base != null) {
    final bm = base['meta'] as Map<String, dynamic>;
    print(targets.length == 2
        ? 'compared: ${targets.last.label} against ${targets.first.label}'
        : 'compared with the baseline: commit ${bm['commit']}, ${bm['mode']}, ${bm['cpus']} cpus');
    if (targets.length == 1 && (bm['cpus'] != meta['cpus'] || bm['dart'] != meta['dart'] || (bm['cpu'] != null && meta['cpu'] != '' && bm['cpu'] != meta['cpu']))) {
      print('WARNING: the baseline was made on another machine (${bm['cpu'] ?? 'cpu unknown'}); this is ${meta['cpu']}. '
          'Times of other hardware differ by tens of percent: make a baseline here first (`run.sh baseline`) or compare side by side (`run.sh ab`).');
    }
  }
  print('');
  print(renderModules(run, base: base));
  return 0;
}
