import 'package:test/test.dart';

import '../tool/mission_report.dart';
import '../tool/mission_report_compare.dart';

/// The table of the missions (`tool/mission_report.dart`): one mission played, and two tables compared.
void main() {
  // The turns and the refused commands come from the line the engine prints: a changed line must not go unnoticed.
  test('a played mission has a line per test player, with the turns of the enemy and what was refused', () {
    final rows = parseReport('${columns.join(',')}\n${playMission('foundations_03').join('\n')}\n')['foundations_03']!;
    expect(rows.keys, ['solution', 'blunt', 'idle']);
    for (final row in rows.values) {
      expect(int.parse(row['turns']!), greaterThan(0));
      expect(int.parse(row['turns_beside']!), greaterThan(0));
      expect(int.parse(row['refused']!), greaterThan(0));
    }
  });

  String line(String mission, String player,
          {String result = 'won', int stars = 3, int? hit, int errors = 0, int ms = 100}) =>
      [mission, 'one', player, result, stars, 10, 2, hit ?? '', 9, 4, 1, 8, 3, errors, 5, 'you=4/0;foe=8/1', ms].join(',');
  String report(List<String> lines) => '${columns.join(',')}\n${lines.join('\n')}\n';
  List<String> mission(String id, {String blunt = 'lost', int stars = 3, String idle = 'lost', int errors = 0}) => [
        line(id, 'solution', stars: stars, errors: errors),
        line(id, 'blunt', result: blunt, stars: 0),
        line(id, 'idle', result: idle, stars: 0, hit: 7),
      ];

  test('the same figures break no limit, whatever the times', () {
    final before = report(mission('one_01'));
    final after = report([for (final l in mission('one_01')) l.replaceFirst(RegExp(r'100$'), '900')]);
    final table = compareReports(before, after);
    expect(table, contains('None broken.'));
    expect(table, contains('| one_01 | won 3* r10, -2 | lost r10 | hit r7 | 3/12 | 9/24 | 0 | 15 | you=4/0;foe=8/1 |'));
    expect(table, isNot(contains('900')));
  });

  test('a lost star, an idle winner and an error of the agent are named', () {
    final table = compareReports(report(mission('one_01')), report(mission('one_01', stars: 2, idle: 'won', errors: 1)));
    expect(table, contains('one_01: model solution has fewer stars (3 → 2)'));
    expect(table, contains('one_01: the idle player wins'));
    expect(table, contains('one_01: 1 errors of the agent'));
    expect(table, contains('| ⚠ one_01 | won 3* r10, -2 → won 2* r10, -2 |'));
  });

  test('a model solution that no longer wins is named', () {
    final after = report(mission('one_01')).replaceFirst('solution,won', 'solution,lost');
    expect(compareReports(report(mission('one_01')), after), contains('one_01: model solution does not win (lost r10'));
  });

  test('blunt wins may move by two in a chapter, not by three', () {
    String chapter(int wins) =>
        report([for (var i = 1; i <= 4; i++) ...mission('one_0$i', blunt: i <= wins ? 'won' : 'lost')]);
    expect(compareReports(chapter(0), chapter(2)), contains('None broken.'));
    expect(compareReports(chapter(0), chapter(3)), contains('wins of the blunt player moved by more than 2 (0 → 3)'));
    expect(compareReports(chapter(4), chapter(1)), contains('(4 → 1)'));
  });

  test('a mission that is in one file only is named, and another file is refused', () {
    expect(compareReports(report(mission('one_01')), report([...mission('one_01'), ...mission('one_02')])),
        contains('one_02: only in the second file'));
    expect(() => parseReport('mission,stars\n'), throwsFormatException);
  });
}
