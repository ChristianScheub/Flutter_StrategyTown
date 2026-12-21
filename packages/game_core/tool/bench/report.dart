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
      // The profile run's own round times (its clocks slow it a little): the
      // module shares are taken against this, never against the timing runs.
      'profileTotalMs': profile['totalMs'],
    },
  };
}

/// One scenario of the fixed calls: the counters are exact and must be the same in every repetition (the program
/// uses nothing but the save); the time is advisory.
Map<String, dynamic> aggregateCalls(List<Map<String, dynamic>> reps) {
  final times = [for (final r in reps) (r['totalMs'] as num).toDouble()];
  return {
    'reps': reps.length,
    'totalMsMin': minOf(times),
    'totalMsMedian': median(times),
    'totalMsMax': maxOf(times),
    'counters': reps.first['counters'],
    'countersStable': reps.every((r) => '${r['counters']}' == '${reps.first['counters']}'),
    'result': reps.first['result'],
  };
}

Map<String, dynamic> aggregateEngine(List<Map<String, dynamic>> reps) {
  final rows = <String, dynamic>{};
  final first = (reps.first['rows'] as Map<String, dynamic>);
  for (final name in first.keys) {
    final mins = [for (final r in reps) ((r['rows'] as Map)[name]['minMs'] as num).toDouble()];
    final meds = [for (final r in reps) ((r['rows'] as Map)[name]['medianMs'] as num).toDouble()];
    final best = minOf(mins), med = median(meds);
    rows[name] = {
      'minMs': best,
      'medianMs': med,
      'noisePct': best == 0 ? 0.0 : (med - best) / best * 100,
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
    if (bm['cpus'] != meta['cpus'] || bm['dart'] != meta['dart'] || _otherCpu(bm, meta)) {
      out.writeln('WARNING: the baseline was made on another machine (${bm['cpu'] ?? 'cpu unknown'}, ${bm['cpus']} cpus, Dart ${bm['dart']}); '
          'this is ${meta['cpu'] ?? 'cpu unknown'}. Times of other hardware differ by tens of percent: '
          'make a baseline here first (`run.sh baseline`) or compare side by side (`run.sh ab`).');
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
        if (base != null) b == null ? 'new' : _deltaGame(b, v),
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
    out.write(renderModules(run, base: base));

    out.writeln('### Work counters (exact, no noise: they only change when the code does less or more work)');
    out.writeln();
    final crows = <List<String>>[];
    for (final e in profiled) {
      final c = e.value['counters'] as Map<String, dynamic>;
      final bc = (baseScenarios[e.key]?['counters']) as Map<String, dynamic>?;
      String cell(String k) {
        final raw = c[k];
        if (raw == null) return '-';
        final v = (raw as num).toInt();
        if (bc == null || bc[k] == null) return fmt(v.toDouble(), 0);
        final bv = (bc[k] as num).toInt();
        return bv == v ? fmt(v.toDouble(), 0) : '${fmt(v.toDouble(), 0)} (${pct((v - bv) / (bv == 0 ? 1 : bv) * 100)})';
      }

      crows.add([
        e.key,
        cell('pathCalls'),
        cell('reachCalls'),
        cell('idCalls'),
        cell('pathNodes'),
        cell('reachNodes'),
        cell('gameOverRuns'),
        cell('victorsRuns'),
        fmt((e.value['pathMs'] as num).toDouble(), 0),
      ]);
    }
    out.writeln(table(
        ['scenario', 'path searches', 'reach searches', 'ids drawn', 'path nodes', 'reach nodes', 'game-over runs', 'victor checks', 'path ms'],
        crows,
        left: {0}));
    out.writeln();
  }

  // The ratios of the performance gate (concept N-02 (3)).
  final gate = renderGate(run, base: base);
  if (gate.isNotEmpty) out.write(gate);

  // The fixed calls of the performance gate.
  final fixedCalls = [for (final e in scenarios.entries) if (e.value['kind'] == 'calls') e];
  if (fixedCalls.isNotEmpty) {
    out.writeln('### The fixed calls (no computer player; the counters are exact, the time is advisory)');
    out.writeln();
    final rows = <List<String>>[];
    for (final e in fixedCalls) {
      final v = e.value as Map<String, dynamic>;
      final c = v['counters'] as Map<String, dynamic>;
      final b = baseScenarios[e.key] as Map<String, dynamic>?;
      final bc = b?['counters'] as Map<String, dynamic>?;
      String cell(String k) {
        final raw = c[k];
        if (raw == null) return '-';
        final x = (raw as num).toInt();
        if (bc == null || bc[k] == null) return fmt(x.toDouble(), 0);
        final y = (bc[k] as num).toInt();
        return x == y ? fmt(x.toDouble(), 0) : '${fmt(x.toDouble(), 0)} (${pct((x - y) / (y == 0 ? 1 : y) * 100)})';
      }

      rows.add([
        e.key,
        cell('calls'),
        cell('commands'),
        cell('reachCalls'),
        cell('reachNodes'),
        cell('pathCalls'),
        cell('pathNodes'),
        cell('gameOverRuns'),
        cell('victorsRuns'),
        cell('idCalls'),
        fmt((v['totalMsMedian'] as num).toDouble(), 0),
        if (v['countersStable'] == false) 'NOT STABLE' else '',
      ]);
    }
    out.writeln(table(
        ['scenario', 'calls', 'commands', 'reach searches', 'reach nodes', 'path searches', 'path nodes', 'game-over runs', 'victor checks', 'ids drawn', 'ms', ''],
        rows,
        left: {0, 11}));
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
        if (base != null)
          bv == null
              ? 'new'
              : baseScenarios[e.key]?['specHash'] != e.value['specHash']
                  ? 'n/a (save changed)'
                  : _deltaOp(bv, v),
      ]);
    }
    out.writeln('### Engine operations on the ${e.value['units']}-unit, ${e.value['buildings']}-building save (${e.key})');
    out.writeln();
    out.writeln(table(['operation', 'min ms', 'median ms', 'applied', if (base != null) 'vs baseline'], rows, left: {0, 3}));
    out.writeln();
  }

  // 4. Behaviour
  for (final problem in behaviourProblems(run, golden)) {
    out.writeln('!! $problem');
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
    out.writeln('This compares the summary of each game (winner, round, checksums, ids); `golden` also checks every command.');
    out.writeln();
    out.writeln(table(['scenario', 'winner', 'round', 'final checksum', 'vs lock'], rows, left: {0, 1, 4}));
    out.writeln();
  }
  return out.toString();
}

