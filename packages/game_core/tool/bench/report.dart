import 'dart:math' as math;

/// Statistics, tables and the comparison of two result files.

double minOf(List<double> v) => v.reduce(math.min);
double maxOf(List<double> v) => v.reduce(math.max);

double median(List<double> v) {
  final s = [...v]..sort();
  final n = s.length;
  return n.isOdd ? s[n ~/ 2] : (s[n ~/ 2 - 1] + s[n ~/ 2]) / 2;
}

double percentile(List<double> v, double p) {
  final s = [...v]..sort();
  if (s.isEmpty) return 0;
  final i = (p * (s.length - 1));
  final lo = i.floor(), hi = i.ceil();
  return s[lo] + (s[hi] - s[lo]) * (i - lo);
}

double geomean(List<double> v) =>
    v.isEmpty ? 1 : math.exp(v.map(math.log).reduce((a, b) => a + b) / v.length);

/// A markdown table (it reads as plain text and pastes into a pull request).
String table(List<String> headers, List<List<String>> rows, {Set<int> left = const {0}}) {
  final widths = [
    for (var c = 0; c < headers.length; c++)
      [headers[c], ...rows.map((r) => c < r.length ? r[c] : '')].map((s) => s.length).reduce(math.max),
  ];
  String cell(String s, int c) => left.contains(c) ? s.padRight(widths[c]) : s.padLeft(widths[c]);
  String line(List<String> r) => '| ${[for (var c = 0; c < headers.length; c++) cell(c < r.length ? r[c] : '', c)].join(' | ')} |';
  final sep = '|${[for (var c = 0; c < headers.length; c++) left.contains(c) ? ':${'-' * (widths[c] + 1)}' : '${'-' * (widths[c] + 1)}:'].join('|')}|';
  return [line(headers), sep, ...rows.map(line)].join('\n');
}

String fmt(num v, [int digits = 1]) {
  if (v >= 1000 && digits <= 1) return v.round().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
  return v.toStringAsFixed(digits);
}

String pct(double v) => '${v >= 0 ? '+' : ''}${v.toStringAsFixed(1)} %';

/// One scenario's repetitions folded together.
Map<String, dynamic> aggregateGame(List<Map<String, dynamic>> reps, Map<String, dynamic>? profile) {
  final totals = [for (final r in reps) (r['totalMs'] as num).toDouble()];
  final rounds = [
    for (final r in reps) for (final x in (r['roundMs'] as List)) (x as num).toDouble(),
  ];
  final best = minOf(totals);
  return {
    'reps': reps.length,
    'totalMsMin': best,
    'totalMsMedian': median(totals),
    'totalMsMax': maxOf(totals),
    'spreadPct': best == 0 ? 0.0 : (maxOf(totals) - best) / best * 100,
    'rounds': (reps.first['roundMs'] as List).length,
    'roundMsP50': percentile(rounds, 0.5),
    'roundMsP95': percentile(rounds, 0.95),
    'roundMsMax': maxOf(rounds),
    'units': reps.first['units'],
    'buildings': reps.first['buildings'],
    'peakRssMb': median([for (final r in reps) (r['peakRssMb'] as num).toDouble()]).round(),
    'behaviour': reps.first['behaviour'],
    // Every repetition must play the same game: a difference here is a bug in
    // the game (or the harness), not noise.
    'behaviourStable': reps.every((r) => '${r['behaviour']}' == '${reps.first['behaviour']}'),
    if (profile != null) ...{
      'modulesMs': profile['modulesMs'],
      'counters': profile['counters'],
      'pathMs': profile['pathMs'],
    },
  };
}

Map<String, dynamic> aggregateEngine(List<Map<String, dynamic>> reps) {
  final rows = <String, dynamic>{};
  final first = (reps.first['rows'] as Map<String, dynamic>);
  for (final name in first.keys) {
    final mins = [for (final r in reps) ((r['rows'] as Map)[name]['minMs'] as num).toDouble()];
    final meds = [for (final r in reps) ((r['rows'] as Map)[name]['medianMs'] as num).toDouble()];
    rows[name] = {
      'minMs': minOf(mins),
      'medianMs': median(meds),
      'applied': (first[name] as Map)['applied'],
    };
  }
  return {'reps': reps.length, 'rows': rows, 'units': reps.first['units'], 'buildings': reps.first['buildings']};
}

// ---------------------------------------------------------------- one result

