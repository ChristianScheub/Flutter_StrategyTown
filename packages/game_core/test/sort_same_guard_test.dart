@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('every sort by a comparison in the engine gives the same order everywhere', () {
    // `sort()` of strings or numbers is safe: equal ones cannot be told apart. A sort by a comparison goes through `sortSame`.
    final found = <String>[
      for (final file in Directory('lib').listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') && !file.path.endsWith('same_sort.dart'))
          for (final (i, line) in file.readAsLinesSync().indexed)
            if (!line.trimLeft().startsWith('//') && RegExp(r'\.sort\((?!\))').hasMatch(line)) '${file.path}:${i + 1}',
    ];
    expect(found, isEmpty);
  });
}