// ---------------------------------------------------------------- the performance gate

/// One ratio of the performance gate (arsenal concept, N-02 (3)) for one scenario.
class GateRow {
  /// The scenario, the ratio and what it is made of.
  final String scenario, ratio;

  /// The value on the base (null: the base has none) and on the head (null: the head has none).
  final double? base, head;

  /// The bound as text, and the verdict: `ok`, `OVER` (a ratio above its bound), `equal`, `DIFFERENT`, `advisory`
  /// (printed, decides nothing: a game scenario, whose games differ when the change moves the game), `no base`.
  final String bound, verdict;

  const GateRow(this.scenario, this.ratio, this.base, this.head, this.bound, this.verdict);

  /// Whether this row stops a merge.
  bool get blocks => verdict == 'OVER' || verdict == 'DIFFERENT';
}

double? _count(Map<String, dynamic>? c, String key) => c == null ? null : (c[key] as num?)?.toDouble();

/// `a / b`, null when either counter is missing or [b] is not above 0.
double? _ratio(Map<String, dynamic>? c, String a, String b) {
  final x = _count(c, a), y = _count(c, b);
  return x == null || y == null || y <= 0 ? null : x / y;
}

/// `(a + b) / d`.
double? _ratioOfSum(Map<String, dynamic>? c, String a, String b, String d) {
  final x = _count(c, a), y = _count(c, b), z = _count(c, d);
  return x == null || y == null || z == null || z <= 0 ? null : (x + y) / z;
}

