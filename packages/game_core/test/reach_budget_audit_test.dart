import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('land route length and range checks use stride-aware movement budgets',
      () {
    final root = Directory.current;
    final directories = [
      Directory('${root.path}/../game_ai/lib/src'),
      Directory('${root.path}/lib/src/rules'),
      Directory('${root.path}/../../flutter_app/lib/services'),
      Directory('${root.path}/../../flutter_app/lib/ui3d'),
      Directory('${root.path}/../../flutter_app/lib/screens'),
    ];
    // These are direct tile comparisons or route cuts. Passing an action
    // budget to PathFinder.reachable is safe and intentionally excluded.
    final route =
        RegExp(r'\b(route|path)\.length|manhattanDistance\(|\b(route|path)\[');
    final pool = RegExp(r'\b(actionsLeft|maxActions)\b');
    const allowed = {
      ': route[min(boat.actionsLeft, route.length) - 1];', // Boat stride is one.
    };
    final offenders = <String>[];
    for (final directory in directories) {
      expect(directory.existsSync(), isTrue, reason: directory.path);
      for (final file
          in directory.listSync(recursive: true).whereType<File>()) {
        if (!file.path.endsWith('.dart')) continue;
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i].trim();
          if (!allowed.contains(line) &&
              !line.contains('MovementRules.walkCost(') &&
              route.hasMatch(line) &&
              pool.hasMatch(line)) {
            // A positive-action guard in the same condition is safe.
            final withoutGuard =
                line.replaceAll(RegExp(r'\b\w+\.actionsLeft\s*>\s*0'), '');
            if (pool.hasMatch(withoutGuard)) {
              offenders.add('${file.path}:${i + 1} $line');
            }
          }
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'Use MovementRules.reachBudget, legEnd or walkCost');
  });
}
