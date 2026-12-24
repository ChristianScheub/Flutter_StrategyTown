// Writes one small test file per run into generated/, from the catalogs: a new scenario or mission is a new run.
// Every file is a test of its own isolate, so no static state of the app leaks from one run into the next.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_scenarios/game_scenarios.dart';

void main() {
  test('plan', () {
    final dir = Directory('crawler_prototype/generated');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync();
    var runs = 0;
    void run(String start, int width, int height, int steps) {
      final name = '${start.replaceAll(RegExp(r'[^A-Za-z0-9]'), '_')}_$width';
      File('${dir.path}/${name}_test.dart').writeAsStringSync('''
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../crawler.dart';

void main() => crawl('$start', const Size($width, $height), steps: $steps);
''');
      runs++;
    }

    for (final start in ['fresh', 'after:40', 'after:150']) {
      for (final (w, h) in [(360, 640), (390, 844), (1280, 720)]) {
        run(start, w, h, 200);
      }
    }
    for (final s in [...ScenarioCatalog.all, ...Campaign.missions]) {
      run('scenario:${s.id}', 390, 844, 60);
    }
    print('PLAN $runs runs');
  });
}