/// The ratios of N-02 (3) for every scenario that has work counters, head against base. The scenarios of the kind
/// `calls` (the fixed calls of PR 0.3c) **decide** (`ok` or `OVER`); the counters of a game scenario are printed
/// and called `advisory`, except that the three counters every game has had since the harness was made (`pathCalls`,
/// `reachCalls`, `idCalls`, and the three work counters of PR 0.3b where the base has them) are `equal` or `differs`,
/// which is what a pull request that adds no rule and no AI behaviour must show.
///
/// The bounds (proposals of the concept): tiles per search at most `1.05 x` the base `+ 1`; the share of queries that
/// miss the memos (`(reachCalls + pathCalls) / calls`) at most the base `+ 0.05`; `gameOverRuns / commands` at most the
/// base `+ 0.01`; `idCalls` equal.
List<GateRow> gateRows(Map<String, dynamic> run, {Map<String, dynamic>? base}) {
  final rows = <GateRow>[];
  final scenarios = run['scenarios'] as Map<String, dynamic>;
  final baseScenarios = base == null ? <String, dynamic>{} : base['scenarios'] as Map<String, dynamic>;
  for (final e in scenarios.entries) {
    final v = e.value as Map<String, dynamic>;
    final head = v['counters'] as Map<String, dynamic>?;
    if (head == null) continue;
    final b = baseScenarios[e.key] as Map<String, dynamic>?;
    final baseCounters = b?['counters'] as Map<String, dynamic>?;
    final decides = v['kind'] == 'calls';

    void ratio(String name, double? headValue, double? baseValue, double Function(double) limit, String bound) {
      if (headValue == null) return;
      final String verdict;
      if (baseValue == null) {
        verdict = 'no base';
      } else if (!decides) {
        verdict = 'advisory';
      } else {
        verdict = headValue <= limit(baseValue) + 1e-9 ? 'ok' : 'OVER';
      }
      rows.add(GateRow(e.key, name, baseValue, headValue, bound, verdict));
    }

    ratio('reachNodes / reachCalls', _ratio(head, 'reachNodes', 'reachCalls'), _ratio(baseCounters, 'reachNodes', 'reachCalls'),
        (b) => 1.05 * b + 1, '1.05 x base + 1');
    ratio('pathNodes / pathCalls', _ratio(head, 'pathNodes', 'pathCalls'), _ratio(baseCounters, 'pathNodes', 'pathCalls'),
        (b) => 1.05 * b + 1, '1.05 x base + 1');
    ratio('(reachCalls + pathCalls) / calls', _ratioOfSum(head, 'reachCalls', 'pathCalls', 'calls'),
        _ratioOfSum(baseCounters, 'reachCalls', 'pathCalls', 'calls'), (b) => b + 0.05, 'base + 0.05');
    ratio('gameOverRuns / commands', _ratio(head, 'gameOverRuns', 'commands'), _ratio(baseCounters, 'gameOverRuns', 'commands'),
        (b) => b + 0.01, 'base + 0.01');

    // The fixed saves predate any AGI II completion. An actual winner check is unnecessary.
    final victors = _count(head, 'victorsRuns');
    if (decides && victors != null) {
      rows.add(GateRow(e.key, 'victorsRuns', null, victors.toDouble(), '0', victors == 0 ? 'ok' : 'OVER'));
    }

    // The concealment layer (N-02b, from stage 2): a state is scanned at most once, for every viewer (D-51), so the scans are at most the number of
    // distinct unit lists that the program makes (the list of the save and one for each command): `perceptionScans / (commands + 1)` at most 1
    // on a save with stealth units, exactly 0 on every other; and one scan looks at most at the diamond of the largest detection range for each
    // stealth unit (`concealTiles / perceptionScans` at most `S x (2r^2 + 2r + 1)`). Absolute bounds: the base has no such counter.
    if (decides && head.containsKey('perceptionScans')) {
      final stealthUnits = _count(head, 'stealthUnits') ?? 0;
      final scans = _count(head, 'perceptionScans') ?? 0, commands = _count(head, 'commands') ?? 0, tiles = _count(head, 'concealTiles') ?? 0;
      final perList = scans / (commands + 1);
      final limit = stealthUnits > 0 ? 1.0 : 0.0;
      rows.add(GateRow(e.key, 'perceptionScans / (commands + 1)', null, perList, stealthUnits > 0 ? 'at most 1' : '0', perList <= limit + 1e-9 ? 'ok' : 'OVER'));
      if (scans > 0) {
        final bound = stealthUnits * (_count(head, 'stealthDiamond') ?? 0);
        rows.add(GateRow(e.key, 'concealTiles / perceptionScans', null, tiles / scans, 'S x (2r^2 + 2r + 1) = $bound',
            tiles / scans <= bound + 1e-9 ? 'ok' : 'OVER'));
      }
    }

    // Counters that must be equal: the ids the program draws (none) and, for a pull request that adds no behaviour,
    // the three counters of the game scenarios.
    for (final key in decides ? const ['idCalls'] : const ['pathCalls', 'reachCalls', 'idCalls', 'pathNodes', 'reachNodes', 'gameOverRuns']) {
      final h = _count(head, key), bv = _count(baseCounters, key);
      if (h == null) continue;
      rows.add(GateRow(e.key, key, bv, h, 'equal to base', bv == null ? 'no base' : (h == bv ? 'equal' : (decides ? 'DIFFERENT' : 'differs'))));
    }
  }
  return rows;
}

