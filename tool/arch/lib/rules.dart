/// The architecture rules. Each one takes the repository and gives back its violations, one line each; an empty list
/// means the rule holds. The tables at the top are the architecture: changing one is a design decision.
library;

import 'repo.dart';

/// The internal packages each package may use in `lib/` and `bin/`.
const mayUse = <String, Set<String>>{
  'game_world': {},
  'game_core': {'game_world'},
  'game_scenarios': {'game_core', 'game_world'},
  'backend_service': {'game_core'},
};

/// The external packages the `lib/` of a package may import. The backend is a server and not restricted.
const externalPackages = <String, Set<String>>{
  'game_world': {},
  'game_core': {'equatable', 'riverpod'},
  'game_scenarios': {},
};

/// The only files in the `lib/` of the game packages that may import a platform library, and which.
const platformFiles = <String, Set<String>>{
  // Behind its own entry point `package:game_world/io.dart`, which no public barrel exports.
  'packages/game_world/lib/src/world/file_map_loader.dart': {'dart:io', 'dart:isolate'},
  // The web side of a conditional import.
  'packages/game_core/lib/src/commands/fnv_step_web.dart': {'dart:js_interop'},
};

const _platformLibraries = {
  'dart:ffi',
  'dart:html',
  'dart:indexed_db',
  'dart:io',
  'dart:isolate',
  'dart:js',
  'dart:js_interop',
  'dart:js_interop_unsafe',
  'dart:js_util',
  'dart:mirrors',
  'dart:svg',
  'dart:ui',
  'dart:ui_web',
  'dart:web_audio',
  'dart:web_gl',
};

/// The libraries a browser does not have.
const _nativeOnly = {'dart:ffi', 'dart:io', 'dart:isolate', 'dart:mirrors', 'dart:ui'};

/// The conditions of a conditional import that hold in the web build, and those that do not.
const _browserHas = {'dart.library.html', 'dart.library.js', 'dart.library.js_interop', 'dart.library.js_util'};
const _browserLacks = {'dart.library.ffi', 'dart.library.io', 'dart.library.isolate', 'dart.library.mirrors'};

/// What a browser may load for [directive]: the first alternative whose condition it meets, else the URI itself.
/// An alternative with a condition not listed above may or may not be taken, so it counts as well.
Iterable<String> _inBrowser(Directive directive) {
  final loaded = <String>[];
  for (final (condition, uri) in directive.alternatives) {
    if (_browserHas.contains(condition)) return [...loaded, uri];
    if (!_browserLacks.contains(condition)) loaded.add(uri);
  }
  return [...loaded, directive.uri];
}

/// The folders under `game_core/lib/src`. A new folder, or a file directly in `lib/src`, has no place in the layers
/// yet, so it is refused until it is given one here.
const engineFolders = {'agents', 'commands', 'models', 'providers', 'rules', 'scenario', 'services'};

/// The libraries directly in `lib/` of the game packages: each is a way into the package, so a new one is declared.
const publicLibraries = <String, Set<String>>{
  'game_world': {'game_world.dart', 'io.dart'},
  'game_core': {'game_core.dart'},
  'game_scenarios': {'game_scenarios.dart'},
};

/// The folders of [engineFolders] and those each of them must never import. `models`, `rules` and `commands` are the
/// game rules and import nothing from above; between themselves `models` stays clear of `commands`, the other
/// directions happen today. The scenario kit starts games and does not use the services.
const forbiddenImports = <String, Set<String>>{
  'models': {'agents', 'commands', 'providers', 'scenario', 'services'},
  'rules': {'agents', 'providers', 'scenario', 'services'},
  'commands': {'agents', 'providers', 'scenario', 'services'},
  'scenario': {'providers', 'services'},
};

/// The folders under `game_core/lib/src` that stay free of state management.
const withoutRiverpod = {'models', 'rules', 'commands', 'scenario'};

const _gamePackages = ['game_world', 'game_core', 'game_scenarios'];

/// No pure package knows Flutter: not in any Dart file and not in its `pubspec.yaml`.
List<String> flutterUses(Repo repo) {
  final found = <String>[];
  for (final name in packages.keys) {
    for (final file in repo.filesOf(name, codeFolders)) {
      for (final uri in file.uris) {
        if (uri == 'dart:ui' || uri == 'dart:ui_web' || uri.startsWith('package:flutter')) {
          found.add('${file.path} -> $uri');
        }
      }
    }
    final pubspec = repo.pubspecs[name];
    if (pubspec == null) continue;
    final path = '${packages[name]}/pubspec.yaml';
    if (pubspec.containsKey('flutter')) found.add('$path -> flutter section');
    for (final section in const ['dependencies', 'dev_dependencies', 'dependency_overrides']) {
      final entries = pubspec[section];
      if (entries is! Map) continue;
      for (final MapEntry(:key, :value) in entries.entries) {
        if ('$key'.startsWith('flutter') && '$key' != 'flutter_lints' || value is Map && value['sdk'] == 'flutter') {
          found.add('$path -> $section: $key');
        }
      }
    }
  }
  return found..sort();
}

