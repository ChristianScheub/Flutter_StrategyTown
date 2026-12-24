import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

void main() {
  test('ci-ok waits for every job of tests.yml', () {
    final workflow = loadYaml(File('../../.github/workflows/tests.yml').readAsStringSync()) as YamlMap;
    final jobs = workflow['jobs'] as YamlMap;
    expect(((jobs['ci-ok'] as YamlMap)['needs'] as YamlList).toSet(), jobs.keys.toSet()..remove('ci-ok'),
        reason: 'A job that ci-ok does not need can fail without holding up a merge.');
  });
}
