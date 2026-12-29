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
      final name = '${start.replaceAll(RegExp(r'[^A-Za-z0-9]'), '_')}_${width}x$height';
      final notch = width < 500 && height > 800; // the phone as an app; the browser window keeps no safe area
      File('${dir.path}/${name}_test.dart').writeAsStringSync('''
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../crawler.dart';

void main() => crawl('$start', const Size($width, $height), steps: $steps, notch: $notch);
''');
      runs++;
    }

    // The game in an iPhone browser (390x675, from a screenshot), iPhone 18 Pro, iPhone 18 Pro Max, MacBook Air 13.6" (logical sizes).
    for (final start in ['fresh', 'after:40', 'after:150']) {
      for (final (w, h) in [(390, 675), (402, 874), (440, 956), (1470, 956)]) {
        run(start, w, h, 200);
      }
    }
    for (final s in [...ScenarioCatalog.all, ...Campaign.missions]) {
      run('scenario:${s.id}', 390, 675, 60);
    }
    print('PLAN $runs runs');
  });
}