/// Whether every counter of every scenario that [run] and [base] both have is equal (null: nothing to compare).
bool? allCountersEqual(Map<String, dynamic> run, Map<String, dynamic>? base) {
  if (base == null) return null;
  final baseScenarios = base['scenarios'] as Map<String, dynamic>;
  var compared = 0;
  for (final e in (run['scenarios'] as Map<String, dynamic>).entries) {
    final head = (e.value as Map<String, dynamic>)['counters'] as Map<String, dynamic>?;
    final theirs = (baseScenarios[e.key] as Map<String, dynamic>?)?['counters'] as Map<String, dynamic>?;
    if (head == null || theirs == null) continue;
    for (final k in head.keys) {
      if (!theirs.containsKey(k)) continue;
      compared++;
      if (head[k] != theirs[k]) return false;
    }
  }
  return compared == 0 ? null : true;
}

/// The table of [gateRows] (empty text when no scenario has counters).
String renderGate(Map<String, dynamic> run, {Map<String, dynamic>? base}) {
  final rows = gateRows(run, base: base);
  if (rows.isEmpty) return '';
  String num(double? v) => v == null ? '-' : (v == v.roundToDouble() && v.abs() < 1e9 ? v.toStringAsFixed(0) : v.toStringAsFixed(3));
  final out = StringBuffer()
    ..writeln('### The performance gate: work per call against the base (concept N-02 (3))')
    ..writeln()
    ..writeln(table(
        ['scenario', 'ratio', 'base', 'head', 'bound', 'verdict'],
        [for (final r in rows) [r.scenario, r.ratio, num(r.base), num(r.head), r.bound, r.verdict]],
        left: {0, 1, 4, 5}))
    ..writeln();
  final every = allCountersEqual(run, base);
  if (every != null) out.writeln('Every counter that the base also has is ${every ? 'equal to the base (the shape of a pull request that adds no behaviour)' : 'NOT equal to the base (the ratios above decide)'}.\n');
  final blocking = rows.where((r) => r.blocks).toList();
  if (blocking.isNotEmpty) {
    out.writeln('GATE FAILED: ${blocking.map((r) => '${r.scenario}: ${r.ratio} ${r.verdict}').join('; ')}');
    out.writeln();
  }
  return out.toString();
}

/// Whether a comparison of [head] with [base] fails the performance gate (a ratio over its bound, or an exact counter that differs).
bool gateFails(Map<String, dynamic> head, Map<String, dynamic> base) => gateRows(head, base: base).any((r) => r.blocks);

String scenarioSpecHash(Map<String, dynamic> run, String name) =>
    (run['scenarios'] as Map<String, dynamic>)[name]['specHash'] as String;

/// Whether the two results were made on different processors (when both say).
bool _otherCpu(Map<String, dynamic> a, Map<String, dynamic> b) {
  final x = '${a['cpu'] ?? ''}', y = '${b['cpu'] ?? ''}';
  return x.isNotEmpty && y.isNotEmpty && x != y;
}

bool _nested(String module) => module.startsWith('air.fly.');

/// The modules' own time: the sub-clocks of air.fly run inside it and are left out.
double _moduleSum(Map<String, dynamic> mods) => mods.entries
    .where((e) => !_nested(e.key))
    .fold<double>(0, (a, e) => a + (e.value as num).toDouble());

