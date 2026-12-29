import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';

import 'counter_matrix_passes.dart';
import 'counter_matrix_report.dart';
import 'counter_matrix_rows.dart';
import 'counter_matrix_stealth.dart';
import 'counter_matrix_strikes.dart';

export 'counter_matrix_rows.dart';
import 'package:game_ai/internals.dart';

/// The balance tool of the arsenal concept (section 17, 6.3): it fights stacks of equal cost against each other and prints
/// the matrices and the cross-checks that the stages gate on.
///
///   dart run tool/counter_matrix.dart [--pass engagement|reach|all] [--budget N] [--types a,b,c] [--new a,b,c]
///       [--format table|json] [--out file] [--strikes] [--prices]
///
/// Without a pass it prints the **unit list**: every armed unit type (the definition of 6.2.1 rule 7: the unit that
/// `UnitFactory.createUnit` makes has an attack above 0, except the commander and the virtual tower) with its role, domain,
/// stats and price, and the price in one number (`cost`, the sum of the per-resource prices at level 1 of the building that
/// trains it) that "of equal cost" means. The JSON has the same fields.
///
/// With `--pass` it fights (PR 1.0; `counter_matrix_passes.dart`, `counter_matrix_checks.dart`, `counter_matrix_report.dart`):
///
///  * `engagement`: stacks of equal cost (`--budget`, default 6000) with alternating strikes, both starting orders averaged,
///    range and movement ignored; the matrix and the checks (a) and (b) of 6.3;
///  * `reach`: the same stacks on a line at the distance `max(reachOf(A), reachOf(B)) + 1`, walking and striking by their
///    actions, at the stride 1 and at the stride 2 of the land units; the same checks (check (d));
///  * `all`: both.
///
/// `--new` names the unit types that the stage adds: check (b) gates only those (the roster of today is printed as info, since the
/// stage changes no existing stat); without it every type is gated. The exit code is 0 when every check of every pass holds, 1 when one fails (the last line says `RESULT PASS` or
/// `RESULT FAIL`). The stealth strike, concealment in the reach pass and check (c) (PR 2.0, `counter_matrix_stealth.dart`) run in
/// every pass whenever a unit of the list has stealth data; the building-strike table comes with PR 7.0 and `--prices` (the price share
/// of every upgrade link) with PR 16.6.
const passes = {
  'engagement': 'the engagement pass',
  'reach': 'the reach pass',
  'all': 'both passes',
};

String renderTable(List<UnitRow> rows) {
  final head = ['type', 'role', 'domain', 'attack', 'defence', 'health', 'range', 'actions', 'trainer', for (final r in ResourceType.values) r.name, 'cost'];
  final body = [
    for (final r in rows)
      [
        r.type.name, r.role.name, r.domain.name, '${r.attack}', '${r.defense}', '${r.health}', '${r.range}', '${r.actions}',
        r.trainer ?? '-',
        for (final res in ResourceType.values) '${r.price[res] ?? 0}',
        '${r.cost}',
      ],
  ];
  final widths = [for (var c = 0; c < head.length; c++) [head[c], ...body.map((b) => b[c])].map((s) => s.length).reduce((a, b) => a > b ? a : b)];
  String line(List<String> cells) => '| ${[for (var c = 0; c < cells.length; c++) cells[c].padRight(widths[c])].join(' | ')} |';
  return [line(head), '|${widths.map((w) => '-' * (w + 2)).join('|')}|', ...body.map(line)].join('\n');
}

void main(List<String> args) {
  CentralAi.install();
  exit(run(args));
}

int run(List<String> args) {
  CentralPlayers.verbose = false;
  String? opt(String name) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
  }

  if (args.contains('--help') || args.contains('-h')) {
    print('dart run tool/counter_matrix.dart [--pass engagement|reach|all] [--budget N] [--types a,b,c] [--new a,b,c] [--format table|json] [--out file] [--strikes] [--prices]');
    return 0;
  }
  final pass = opt('pass');
  if (pass != null && !passes.containsKey(pass)) {
    stderr.writeln('unknown pass "$pass" (engagement, reach, all)');
    return 64;
  }
  if (args.contains('--prices')) {
    final rows = <String>['from,to,resource,price,successor,percent'];
    for (final from in UnitType.values) {
      final to = UnitSpecs.of(from).successor;
      if (to == null) continue;
      final cost = UnitUpgradeRules.price(from, to);
      for (final e in UnitUpgradeRules.listCost(to).entries) {
        if (e.value <= 0) continue;
        final n = cost[e.key] ?? 0;
        rows.add('${from.name},${to.name},${e.key.name},$n,${e.value},${(100 * n / e.value).toStringAsFixed(2)}');
      }
    }
    final path = opt('out');
    final report = rows.join('\n');
    if (path == null) {
      print(report);
    } else {
      File(path).writeAsStringSync('$report\n');
    }
    return 0;
  }
  final format = opt('format') ?? 'table';
  if (format != 'table' && format != 'json') {
    stderr.writeln('unknown format "$format" (table, json)');
    return 64;
  }
  final budget = int.tryParse(opt('budget') ?? '$defaultBudget');
  if (budget == null || budget < 1) {
    stderr.writeln('--budget wants a whole number above 0');
    return 64;
  }
  final types = opt('types');
  final only = types?.split(',').where((s) => s.isNotEmpty).toSet();
  if (only != null) {
    final unknown = only.where((n) => !UnitType.values.any((t) => t.name == n));
    if (unknown.isNotEmpty) {
      stderr.writeln('unknown unit types: ${unknown.join(', ')}');
      return 64;
    }
  }
  final added = opt('new')?.split(',').where((s) => s.isNotEmpty).toSet();
  final unknownNew = added?.where((n) => !UnitType.values.any((t) => t.name == n));
  if (unknownNew != null && unknownNew.isNotEmpty) {
    stderr.writeln('unknown unit types in --new: ${unknownNew.join(', ')}');
    return 64;
  }
  final addedTypes = added == null ? null : {for (final t in UnitType.values) if (added.contains(t.name)) t};
  final rows = unitRows(only: only);
  var code = 0;
  final String text;
  if (args.contains('--strikes')) {
    final strikes = strikeRows(budget);
    text = format == 'json'
        ? const JsonEncoder.withIndent(' ').convert({'budget': budget, 'strikes': strikes})
        : 'Building strikes at a budget of $budget per volley\n\n${renderStrikeTable(strikes)}';
  } else if (pass == null) {
    text = format == 'json'
        ? const JsonEncoder.withIndent(' ').convert({
            'tool': 'counter_matrix',
            'units': [for (final r in rows) r.toJson()],
          })
        : '${renderTable(rows)}\n\n${rows.length} armed unit types; cost = the sum of the prices at the trainer (level 1).';
  } else {
    final specs = passesOf(pass, budget), checks = checksOf(rows, specs, added: addedTypes);
    final stealth = stealthChecks(rows, units: unitDetectors(rows), buildings: buildingDetectors());
    text = format == 'json'
        ? const JsonEncoder.withIndent(' ').convert(reportJson(rows, specs, checks, budget: budget, stealth: stealth))
        : renderReport(rows, specs, checks, budget: budget, stealth: stealth);
    if (!checks.every((c) => c.holds) || !stealth.every((c) => c.holds)) code = 1;
  }
  final out = opt('out');
  if (out != null) {
    File(out).writeAsStringSync('$text\n');
    stderr.writeln('wrote $out');
  } else {
    print(text);
  }
  return code;
}