/// Platform libraries only in the files of [platformFiles].
List<String> platformLibraryUses(Repo repo) => [
      for (final name in _gamePackages)
        for (final file in repo.filesOf(name))
          for (final uri in file.uris)
            if (_platformLibraries.contains(uri) && !(platformFiles[file.path]?.contains(uri) ?? false))
              '${file.path} -> $uri',
    ]..sort();

/// Entries of [platformFiles] that are no longer needed.
List<String> stalePlatformAllowances(Repo repo) => [
      for (final MapEntry(key: path, value: libraries) in platformFiles.entries)
        for (final library in libraries)
          if (!(repo.files[path]?.uris.contains(library) ?? false)) '$path -> $library',
    ]..sort();

/// The public entry `lib/<name>.dart` of each game package must not lead to a library the browser lacks: the web build
/// would compile (`dart:io` compiles) and fail only when the code runs.
List<String> nativeOnlyBehindBarrels(Repo repo) {
  final found = <String>{};
  for (final name in _gamePackages) {
    final barrel = '${packages[name]}/lib/$name.dart';
    if (!repo.files.containsKey(barrel)) {
      found.add('$barrel is missing');
      continue;
    }
    final seen = {barrel};
    final queue = [barrel];
    while (queue.isNotEmpty) {
      final file = repo.files[queue.removeLast()]!;
      for (final directive in file.directives) {
        for (final uri in _inBrowser(directive)) {
          if (_nativeOnly.contains(uri)) found.add('$barrel reaches ${file.path} -> $uri');
          final target = repo.resolve(file, uri);
          if (target != null && repo.files.containsKey(target) && seen.add(target)) queue.add(target);
        }
      }
    }
  }
  return found.toList()..sort();
}

/// `game_world` <- `game_core` <- `game_scenarios`, each may use those before it; the backend uses the engine.
/// Code in `lib/` stays in `lib/`.
List<String> wrongPackageDirection(Repo repo) {
  final found = <String>[];
  for (final name in packages.keys) {
    final allowed = mayUse[name]!;
    for (final file in repo.filesOf(name, const ['lib', 'bin'])) {
      for (final uri in file.uris) {
        final other = packageOf(uri);
        if (other != null) {
          if (other != name && packages.containsKey(other) && !allowed.contains(other)) {
            found.add('${file.path} -> $uri');
          }
          continue;
        }
        final target = repo.resolve(file, uri);
        final home = file.area == 'lib' ? '${packages[name]}/lib/' : '${packages[name]}/';
        if (target != null && !target.startsWith(home)) found.add('${file.path} -> $uri (leaves $home)');
      }
    }
    final dependencies = repo.pubspecs[name]?['dependencies'];
    if (dependencies is Map) {
      for (final other in dependencies.keys) {
        if (packages.containsKey(other) && !allowed.contains(other)) {
          found.add('${packages[name]}/pubspec.yaml -> dependencies: $other');
        }
      }
    }
  }
  return found..sort();
}

/// No import of an external package in the `lib/` of a game package beyond [externalPackages]. (The `pubspec.yaml`
/// is not checked: `game_core` still declares packages it does not import.)
List<String> newExternalImports(Repo repo) => [
      for (final MapEntry(key: name, value: allowed) in externalPackages.entries)
        for (final file in repo.filesOf(name))
          for (final uri in file.uris)
            if (packageOf(uri) case final other? when !packages.containsKey(other) && !allowed.contains(other))
              '${file.path} -> $uri',
    ]..sort();

/// Entries of [externalPackages] that nothing imports any more.
List<String> unusedExternalAllowances(Repo repo) => [
      for (final MapEntry(key: name, value: allowed) in externalPackages.entries)
        for (final other in allowed)
          if (!repo.filesOf(name).any((f) => f.uris.any((u) => packageOf(u) == other))) '$name -> $other',
    ]..sort();

/// From outside, a package is used through its public libraries, never through `src/`.
List<String> privateImportsAcrossPackages(Repo repo) => [
      for (final name in packages.keys)
        for (final file in repo.filesOf(name, const ['lib', 'bin']))
          for (final uri in file.uris)
            if (packageOf(uri) case final other?
                when other != name && packages.containsKey(other) && uri.startsWith('package:$other/src/'))
              '${file.path} -> $uri',
    ]..sort();

/// No Riverpod in the folders of [withoutRiverpod].
List<String> riverpodInEngineCore(Repo repo) => [
      for (final file in repo.filesOf('game_core'))
        if (file.underSrc.length > 1 && withoutRiverpod.contains(file.underSrc.first))
          for (final uri in file.uris)
            if (packageOf(uri)?.contains('riverpod') ?? false) '${file.path} -> $uri',
    ]..sort();