/// What is wrong with the behaviour of [run]: games that were not the same in
/// every repetition, computer players that crashed (the game catches that and
/// carries on), games that differ from the lock. Empty when all is well.
List<String> behaviourProblems(Map<String, dynamic> run, Map<String, dynamic>? golden) {
  final out = <String>[];
  final gm = golden == null ? <String, dynamic>{} : golden['games'] as Map<String, dynamic>;
  for (final e in (run['scenarios'] as Map<String, dynamic>).entries) {
    final v = e.value as Map<String, dynamic>;
    if (v['kind'] == 'calls' && v['countersStable'] == false) {
      out.add('${e.key}: the counters of the fixed calls differ between repetitions (they are exact: the program uses nothing but the save).');
    }
    if (v['kind'] != 'game') continue;
    final b = v['behaviour'] as Map<String, dynamic>;
    if (v['behaviourStable'] == false) out.add('${e.key} is NOT DETERMINISTIC: repetitions of the same game differ.');
    if (((b['agentErrors'] as num?) ?? 0) > 0) out.add('${e.key}: a computer player crashed ${b['agentErrors']} time(s) (the game skips it, so it looks fast).');
    final g = gm[e.key] as Map<String, dynamic>?;
    if (g != null && g['spec'] == v['specHash'] && '${g['behaviour']}' != '$b') {
      out.add('${e.key} is not played as before (lock: ${g['behaviour']}, now: $b). A speed-up must not do this: see tool/bench/README.md.');
    }
  }
  return out;
}

/// A speed is only compared for the very same game: another scenario or another
/// course of play (an AI change that ends the game earlier) would show as "faster".
String _deltaGame(Map<String, dynamic> base, Map<String, dynamic> now) {
  if (base['specHash'] != now['specHash']) return 'n/a (scenario changed)';
  if ('${base['behaviour']}' != '${now['behaviour']}') return 'n/a (plays differently)';
  return _delta(base, now);
}

String _delta(Map<String, dynamic> base, Map<String, dynamic> now) {
  final b = (base['totalMsMin'] as num).toDouble(), n = (now['totalMsMin'] as num).toDouble();
  final noise = math.max(2.0, math.max((base['spreadPct'] as num).toDouble(), (now['spreadPct'] as num).toDouble()));
  final d = (n - b) / b * 100;
  final limit = math.max(4.0, 1.5 * noise);
  final tag = d.abs() <= limit ? '~' : d < 0 ? 'faster' : 'SLOWER';
  return '${pct(d)} $tag';
}

String _deltaOp(Map<String, dynamic> base, Map<String, dynamic> now) {
  final b = (base['minMs'] as num).toDouble(), n = (now['minMs'] as num).toDouble();
  if (b == 0) return '-';
  final noise = math.max((base['noisePct'] as num?)?.toDouble() ?? 0, (now['noisePct'] as num?)?.toDouble() ?? 0);
  final d = (n - b) / b * 100;
  final tag = d.abs() <= math.max(8.0, 2 * noise) ? '~' : d < 0 ? 'faster' : 'SLOWER';
  return '${pct(d)} $tag';
}

/// The headline of a comparison: the geometric mean of the time ratios.
String headline(Map<String, dynamic> head, Map<String, dynamic> base) {
  final hs = head['scenarios'] as Map<String, dynamic>, bs = base['scenarios'] as Map<String, dynamic>;
  final ratios = <double>[];
  var squares = 0.0;
  for (final e in hs.entries) {
    final b = bs[e.key];
    if (e.value['kind'] != 'game' || b == null) continue;
    if (b['specHash'] != e.value['specHash'] || '${b['behaviour']}' != '${e.value['behaviour']}') continue;
    ratios.add((e.value['totalMsMin'] as num).toDouble() / (b['totalMsMin'] as num).toDouble());
    final spread = math.max((e.value['spreadPct'] as num).toDouble(), (b['spreadPct'] as num).toDouble());
    squares += spread * spread;
  }
  if (ratios.isEmpty) return '';
  final g = geomean(ratios);
  final change = (g - 1) * 100;
  // The noise of a mean over n scenarios is about the root-mean-square of their
  // spreads divided by the square root of n (one noisy scenario does not decide it).
  final noise = math.sqrt(squares / ratios.length) / math.sqrt(ratios.length);
  final what = change.abs() <= math.max(3.0, 1.5 * noise)
      ? 'no difference beyond the noise of these runs (about ${noise.toStringAsFixed(1)} %)'
      : '${g <= 1 ? 'faster' : 'slower'} by x${(g <= 1 ? 1 / g : g).toStringAsFixed(2)}';
  return 'Overall (geometric mean over ${ratios.length} game scenarios that play identically): ${pct(change)} time: $what.';
}

