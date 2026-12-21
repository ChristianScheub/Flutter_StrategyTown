import 'package:game_core/game_core.dart';

import 'counter_matrix_checks.dart';
import 'counter_matrix_passes.dart';
import 'counter_matrix_rows.dart';
import 'counter_matrix_stealth.dart';

/// The report of `tool/counter_matrix.dart` (PR 1.0): the matrices of the passes, the cross-checks (a), (b) and (d) of 6.3 and
/// their verdicts, as Markdown (the file that goes to `docs/concept/arsenal/analysis/`) or as JSON.

/// One pass of the report: its name and the fight of a pair.
class PassSpec {
  final String name;
  final Fight fight;
  const PassSpec(this.name, this.fight);
}

/// The passes of the report: the engagement pass and the reach pass at stride 1 and 2 (the stride of the land units that
/// `exoskeletons` brings in stage 14, 6.2.11). [budget] is the cost of a stack ([defaultBudget]).
List<PassSpec> passesOf(String pass, int budget, [Matchup matchup = tableMatchup]) => [
      if (pass == 'engagement' || pass == 'all')
        PassSpec('engagement', (a, b) => engagement(a, b, budget: budget, matchup: matchup)),
      if (pass == 'reach' || pass == 'all')
        for (final stride in const [1, 2])
          PassSpec('reach stride $stride', (a, b) => reach(a, b, budget: budget, stride: stride, matchup: matchup)),
    ];

String _cell(String s, int width) => s.padLeft(width);

String _short(UnitType t) => t.name.length <= 7 ? t.name : t.name.substring(0, 7);

/// The matrix of one pass: row against column, the force the row keeps minus the force the column keeps, in points of the
/// starting health (100: the row wins untouched, -100: the column does; a blank where the two cannot fight each other at all).
String renderMatrix(List<UnitRow> rows, Fight fight) {
  final head = '${''.padRight(8)}${rows.map((r) => _cell(_short(r.type), 8)).join()}';
  final body = [
    for (final a in rows)
      '${_short(a.type).padRight(8)}${[
        for (final b in rows)
          _cell(a == b ? '.' : (!canHit(a, b) && !canHit(b, a)) ? '' : '${(fight(a, b).margin * 100).round()}', 8)
      ].join()}',
  ];
  return [head, ...body].join('\n');
}

String _pct(double v) => '${(v * 100).round()} %';

/// The lines of check (a) of one pass.
List<String> renderRelations(PassChecks c) => [
      for (final r in c.relations)
        '- ${!r.gated ? r.kind.padRight(4) : r.holds ? 'ok  ' : 'FAIL'} ${r.counter.name} x${r.factor} against ${r.target.name}: ' +
            (r.pairs.isEmpty
                ? 'no pair of unit types that exist'
                : '${r.best.length} target types, the best counter wins with at least ${_pct(forceToWin)} left against ${r.holding}, keeps ${_pct(r.meanForce)} on average' +
                    (r.worst == null || r.worst!.holds
                        ? ''
                        : ', least ${_pct(r.worst!.outcome.forceA)} (${r.worst!.counter.type.name} against ${r.worst!.target.type.name})')),
    ];

/// The lines of check (b) of one pass: the types that beat more than a third of the others are listed, and the failures.
List<String> renderBeats(PassChecks c) => [
      for (final b in c.beats)
        '- ${!b.gated ? 'info' : b.holds ? 'ok  ' : 'FAIL'} ${b.unit.type.name} beats ${b.beaten.length} of ${b.others} ${b.unit.domain.name} types'
            '${b.beaten.isEmpty ? '' : ': ${b.beaten.map((u) => u.type.name).join(', ')}'}'
            '${b.exempt.isEmpty ? '' : '${b.beaten.isEmpty ? ':' : ';'} not counted, it is a hard counter of their role (check (a)): ${b.exempt.map((u) => u.type.name).join(', ')}'}',
    ];

/// The checks of every pass of [specs].
List<PassChecks> checksOf(List<UnitRow> rows, List<PassSpec> specs, {Set<UnitType>? added}) =>
    [for (final s in specs) passChecks(s.name, rows, s.fight, added: added)];

