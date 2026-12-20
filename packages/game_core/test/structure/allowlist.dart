/// Allowlists that can only shrink, for the structural tests (concept ADR-008, R-13, K-23).
///
/// A list is a plain text file next to the tests: one entry per line, sorted, `#` starts a comment.
/// The tests run from `packages/game_core`, like `dart test` does.
library;

import 'dart:io';

import 'package:test/test.dart';

/// The entries of the allowlist file [name] in `test/structure/`.
Set<String> readAllowlist(String name) {
  final file = File('test/structure/$name');
  if (!file.existsSync()) fail('${file.path} not found: run the tests from packages/game_core.');
  return {
    for (final line in file.readAsLinesSync().map((l) => l.trim()))
      if (line.isNotEmpty && !line.startsWith('#')) line,
  };
}

/// Fails when [actual] differs from the allowlist [file]. A new entry must be fixed in the code,
/// never added to the list; an entry that is gone must be deleted from the list.
void expectAllowlist(Set<String> actual, {required String file, required String what}) {
  final allowed = readAllowlist(file);
  final added = actual.difference(allowed).toList()..sort();
  final gone = allowed.difference(actual).toList()..sort();
  expect(added, isEmpty,
      reason: 'New entries ($what) that test/structure/$file does not allow. Fix the code, '
          'do not add the entry to the list (the list can only shrink).');
  expect(gone, isEmpty,
      reason: 'test/structure/$file lists entries ($what) that no longer exist. Remove these '
          'lines from it, so that the list shrinks and the new state stays enforced.');
}