/// The engine and the world give the same result for the same input: no `DateTime.now`/`timestamp` and no `HashMap`
/// or `HashSet`, and below `services/` no `Timer`, `Future.delayed`, `Stream.periodic` or `.timeout()` (the turn
/// service pauses between the AI players so that the app can draw). Not covered: `Stopwatch`, used for measuring and
/// pacing, and an unseeded `Random()`: `models/game_rng.dart` sets up the game's randomness with some on purpose,
/// and `commands/game_recorder.dart` has one of its own.
List<String> nondeterminism(Repo repo) {
  final found = <String>{};
  for (final name in const ['game_world', 'game_core']) {
    for (final file in repo.filesOf(name)) {
      final t = file.tokens;
      final maySleep = file.underSrc.firstOrNull == 'services';
      String at(int i) => i < t.length ? t[i] : '';
      for (var i = 0; i < t.length; i++) {
        switch (t[i]) {
          case 'DateTime' when at(i + 1) == '.' && (at(i + 2) == 'now' || at(i + 2) == 'timestamp'):
            found.add('${file.path} -> DateTime.${at(i + 2)}');
          case 'HashMap' || 'HashSet':
            found.add('${file.path} -> ${t[i]}');
          case 'Timer' when !maySleep:
            found.add('${file.path} -> Timer');
          case 'timeout' when !maySleep && i > 0 && const {'.', '?.', '..', '?..'}.contains(t[i - 1]) && at(i + 1) == '(':
            found.add('${file.path} -> .timeout()');
          case 'Future' || 'Stream' when !maySleep:
            // `Future.delayed`, `Stream<T>.periodic`: step over the type arguments first.
            final member = t[i] == 'Future' ? 'delayed' : 'periodic';
            var j = i + 1;
            if (at(j) == '<') {
              var depth = 0;
              do {
                depth += '<'.allMatches(at(j)).length - '>'.allMatches(at(j)).length;
                j++;
              } while (depth > 0 && j < t.length);
            }
            if (at(j) == '.' && at(j + 1) == member) found.add('${file.path} -> ${t[i]}.$member');
        }
      }
    }
  }
  return found.toList()..sort();
}

/// Each scenario folder stands alone: it imports nothing else of `game_scenarios`. Only the catalog knows them all.
List<String> importsBetweenScenarios(Repo repo) {
  final found = <String>[];
  for (final file in repo.filesOf('game_scenarios')) {
    final src = file.underSrc;
    if (src.length < 2) continue;
    final own = '${packages['game_scenarios']}/lib/src/${src.first}/';
    for (final uri in file.uris) {
      final target = repo.resolve(file, uri);
      if (target != null && target.startsWith('${packages['game_scenarios']}/') && !target.startsWith(own)) {
        found.add('${file.path} -> $uri');
      }
    }
  }
  return found..sort();
}

/// The layers inside the engine, see [forbiddenImports].
List<String> upwardImports(Repo repo) {
  final found = <String>[];
  final src = '${packages['game_core']}/lib/src/';
  final barrel = '${packages['game_core']}/lib/game_core.dart';
  for (final file in repo.filesOf('game_core')) {
    if (file.underSrc.length < 2) continue;
    final forbidden = forbiddenImports[file.underSrc.first];
    if (forbidden == null) continue;
    for (final uri in file.uris) {
      final target = repo.resolve(file, uri);
      if (target == null) continue;
      // The barrel reaches every folder, the forbidden ones included.
      if (target == barrel || target.startsWith(src) && forbidden.contains(target.substring(src.length).split('/').first)) {
        found.add('${file.path} -> $uri');
      }
    }
  }
  return found..sort();
}

/// What would make the other rules pass without looking: a file the parser cannot read, a folder a rule names that
/// is not there any more, and code the rules do not know about (a new package, engine folder or public library).
List<String> blindSpots(Repo repo) => [
      for (final file in repo.files.values)
        if (file.syntaxErrors.isNotEmpty) '${file.path}: ${file.syntaxErrors.first}',
      for (final name in packages.keys)
        if (repo.filesOf(name).isEmpty) '${packages[name]}/lib holds no Dart file',
      for (final folder in repo.packageFolders)
        if (!packages.containsValue(folder)) '$folder is a package the rules do not know',
      for (final folder in engineFolders)
        if (!repo.filesOf('game_core').any((f) => f.underSrc.length > 1 && f.underSrc.first == folder))
          'packages/game_core/lib/src/$folder is named by the rules and does not exist',
      for (final file in repo.filesOf('game_core'))
        if (file.underSrc.isNotEmpty && (file.underSrc.length == 1 || !engineFolders.contains(file.underSrc.first)))
          '${file.path} is in no folder of engineFolders',
      for (final MapEntry(key: name, value: known) in publicLibraries.entries)
        for (final file in repo.filesOf(name))
          if (file.underSrc.isEmpty && !known.contains(file.path.substring('${packages[name]}/lib/'.length)))
            '${file.path} is not one of publicLibraries',
    ]..sort();