/// The tables of one run (with the comparison columns when [base] is given).
String renderRun(Map<String, dynamic> run, {Map<String, dynamic>? base, Map<String, dynamic>? golden}) {
  final out = StringBuffer();
  final meta = run['meta'] as Map<String, dynamic>;
  final scenarios = run['scenarios'] as Map<String, dynamic>;
  final baseScenarios = base == null ? <String, dynamic>{} : base['scenarios'] as Map<String, dynamic>;
  out.writeln('## Benchmark ${meta['suite']} suite, ${meta['mode']}, best of ${meta['reps']}'
      '  (Dart ${meta['dart']}, ${meta['cpus']} cpus, commit ${meta['commit']}${meta['dirty'] == true ? ' + local changes' : ''})');
  if (base != null) {
    final bm = base['meta'] as Map<String, dynamic>;
    out.writeln('compared with baseline: commit ${bm['commit']}, ${bm['mode']}, Dart ${bm['dart']}, ${bm['cpus']} cpus');
    if (bm['mode'] != meta['mode']) out.writeln('WARNING: baseline is ${bm['mode']}, this run is ${meta['mode']}: times do not compare.');
    if (bm['cpus'] != meta['cpus'] || bm['dart'] != meta['dart']) {
      out.writeln('note: baseline was made on another machine/Dart version: read the % columns as indicative only.');
    }
  }
  out.writeln();

  // 1. AI games
  final games = [for (final e in scenarios.entries) if (e.value['kind'] == 'game') e];
  if (games.isNotEmpty) {
    out.writeln('### Games (computer players): time of the rounds');
    out.writeln('"ms" is the sum of the timed round ends (best of ${meta['reps']}), "ms/round" the spread of single rounds.');
    out.writeln();
    final rows = <List<String>>[];
    for (final e in games) {
      final v = e.value as Map<String, dynamic>;
      final b = baseScenarios[e.key] as Map<String, dynamic>?;
      rows.add([
        e.key,
        '${v['rounds']}',
        fmt((v['totalMsMin'] as num).toDouble(), 0),
        fmt((v['totalMsMedian'] as num).toDouble(), 0),
        (v['spreadPct'] as num).toStringAsFixed(1),
        fmt((v['roundMsP50'] as num).toDouble(), 1),
        fmt((v['roundMsP95'] as num).toDouble(), 1),
        fmt((v['roundMsMax'] as num).toDouble(), 1),
        '${v['units']}',
        '${v['peakRssMb']}',
        if (base != null) b == null ? 'new' : _delta(b, v),
      ]);
    }
    out.writeln(table([
      'scenario', 'rounds', 'ms', 'median', 'spread %', 'ms/round p50', 'p95', 'max', 'units', 'peak MB',
      if (base != null) 'vs baseline',
    ], rows, left: {0}));
    out.writeln();
  }

  // 2. Where the time goes
  final profiled = [for (final e in games) if (e.value['modulesMs'] != null) e];
  if (profiled.isNotEmpty) {
    final total = <String, double>{};
    for (final e in profiled) {
      for (final m in (e.value['modulesMs'] as Map<String, dynamic>).entries) {
        total[m.key] = (total[m.key] ?? 0) + (m.value as num).toDouble();
      }
    }
    final top = (total.keys.toList()..sort((a, b) => total[b]!.compareTo(total[a]!))).take(9).toList();
    out.writeln('### Where the computer players spend their time (ms per module, profile run; share of the AI time)');
    out.writeln();
    final rows = <List<String>>[];
    for (final m in top) {
      rows.add([
        m,
        for (final e in profiled)
          () {
            final mods = e.value['modulesMs'] as Map<String, dynamic>;
            final sum = mods.values.fold<double>(0, (a, b) => a + (b as num).toDouble());
            final v = (mods[m] as num?)?.toDouble() ?? 0;
            return sum == 0 ? '-' : '${fmt(v, 0)} (${(v / sum * 100).round()} %)';
          }(),
      ]);
    }
    rows.add([
      'AI time / round time',
      for (final e in profiled)
        () {
          final mods = e.value['modulesMs'] as Map<String, dynamic>;
          final sum = mods.values.fold<double>(0, (a, b) => a + (b as num).toDouble());
          final all = (e.value['totalMsMin'] as num).toDouble();
          return all == 0 ? '-' : '${(sum / all * 100).round()} %';
        }(),
    ]);
    out.writeln(table(['module', for (final e in profiled) e.key], rows, left: {0}));
    out.writeln();

    out.writeln('### Work counters (exact, no noise: they only change when the code does less or more work)');
    out.writeln();
    final crows = <List<String>>[];
    for (final e in profiled) {
      final c = e.value['counters'] as Map<String, dynamic>;
      final bc = (baseScenarios[e.key]?['counters']) as Map<String, dynamic>?;
      String cell(String k) {
        final v = (c[k] as num).toInt();
        if (bc == null || bc[k] == null) return fmt(v.toDouble(), 0);
        final bv = (bc[k] as num).toInt();
        return bv == v ? fmt(v.toDouble(), 0) : '${fmt(v.toDouble(), 0)} (${pct((v - bv) / (bv == 0 ? 1 : bv) * 100)})';
      }

      crows.add([e.key, cell('pathCalls'), cell('reachCalls'), cell('idCalls'), fmt((e.value['pathMs'] as num).toDouble(), 0)]);
    }
    out.writeln(table(['scenario', 'path searches', 'reach searches', 'ids drawn', 'path ms'], crows, left: {0}));
    out.writeln();
  }

  // 3. Engine operations
  for (final e in scenarios.entries) {
    if (e.value['kind'] != 'engine') continue;
    final rows = <List<String>>[];
    final b = baseScenarios[e.key]?['rows'] as Map<String, dynamic>?;
    for (final r in (e.value['rows'] as Map<String, dynamic>).entries) {
      final v = r.value as Map<String, dynamic>;
      final bv = b?[r.key] as Map<String, dynamic>?;
      rows.add([
        r.key,
        (v['minMs'] as num).toStringAsFixed(3),
        (v['medianMs'] as num).toStringAsFixed(3),
        v['applied'] == true ? 'yes' : 'refused (times the refusal only)',
        if (base != null) bv == null ? 'new' : _deltaMs((bv['minMs'] as num).toDouble(), (v['minMs'] as num).toDouble()),
      ]);
    }
    out.writeln('### Engine operations on the ${e.value['units']}-unit, ${e.value['buildings']}-building save (${e.key})');
    out.writeln();
    out.writeln(table(['operation', 'min ms', 'median ms', 'applied', if (base != null) 'vs baseline'], rows, left: {0, 3}));
    out.writeln();
  }

  // 4. Behaviour
  final unstable = [for (final e in games) if (e.value['behaviourStable'] == false) e.key];
  if (unstable.isNotEmpty) {
    out.writeln('!! NOT DETERMINISTIC: ${unstable.join(', ')} played differently in repetitions of the same game.');
  }
  if (golden != null) {
    final gm = golden['games'] as Map<String, dynamic>;
    final rows = <List<String>>[];
    for (final e in games) {
      final g = gm[e.key] as Map<String, dynamic>?;
      final now = e.value['behaviour'] as Map<String, dynamic>;
      String status;
      if (g == null) {
        status = 'not in lock';
      } else if (g['spec'] != scenarioSpecHash(run, e.key)) {
        status = 'scenario changed';
      } else {
        status = '${g['behaviour']}' == '$now' ? 'identical' : 'DIFFERENT';
      }
      rows.add([e.key, '${now['winner']}', '${now['turn']}', '${now['final']}', status]);
    }
    out.writeln('### Behaviour check against the lock (tool/bench/baseline/golden.json)');
    out.writeln();
    out.writeln(table(['scenario', 'winner', 'round', 'final checksum', 'vs lock'], rows, left: {0, 1, 4}));
    out.writeln();
    if (rows.any((r) => r[4] == 'DIFFERENT')) {
      out.writeln('!! The game is not played as before. A speed-up must not do this: see tool/bench/README.md.');
    }
  }
  return out.toString();
}

