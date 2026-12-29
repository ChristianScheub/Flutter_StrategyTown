/// The second mode of `mission_report.dart`: two of its CSV files, before and after a change, as one Markdown table per
/// chapter, with what breaks a limit on top. Pure text in, text out (tested by `test/mission_report_test.dart`).
library;

/// The columns of the CSV, in this order. `ms` is a timing and is never compared.
const columns = [
  'mission', 'chapter', 'player', 'result', 'stars', 'rounds', 'losses', 'first_hit', 'turns', 'turns_beside',
  'turns_beside_no_attack', 'enemy_units', 'enemy_never_acted', 'agent_errors', 'refused', 'pieces', 'ms',
];

/// The wins of the blunt player may move by this much per chapter.
const bluntWinsLimit = 2;

typedef Row = Map<String, String>;

/// The rows of [csv] by mission and test player, in the order of the file.
Map<String, Map<String, Row>> parseReport(String csv) {
  final lines = [for (final l in csv.split('\n')) if (l.trim().isNotEmpty) l.trim()];
  if (lines.isEmpty || lines.first != columns.join(',')) {
    throw const FormatException('not a mission report: unknown header');
  }
  final result = <String, Map<String, Row>>{};
  for (final line in lines.skip(1)) {
    final cells = line.split(',');
    if (cells.length != columns.length) throw FormatException('wrong number of cells: $line');
    final row = {for (var i = 0; i < columns.length; i++) columns[i]: cells[i]};
    (result[row['mission']!] ??= {})[row['player']!] = row;
  }
  return result;
}

int _int(Row? r, String column) => int.tryParse(r?[column] ?? '') ?? 0;

int _sum(Map<String, Row> rows, String column) => rows.values.fold(0, (s, r) => s + _int(r, column));

String _change(String before, String after) => before == after ? before : '$before → $after';

String _result(Row? r) => r == null
    ? '-'
    : switch (r['result']) {
        'won' => 'won ${r['stars']}* r${r['rounds']}',
        'lost' => 'lost r${r['rounds']}',
        _ => 'open',
      };

String _solution(Row? r) => r == null ? '-' : '${_result(r)}, -${r['losses']}';

String _idle(Row? r) => r == null
    ? '-'
    : '${r['first_hit']!.isEmpty ? 'never hit' : 'hit r${r['first_hit']}'}${r['result'] == 'won' ? ', **wins**' : ''}';

/// The Markdown report of the change from [before] to [after] (two CSV texts).
String compareReports(String before, String after) {
  final old = parseReport(before), now = parseReport(after);
  final problems = <String>[];
  final chapters = <String, List<String>>{};
  for (final m in {...old.keys, ...now.keys}) {
    final chapter = (now[m] ?? old[m])!.values.first['chapter']!;
    (chapters[chapter] ??= []).add(m);
  }

  final tables = StringBuffer();
  for (final MapEntry(key: chapter, value: missions) in chapters.entries) {
    tables
      ..writeln('\n## $chapter\n')
      ..writeln('| Mission | Model solution (result, losses) | Blunt | Idle | Beside, no attack / beside (turns) '
          '| Never acted / enemy units | Errors | Refused | Units/orders per side |')
      ..writeln('|---|---|---|---|---|---|---|---|---|');
    var bluntOld = 0, bluntNow = 0;
    for (final m in missions) {
      final a = old[m], b = now[m];
      if (a == null || b == null) {
        problems.add('$m: only in the ${a == null ? 'second' : 'first'} file');
        continue;
      }
      final found = <String>[];
      final sa = a['solution'], sb = b['solution'];
      if (sa != null && sb != null) {
        if (sb['result'] != 'won') {
          found.add('model solution does not win (${_result(sb)}, before ${_result(sa)})');
        } else if (_int(sb, 'stars') < _int(sa, 'stars')) {
          found.add('model solution has fewer stars (${sa['stars']} → ${sb['stars']})');
        }
      }
      if (b['idle']?['result'] == 'won') found.add('the idle player wins');
      final errors = _sum(b, 'agent_errors');
      if (errors > 0) found.add('$errors errors of the agent');
      problems.addAll([for (final f in found) '$m: $f']);
      if (a['blunt']?['result'] == 'won') bluntOld++;
      if (b['blunt']?['result'] == 'won') bluntNow++;

      String total(String column) => _change('${_sum(a, column)}', '${_sum(b, column)}');
      String ratio(String x, String y) => _change('${_sum(a, x)}/${_sum(a, y)}', '${_sum(b, x)}/${_sum(b, y)}');
      tables.writeln('| ${found.isEmpty ? '' : '⚠ '}$m | ${_change(_solution(sa), _solution(sb))} '
          '| ${_change(_result(a['blunt']), _result(b['blunt']))} | ${_change(_idle(a['idle']), _idle(b['idle']))} '
          '| ${ratio('turns_beside_no_attack', 'turns_beside')} | ${ratio('enemy_never_acted', 'enemy_units')} '
          '| ${total('agent_errors')} | ${total('refused')} '
          '| ${_change(a.values.first['pieces']!, b.values.first['pieces']!)} |');
    }
    tables.writeln('\nWins of the blunt player: ${_change('$bluntOld', '$bluntNow')}.');
    if ((bluntNow - bluntOld).abs() > bluntWinsLimit) {
      problems.add('$chapter: wins of the blunt player moved by more than $bluntWinsLimit ($bluntOld → $bluntNow)');
    }
  }

  return [
    '# Missions before and after\n',
    'A cell with `before → after` changed. `-N` are the units the player lost. The columns from "Beside" on add up the '
        'three test players. Times are not compared.\n',
    '## Limits\n',
    if (problems.isEmpty) 'None broken.' else for (final p in problems) '- ⚠ $p',
    tables.toString().trimRight(),
    '',
  ].join('\n');
}
