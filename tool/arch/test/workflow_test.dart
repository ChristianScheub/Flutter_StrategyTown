import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

/// Steps that only fill in what a developer's machine knows or does by hand.
const _ciOnly = {'SDK versions', 'Is the game meant to change?'};

/// What CI and a developer's machine fill in differently: the folder of the web app, where the compiled server goes,
/// and what the determinism check compares.
final _values = RegExp(r' --base-href "[^"]*"| -o "[^"]*"| HEAD (HEAD\^1|"\$base")$');

String _command(String line) => line.trim().replaceAll(_values, '');

void main() {
  final workflow = loadYaml(File('../../.github/workflows/tests.yml').readAsStringSync()) as YamlMap;
  final jobs = workflow['jobs'] as YamlMap;

  test('ci-ok waits for every job of tests.yml', () {
    expect(((jobs['ci-ok'] as YamlMap)['needs'] as YamlList).toSet(), jobs.keys.toSet()..remove('ci-ok'),
        reason: 'A job that ci-ok does not need can fail without holding up a merge.');
  });

  test('tool/check.sh runs what tests.yml runs', () {
    final script = File('../../tool/check.sh').readAsStringSync();
    // `changes` and `ci-ok` check nothing: they decide which jobs run and sum them up.
    final checks = jobs.keys.cast<String>().toSet()..removeAll(['changes', 'ci-ok']);
    expect(RegExp(r'^jobs=\((.*)\)$', multiLine: true).firstMatch(script)![1]!.split(' ').toSet(), checks,
        reason: 'the jobs tool/check.sh knows');
    for (final job in checks) {
      final body = RegExp('^job_${job.replaceAll('-', '_')}\\(\\) \\{\$(.*?)^\\}\$', multiLine: true, dotAll: true).firstMatch(script)?[1];
      expect(body, isNotNull, reason: 'tool/check.sh has no function for the job $job');
      final here = body!.split('\n').map(_command).toSet();
      for (final step in (jobs[job] as YamlMap)['steps'] as YamlList) {
        final run = (step as YamlMap)['run'] as String?;
        if (run == null || _ciOnly.contains(step['name'])) continue;
        final folder = step['working-directory'] as String?;
        if (folder != null) expect(here, contains('cd $folder'), reason: 'tool/check.sh, job $job');
        for (final line in run.trim().split('\n')) {
          expect(here, contains(_command(line)), reason: 'tool/check.sh, job $job: a command of tests.yml is missing');
        }
      }
    }
  });
}