String scenarioSpecHash(Map<String, dynamic> run, String name) =>
    (run['scenarios'] as Map<String, dynamic>)[name]['specHash'] as String;

String _delta(Map<String, dynamic> base, Map<String, dynamic> now) {
  final b = (base['totalMsMin'] as num).toDouble(), n = (now['totalMsMin'] as num).toDouble();
  final noise = math.max(2.0, math.max((base['spreadPct'] as num).toDouble(), (now['spreadPct'] as num).toDouble()));
  final d = (n - b) / b * 100;
  final limit = math.max(4.0, 1.5 * noise);
  final tag = d.abs() <= limit ? '~' : d < 0 ? 'faster' : 'SLOWER';
  return '${pct(d)} $tag';
}

String _deltaMs(double b, double n) {
  if (b == 0) return '-';
  final d = (n - b) / b * 100;
  final tag = d.abs() <= 10 ? '~' : d < 0 ? 'faster' : 'SLOWER';
  return '${pct(d)} $tag';
}

/// The headline of a comparison: the geometric mean of the time ratios.
String headline(Map<String, dynamic> head, Map<String, dynamic> base) {
  final hs = head['scenarios'] as Map<String, dynamic>, bs = base['scenarios'] as Map<String, dynamic>;
  final ratios = <double>[];
  for (final e in hs.entries) {
    final b = bs[e.key];
    if (e.value['kind'] != 'game' || b == null) continue;
    ratios.add((e.value['totalMsMin'] as num).toDouble() / (b['totalMsMin'] as num).toDouble());
  }
  if (ratios.isEmpty) return '';
  final g = geomean(ratios);
  return 'Overall (geometric mean over ${ratios.length} game scenarios): ${pct((g - 1) * 100)} time, i.e. ${g <= 1 ? 'faster' : 'slower'} by x${(g <= 1 ? 1 / g : g).toStringAsFixed(2)}.';
}