/// For two programs that ran alternately: the ratio head/base of each pair of
/// runs. A change is real when every pair points the same way, however small.
String renderPaired(Map<String, List<Map<String, dynamic>>> base, Map<String, List<Map<String, dynamic>>> head,
    String baseLabel, String headLabel) {
  final rows = <List<String>>[];
  final all = <double>[];
  for (final name in head.keys) {
    final b = base[name], h = head[name];
    if (b == null || h == null || b.first['totalMs'] == null) continue;
    if ('${b.first['behaviour']}' != '${h.first['behaviour']}') {
      rows.add([name, '-', '-', '-', '-', 'plays differently']);
      continue;
    }
    final ratios = [
      for (var i = 0; i < math.min(b.length, h.length); i++)
        (h[i]['totalMs'] as num).toDouble() / (b[i]['totalMs'] as num).toDouble(),
    ];
    all.addAll(ratios);
    final fast = ratios.where((r) => r < 1).length, slow = ratios.where((r) => r > 1).length;
    final effect = (median(ratios) - 1).abs();
    // Every pair pointing the same way is not enough with few pairs (it happens
    // by chance in 1 of 2^(n-1) cases): the effect must also be at least 1 %.
    final verdict = effect < 0.01
        ? 'within 1 %: noise'
        : fast == ratios.length
            ? 'faster in every pair'
            : slow == ratios.length
                ? 'SLOWER in every pair'
                : 'mixed: noise';
    rows.add([name, '${ratios.length}', 'x${median(ratios).toStringAsFixed(3)}', 'x${minOf(ratios).toStringAsFixed(3)}', 'x${maxOf(ratios).toStringAsFixed(3)}', verdict]);
  }
  if (rows.isEmpty) return '';
  return '### $headLabel / $baseLabel, run alternately (time ratio per pair; below x1 is faster)\n\n'
      '${table(['scenario', 'pairs', 'median', 'best pair', 'worst pair', 'verdict'], rows, left: {0, 5})}\n'
      'With few pairs "in every pair" is a hint, not a proof; the effect must also be at least 1 %.\n';
}

// ---------------------------------------------------------------- modules

String _deltaMod(double b, double n) {
  if (b < 20 && n < 20) return '~'; // too little time to say anything
  if (b == 0) return 'new';
  final d = (n - b) / b * 100;
  // A change counts only when it is more than 5 % and more than 25 ms: a few
  // milliseconds in a small module are noise, whatever they are in percent.
  final tag = d.abs() <= 5 || (n - b).abs() < 25 ? '~' : d < 0 ? 'faster' : 'SLOWER';
  return '${pct(d)} $tag';
}

String _pctShort(double d) => '${d >= 0 ? '+' : ''}${d.round()} %';

