/// Layering of `lib/src`, checked on the real import graph (concept ADR-008, R-13, section 11.6).
///
/// MEASURING MODE (PR 1): the tests record what the code does today and pin it. They pass on the
/// current code, fail on every new dependency, and also fail when a recorded one disappears, so
/// the allowlists next to this file can only shrink.
library;

import 'package:test/test.dart';

import 'allowlist.dart';
import 'import_graph.dart';

/// The one edge from the engine block into the start (the "façade"), frozen because `agents/` is
/// not changed (concept C-01): `agents/neural` starts its games through the start service.
const _startService = 'services/controlService/init_game_for_gui_service.dart';
const _frozenFacadeEdges = {
  'agents/neural/episode.dart -> $_startService',
  'agents/neural/game_env.dart -> $_startService',
};

void main() {
  final graph = ImportGraph.read('.');

  group('import closure (measuring mode)', () {
    test('no file under lib/src imports the public barrel', () {
      expectAllowlist(graph.barrelImporters.toSet(),
          file: 'allowed_barrel_importers.txt', what: 'files that import package:game_core/game_core.dart');
    });

    test('agents/ reaches the start service only through the frozen façade edge', () {
      final edges = {
        for (final (from, to) in graph.fileEdges)
          if (ImportGraph.folderOf(from) == 'agents' && to == _startService) '$from -> $to',
      };
      expect(edges, _frozenFacadeEdges,
          reason: 'The frozen façade edge changed. A new edge from agents/ into the start is not '
              'allowed (agents/ is frozen); a vanished one means the façade moved: update this test.');
    });

    test('the folders of lib/src import each other only along today\'s edges', () {
      printOnFailure('File-level edges today: ${graph.fileEdges.length} (information only).');
      expectAllowlist(graph.folderEdges.toSet(),
          file: 'allowed_internal_edges.txt', what: 'folder-to-folder imports');
    });

    // A placeholder for PR 3b: the folders do not exist yet, the rule is already in place.
    test('future layers: nothing under lib/src imports a scenario or scenarios folder', () {
      final offenders = [
        for (final MapEntry(key: file, value: directives) in graph.directives.entries)
          for (final d in directives)
            if (_foldersOf(d.uri).any(const {'scenario', 'scenarios'}.contains)) '$file imports ${d.uri}',
      ];
      expect(offenders, isEmpty);
    });
  });
}

/// The folder names in [uri] (every path segment except the file name).
List<String> _foldersOf(String uri) {
  final segments = Uri.parse(uri).pathSegments;
  return segments.sublist(0, segments.length - 1);
}
