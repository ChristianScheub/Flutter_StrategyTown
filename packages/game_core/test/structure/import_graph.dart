/// The real import graph of `packages/game_core/lib/src`, for the structural tests.
///
/// Not a test itself (the name does not end in `_test.dart`); `import_closure_test.dart`
/// uses it, and so can later layer tests (concept ADR-008, section 11.6).
library;

import 'dart:io';

import 'package:path/path.dart' as p;

/// The barrel of the package; nothing under `lib/src` may import it.
const barrel = 'game_core.dart';

/// One `import`, `export` or `part` directive of a file.
class Directive {
  const Directive(this.uri, this.target);

  /// The URI exactly as written in the source.
  final String uri;

  /// The file it points to, relative to `lib/` (for example `src/models/models.dart` or
  /// `game_core.dart`), or null for `dart:` and other packages.
  final String? target;
}

/// The import graph of the files under `lib/src`; the paths in it are relative to `lib/src`
/// (`models/map/tile.dart`).
class ImportGraph {
  ImportGraph._(this.directives);

  /// Every `.dart` file under `lib/src` and its directives.
  final Map<String, List<Directive>> directives;

  /// Reads the package at [packageRoot] (the folder that holds `pubspec.yaml`).
  factory ImportGraph.read(String packageRoot) {
    final lib = Directory(p.join(packageRoot, 'lib'));
    final src = Directory(p.join(lib.path, 'src'));
    if (!src.existsSync()) {
      throw StateError('No lib/src under $packageRoot: run the test from packages/game_core.');
    }
    final files = src
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    return ImportGraph._({
      for (final f in files)
        p.relative(f.path, from: src.path): _directivesOf(f, p.relative(f.path, from: lib.path)),
    });
  }

  static final _directive = RegExp(r'''^\s*(?:import|export|part)\s+(?:'([^']+)'|"([^"]+)")''', multiLine: true);

  static List<Directive> _directivesOf(File file, String pathInLib) {
    final dir = p.dirname(pathInLib);
    return [
      for (final m in _directive.allMatches(file.readAsStringSync()))
        Directive(m.group(1) ?? m.group(2)!, _resolve(m.group(1) ?? m.group(2)!, dir)),
    ];
  }

  /// The target of [uri], written in a file of folder [dir] (relative to `lib/`).
  static String? _resolve(String uri, String dir) {
    if (uri.startsWith('dart:')) return null;
    if (uri.startsWith('package:')) {
      const own = 'package:game_core/';
      return uri.startsWith(own) ? uri.substring(own.length) : null;
    }
    return p.normalize(p.join(dir, uri));
  }

  /// The files under `lib/src` that [file] imports, exports or has as a part.
  Set<String> importsOf(String file) => {
        for (final d in directives[file]!)
          if (_underSrc(d.target) case final t?) t,
      };

  /// Every (importer, imported) pair between files under `lib/src`, sorted.
  List<(String, String)> get fileEdges => [
        for (final file in directives.keys)
          for (final target in importsOf(file)) (file, target),
      ];

  /// The files that import the public barrel (`package:game_core/game_core.dart` or a relative form).
  List<String> get barrelImporters => [
        for (final e in directives.entries)
          if (e.value.any((d) => d.target == barrel)) e.key,
      ];

  /// The top-level folder of a path under `lib/src` (`models/map/tile.dart` -> `models`).
  static String folderOf(String file) => p.split(file).first;

  /// The folder-to-folder edges as `a -> b` lines, sorted, without edges inside one folder.
  List<String> get folderEdges => {
        for (final (from, to) in fileEdges)
          if (folderOf(from) != folderOf(to)) '${folderOf(from)} -> ${folderOf(to)}',
      }.toList()
        ..sort();

  /// A path relative to `lib/` as a path relative to `lib/src`, or null outside `lib/src`.
  static String? _underSrc(String? target) {
    if (target == null || !p.isWithin('src', target)) return null;
    return p.relative(target, from: 'src');
  }
}