/// The whole report as Markdown ([checks] come from [checksOf], [stealth] from `stealthChecks`). The verdict lines name the pass and
/// the check; the last line is `RESULT PASS` when every check of every pass holds, check (c) included.
String renderReport(List<UnitRow> rows, List<PassSpec> specs, List<PassChecks> checks,
    {required int budget, List<StealthCheck> stealth = const []}) {
  final out = StringBuffer()
    ..writeln('# counter_matrix report')
    ..writeln()
    ..writeln('${rows.length} armed unit types, stacks of equal cost (budget $budget, the sum of the prices of the trainer), alternating '
        'strikes, both starting orders averaged; a cell is the share of its starting health that the row keeps minus the one the column '
        'keeps, in points (a strike is the attack less 5 % per defence point times the matchup of the counter table, no research, no rank).')
    ..writeln()
    ..writeln('Stack sizes: ${rows.map((r) => '${r.type.name} ${stackSize(r, budget)}').join(', ')}.')
    ..writeln();
  for (var i = 0; i < specs.length; i++) {
    final spec = specs[i], c = checks[i];
    out
      ..writeln('## ${spec.name}')
      ..writeln()
      ..writeln('```')
      ..writeln(renderMatrix(rows, spec.fight))
      ..writeln('```')
      ..writeln()
      ..writeln('### Check (a): the best counter of a hard counter (a factor of $hardCounterFactor or more; soft counters from $counterFactor and tilts are listed, not gated) keeps at least ${_pct(forceToWin)} of its force on average over the target types')
      ..writeln()
      ..writeln(renderRelations(c).join('\n'))
      ..writeln()
      ..writeln('### Check (b): no unit type of the stage beats more than ${(beatLimit * 100).round()} % of the other armed types of its domain (a win is ${(beatMargin * 100).round()} points or more; the types of a role that the unit is a hard counter of are not counted, check (a) gates them (D-50); the others are printed as info)')
      ..writeln()
      ..writeln(renderBeats(c).join('\n'))
      ..writeln();
  }
  if (stealth.isNotEmpty) {
    out
      ..writeln('## Stealth')
      ..writeln()
      ..writeln('The stealth strike: a stealth stack that is not exposed deals x$stealthStrikeFactor with its strike and is exposed for $exposeRounds rounds '
          'after it (the round of the strike and the next), so a stack that strikes in every round has the factor with its first strike only; '
          'the reach pass lets a stack strike an un-exposed stealth stack only from the distance at which its type detects it '
          '(`max(1, base range - signature)`, a unit next to it always does).')
      ..writeln()
      ..writeln('### Check (c): for every stealth unit a detector finds it from at least $minDetectionTiles tiles at a price no higher than its own, or is a building that stands anyway (no technology bonus)')
      ..writeln()
      ..writeln(renderStealthChecks(stealth).join('\n'))
      ..writeln();
  }
  final onesided = oneSided(rows);
  out
    ..writeln('## One-sided pairs (no engagement)')
    ..writeln()
    ..writeln('A pair in which only one side can hit is no fight (check (b) counts engagements): '
        '${onesided.isEmpty ? 'none' : onesided.map((p) => '${p.$1.type.name} hits ${p.$2.type.name}').join('; ')}.')
    ..writeln()
    ..writeln('## Verdict')
    ..writeln();
  for (final c in checks) {
    out.writeln('- ${c.name}: (a) ${c.holdsA ? 'holds' : 'FAILS'}, (b) ${c.holdsB ? 'holds' : 'FAILS'}');
  }
  if (stealth.isNotEmpty) out.writeln('- stealth: (c) ${stealth.every((c) => c.holds) ? 'holds' : 'FAILS'}');
  out.writeln();
  out.writeln(checks.every((c) => c.holds) && stealth.every((c) => c.holds) ? 'RESULT PASS' : 'RESULT FAIL');
  return out.toString();
}

/// The report as a JSON-ready map.
Map<String, dynamic> reportJson(List<UnitRow> rows, List<PassSpec> specs, List<PassChecks> checks,
        {required int budget, List<StealthCheck> stealth = const []}) =>
    {
      'holds': checks.every((c) => c.holds) && stealth.every((c) => c.holds),
      if (stealth.isNotEmpty)
        'c': {
          for (final c in stealth)
            c.unit.type.name: {
              'holds': c.holds,
              'detectors': [for (final d in c.detectors) {'name': d.name, 'building': d.building, 'range': d.rangeVs(c.unit.stealth!.signature), 'cost': d.cost}],
            },
        },
      'tool': 'counter_matrix',
      'budget': budget,
      'units': [for (final r in rows) r.toJson()],
      'passes': [
        for (var i = 0; i < specs.length; i++)
          {
            'name': specs[i].name,
            'matrix': {
              for (final a in rows)
                a.type.name: {
                  for (final b in rows)
                    if (a != b && (canHit(a, b) || canHit(b, a)))
                      b.type.name: (() {
                        final o = specs[i].fight(a, b);
                        return {
                          'forceA': o.forceA,
                          'forceB': o.forceB,
                          'rounds': o.rounds,
                          'unansweredA': o.unansweredA,
                          'unansweredB': o.unansweredB,
                        };
                      })(),
                },
            },
            'checks': (() {
              final c = checks[i];
              return {
                'a': {
                  for (final r in c.relations)
                    '${r.counter.name}>${r.target.name}': {
                      'factor': r.factor,
                      'pairs': r.pairs.length,
                      'holding': r.holding,
                      'meanForce': r.meanForce,
                      'holds': r.holds,
                    }
                },
                'b': {for (final b in c.beats) b.unit.type.name: {'beaten': b.beaten.map((u) => u.type.name).toList(), 'holds': b.holds}},
                'holds': c.holds,
              };
            })(),
          }
      ],
    };
