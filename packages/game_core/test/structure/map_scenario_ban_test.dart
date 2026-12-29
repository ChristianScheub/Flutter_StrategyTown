/// Bans `map.scenario` outside `flutter_app/lib/ui_scene` (concept K-23, D-34).
///
/// Why: `TileMap.scenario` is the id of a map ("europe"); the scenario engine adds a different
/// thing, `state.scenario` (a `ScenarioState`). The getter stays only as an alias for the
/// `ui_scene` of the other developer; everybody else must switch to the region layer / the
/// scenario state later (PR 3b) and to `TileMap.mapId` for the map id.
///
/// MEASURING MODE (PR 1): today's offending files are recorded in
/// `allowed_map_scenario_files.txt`. A new offender fails, and so does a file that no longer
/// matches, so the list can only shrink.
library;

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'allowlist.dart';

/// The folders that are scanned, relative to the repository root (`../..` from `packages/game_core`).
const _repoRoot = '../..';
const _scanned = [
  'flutter_app/lib',
  'backend_service/lib',
  'packages/game_core/lib',
  'packages/game_core/tool',
  'packages/game_ai/lib',
];

/// The other developer's code, which may keep using the alias.
const _exempt = 'flutter_app/lib/ui_scene';

/// A use of the TileMap's getter: a receiver called `map`, `fooMap` or `tiles`
/// (`state.map.scenario`, `widget.map.scenario`, `tileMap.scenario`, `tiles.scenario`, `map?.scenario`).
/// `GameSetup.scenario` (`setup.scenario`) is another field and does not match, nor does
/// `state.scenario` (the future `ScenarioState`).
final _tileMapScenario = RegExp(r'\b(?:\w*[mM]ap|tiles)\??\.scenario\b');

void main() {
  test('only ui_scene reads TileMap.scenario', () {
    expectAllowlist(_filesReadingTileMapScenario(),
        file: 'allowed_map_scenario_files.txt', what: 'files that read TileMap.scenario');
  });

  test('the regex tells TileMap.scenario from GameSetup.scenario', () {
    const uses = ['map.scenario', 'state.map.scenario', 'widget.map?.scenario', 'tileMap.scenario', 'tiles.scenario'];
    const others = ['setup.scenario', 'GameSetup.scenario', 'state.scenario', 'result!.scenario', 'map.scenarioId'];
    for (final use in uses) {
      expect(_tileMapScenario.hasMatch(use), isTrue, reason: use);
    }
    for (final other in others) {
      expect(_tileMapScenario.hasMatch(other), isFalse, reason: other);
    }
  });
}

/// The files (relative to the repository root, `/` separated) outside [_exempt] that read
/// `TileMap.scenario`. Line comments are ignored.
Set<String> _filesReadingTileMapScenario() {
  final files = <String>{};
  for (final root in _scanned) {
    final dir = Directory(p.join(_repoRoot, root));
    if (!dir.existsSync()) fail('${dir.path} not found: run the tests from packages/game_core of the full repository.');
    for (final file in dir.listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final path = p.posix.joinAll(p.split(p.relative(file.path, from: _repoRoot)));
      if (p.posix.isWithin(_exempt, path)) continue;
      final lines = file.readAsLinesSync().map((line) => line.split('//').first);
      if (lines.any(_tileMapScenario.hasMatch)) files.add(path);
    }
  }
  return files;
}