/// The time of every AI module (military, hunt, diplomacy ...), from the
/// profile runs: first summed over all games, then game by game. With [base]
/// each module is compared with the baseline, for the games that play the same
/// in both (another course of play spends its time elsewhere).
String renderModules(Map<String, dynamic> run, {Map<String, dynamic>? base}) {
  final out = StringBuffer();
  final scenarios = run['scenarios'] as Map<String, dynamic>;
  final baseScenarios = base == null ? <String, dynamic>{} : base['scenarios'] as Map<String, dynamic>;
  final games = [
    for (final e in scenarios.entries)
      if (e.value['kind'] == 'game' && e.value['modulesMs'] != null) e,
  ];
  if (games.isEmpty) return '';
  bool comparable(String name, Map<String, dynamic> v) {
    final b = baseScenarios[name] as Map<String, dynamic>?;
    return b != null &&
        b['modulesMs'] != null &&
        b['specHash'] == v['specHash'] &&
        '${b['behaviour']}' == '${v['behaviour']}';
  }

  final used = base == null ? games : [for (final e in games) if (comparable(e.key, e.value)) e];

  // 1. all games together
  final now = <String, double>{}, then = <String, double>{};
  var roundNow = 0.0, roundThen = 0.0;
  for (final e in used) {
    for (final m in (e.value['modulesMs'] as Map<String, dynamic>).entries) {
      now[m.key] = (now[m.key] ?? 0) + (m.value as num).toDouble();
    }
    roundNow += (e.value['profileTotalMs'] as num?)?.toDouble() ?? 0;
    if (base != null) {
      final b = baseScenarios[e.key] as Map<String, dynamic>;
      for (final m in (b['modulesMs'] as Map<String, dynamic>).entries) {
        then[m.key] = (then[m.key] ?? 0) + (m.value as num).toDouble();
      }
      roundThen += (b['profileTotalMs'] as num?)?.toDouble() ?? 0;
    }
  }
  final names = {...now.keys, ...then.keys}.where((k) => !_nested(k)).toList()
    ..sort((a, b) => (now[b] ?? then[b] ?? 0).compareTo(now[a] ?? then[a] ?? 0));
  final sumNow = names.fold<double>(0, (a, k) => a + (now[k] ?? 0));
  final sumThen = names.fold<double>(0, (a, k) => a + (then[k] ?? 0));
  out.writeln('### Time per AI module, all computer players, summed over ${used.length} game${used.length == 1 ? '' : 's'} (profile run)');
  out.writeln('A module\'s time includes the commands it runs (state copies, rules, path searches), not only its thinking. '
      '`air.fly.*` run inside `air.fly` and are not counted twice.');
  if (base != null && used.length < games.length) {
    out.writeln('Compared only for the ${used.length} of ${games.length} games that play the same as in the baseline.');
  }
  out.writeln();
  final rows = <List<String>>[];
  for (final k in names) {
    final v = now[k] ?? 0;
    if (v < 0.5 && (then[k] ?? 0) < 0.5) continue;
    rows.add([
      k,
      fmt(v, 0),
      sumNow == 0 ? '-' : '${(v / sumNow * 100).round()} %',
      if (base != null) ...[fmt(then[k] ?? 0, 0), _deltaMod(then[k] ?? 0, v)],
    ]);
    for (final sub in now.keys.where((n) => _nested(n) && n.startsWith('$k.')).toList()..sort()) {
      rows.add(['  $sub', fmt(now[sub]!, 0), '', if (base != null) ...[fmt(then[sub] ?? 0, 0), '']]);
    }
  }
  rows.add([
    'all modules',
    fmt(sumNow, 0),
    '100 %',
    if (base != null) ...[fmt(sumThen, 0), _deltaMod(sumThen, sumNow)],
  ]);
  rows.add([
    'AI time / round time',
    roundNow == 0 ? '-' : '${(sumNow / roundNow * 100).round()} %',
    '',
    if (base != null) ...[roundThen == 0 ? '-' : '${(sumThen / roundThen * 100).round()} %', ''],
  ]);
  out.writeln(table(['module', 'ms', 'share', if (base != null) ...['baseline ms', 'vs baseline']], rows, left: {0}));
  out.writeln();

  // 2. game by game
  final all = <String>{for (final e in games) ...(e.value['modulesMs'] as Map<String, dynamic>).keys.where((k) => !_nested(k))};
  final order = all.toList()..sort((a, b) => (now[b] ?? 0).compareTo(now[a] ?? 0));
  out.writeln(base == null
      ? '### Time per AI module, game by game: ms (share of the AI time of that game)'
      : '### Time per AI module, game by game: ms (change against the baseline)');
  out.writeln();
  final grid = <List<String>>[];
  for (final k in order) {
    final cells = <String>[];
    var any = false;
    for (final e in games) {
      final mods = e.value['modulesMs'] as Map<String, dynamic>;
      final v = (mods[k] as num?)?.toDouble() ?? 0;
      if (v > 0) any = true;
      if (base == null) {
        final sum = _moduleSum(mods);
        cells.add(v == 0 ? '-' : '${fmt(v, 0)} (${sum == 0 ? 0 : (v / sum * 100).round()} %)');
      } else if (comparable(e.key, e.value)) {
        final bm = (baseScenarios[e.key]['modulesMs'] as Map<String, dynamic>)[k];
        final b = (bm as num?)?.toDouble() ?? 0;
        cells.add(v == 0 && b == 0 ? '-' : ((b < 20 && v < 20) || (v - b).abs() < 25) ? '${fmt(v, 0)} (~)' : b == 0 ? '${fmt(v, 0)} (new)' : '${fmt(v, 0)} (${_pctShort((v - b) / b * 100)})');
      } else {
        cells.add(v == 0 ? '-' : '${fmt(v, 0)} (n/a)');
      }
    }
    if (any) grid.add([k, ...cells]);
  }
  out.writeln(table(['module', for (final e in games) e.key], grid, left: {0}));
  out.writeln();
  return out.toString();
}
