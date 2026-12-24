/// The game packages must compile to JavaScript (the web build uses them). This finds, also in code nobody calls,
/// integer literals JavaScript cannot hold and imports such as `dart:ffi` or `dart:mirrors`. It does not find
/// `dart:io`, which compiles and fails only when it runs: the rules of `architecture_test.dart` cover that.
@Timeout(Duration(minutes: 5))
library;

import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('the public barrels compile to JavaScript', () async {
    final out = Directory.systemTemp.createTempSync('arch_web_');
    addTearDown(() => out.deleteSync(recursive: true));
    final result = await Process.run(Platform.resolvedExecutable,
        ['compile', 'js', '--output', '${out.path}/barrels.js', 'test/fixtures/public_barrels.dart']);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });
}
