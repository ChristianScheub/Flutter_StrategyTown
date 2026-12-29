/// The architecture rules. Each one takes the repository and gives back its violations, one line each; an empty list
/// means the rule holds. The tables at the top are the architecture: changing one is a design decision.
library;

import 'repo.dart';

/// The internal packages each package may use in `lib/` and `bin/`.
const mayUse = <String, Set<String>>{
  'game_world': {},
  'game_core': {'game_world'},
  'game_scenarios': {'game_core', 'game_world'},
  'game_ai': {'game_core'},
  'backend_service': {'game_core', 'game_ai'},
};

/// The external packages the `lib/` of a package may import. The backend is a server and not restricted.
const externalPackages = <String, Set<String>>{
  'game_world': {},
  'game_core': {'equatable', 'riverpod'},
  'game_scenarios': {},
  'game_ai': {'equatable', 'riverpod'},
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
const engineFolders = {'commands', 'models', 'ports', 'providers', 'rules', 'scenario', 'services'};

/// The libraries directly in `lib/` of the game packages: each is a way into the package, so a new one is declared.
const publicLibraries = <String, Set<String>>{
  'game_world': {'game_world.dart', 'io.dart'},
  'game_core': {'game_core.dart', 'ai_support.dart'},
  'game_scenarios': {'game_scenarios.dart'},
  'game_ai': {'game_ai.dart', 'internals.dart'},
};

/// The folders of [engineFolders] and those each of them must never import. `models`, `rules` and `commands` are the
/// game rules and import nothing from above; between themselves `models` stays clear of `commands`, the other
/// directions happen today. The scenario kit starts games and does not use the services.
const forbiddenImports = <String, Set<String>>{
  'models': {'commands', 'providers', 'scenario', 'services'},
  'rules': {'providers', 'scenario', 'services'},
  'commands': {'providers', 'scenario', 'services'},
  'ports': {'providers', 'scenario', 'services'},
  'scenario': {'providers', 'services'},
};

/// The folders under `game_core/lib/src` that stay free of state management.
const withoutRiverpod = {'models', 'rules', 'commands', 'ports', 'scenario'};

const _gamePackages = ['game_world', 'game_core', 'game_scenarios', 'game_ai'];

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
  for (final name in const ['game_world', 'game_core', 'game_ai']) {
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
      for (final file in [...repo.files.values, ...repo.appFiles.values])
        if (file.syntaxErrors.isNotEmpty) '${file.path}: ${file.syntaxErrors.first}',
      for (final name in packages.keys)
        if (repo.filesOf(name).isEmpty) '${packages[name]}/lib holds no Dart file',
      if (repo.appFiles.isEmpty) '$appLib holds no Dart file',
      for (final folder in repo.packageFolders)
        if (!packages.containsValue(folder)) '$folder is a package the rules do not know',
      for (final folder in engineFolders)
        if (!repo.filesOf('game_core').any((f) => f.underSrc.length > 1 && f.underSrc.first == folder))
          'packages/game_core/lib/src/$folder is named by the rules and does not exist',
      for (final file in repo.filesOf('game_core'))
        if (file.underSrc.isNotEmpty && (file.underSrc.length == 1 || !engineFolders.contains(file.underSrc.first)))
          '${file.path} is in no folder of engineFolders',
      for (final file in repo.filesOf('game_ai'))
        if (file.underSrc.isNotEmpty && (file.underSrc.length == 1 || !aiLayers.contains(file.underSrc.first)))
          '${file.path} is in no folder of aiLayers',
      for (final layer in aiLayers)
        if (!repo.filesOf('game_ai').any((f) => f.underSrc.length > 1 && f.underSrc.first == layer))
          'packages/game_ai/lib/src/$layer is named by the rules and does not exist',
      for (final MapEntry(key: name, value: known) in publicLibraries.entries)
        for (final file in repo.filesOf(name))
          if (file.underSrc.isEmpty &&
              !file.path.startsWith(_testLibrary) &&
              !known.contains(file.path.substring('${packages[name]}/lib/'.length)))
            '${file.path} is not one of publicLibraries',
    ]..sort();

/// The layers inside the computer players, from the bottom up: each folder of `game_ai/lib/src` is one, and one kind
/// of building block (concept of the central AI, 11.1). A file imports its own folder and those before it.
const aiLayers = [
  'dials',
  'perception',
  'analysis',
  'memory',
  'planning',
  'session',
  'actions',
  'modules',
  'orders',
  'agents',
  'learning',
];

/// The imports from one topic of `modules/` into another: "importing file -> imported file", without `.dart`. **This
/// list can only shrink**: what two topics share moves down, or the step that calls both hands it over.
const aiTopicImports = <String>{
  'expansion/hunt_module -> army/military_module',
};

const _aiSrc = 'packages/game_ai/lib/src/';

/// Every file of the computer players with the files of them it imports.
Map<String, Set<String>> _aiGraph(Repo repo) {
  final files = {
    for (final file in repo.filesOf('game_ai'))
      if (file.path.startsWith(_aiSrc)) file.path: file,
  };
  return {
    for (final MapEntry(key: path, value: file) in files.entries)
      path: {
        for (final uri in file.uris)
          if (repo.resolve(file, uri) case final target? when files.containsKey(target)) target,
      },
  };
}

String _aiName(String path) => path.substring(_aiSrc.length, path.length - '.dart'.length);

/// Upward imports between the folders of the computer players (see [aiLayers]), and imports of one of their two public
/// libraries from inside, which would reach every layer.
List<String> aiLayerViolations(Repo repo) {
  final found = <String>[];
  final graph = _aiGraph(repo);
  for (final MapEntry(key: path, value: targets) in graph.entries) {
    final own = aiLayers.indexOf(_aiName(path).split('/').first);
    for (final target in targets) {
      final other = aiLayers.indexOf(_aiName(target).split('/').first);
      if (other > own) found.add('${_aiName(path)} -> ${_aiName(target)}');
    }
  }
  for (final file in repo.filesOf('game_ai')) {
    if (file.underSrc.isEmpty) continue;
    for (final uri in file.uris) {
      final target = repo.resolve(file, uri);
      if (target != null && target.startsWith('${packages['game_ai']}/lib/') && !target.startsWith(_aiSrc)) {
        found.add('${file.path} -> $uri');
      }
    }
  }
  return found..sort();
}

/// Imports between the topics of `modules/` that [aiTopicImports] does not name, names without an import, and an
/// import of a module from `orders/`: an order is carried out with the acts of `actions/`. A file right in `modules/`
/// is no topic but the base of all of them.
List<String> aiTopicViolations(Repo repo) {
  final found = <String>[];
  final used = <String>{};
  for (final MapEntry(key: path, value: targets) in _aiGraph(repo).entries) {
    final from = _aiName(path).split('/');
    for (final target in targets) {
      final to = _aiName(target).split('/');
      if (to.first != 'modules') continue;
      if (from.first == 'orders') found.add('${_aiName(path)} -> ${_aiName(target)}');
      if (from.first != 'modules' || from[1] == to[1]) continue;
      // A file right in modules/ is what every topic builds on: it is taken up freely and takes up no topic itself.
      if (to.length == 2) continue;
      final line = '${from.skip(1).join('/')} -> ${to.skip(1).join('/')}';
      if (!used.add(line) || !aiTopicImports.contains(line)) found.add(line);
    }
  }
  for (final line in aiTopicImports) {
    if (!used.contains(line)) found.add('aiTopicImports names $line, which is not there: remove the line');
  }
  return found..sort();
}

/// Import cycles inside the computer players: each line is one group of files that reach each other.
List<String> aiImportCycles(Repo repo) {
  final graph = _aiGraph(repo);
  final index = <String, int>{}, low = <String, int>{};
  final stack = <String>[];
  final found = <String>[];
  void visit(String v) {
    index[v] = low[v] = index.length;
    stack.add(v);
    for (final w in graph[v] ?? const <String>{}) {
      if (!index.containsKey(w)) {
        visit(w);
        if (low[w]! < low[v]!) low[v] = low[w]!;
      } else if (stack.contains(w) && index[w]! < low[v]!) {
        low[v] = index[w]!;
      }
    }
    if (low[v] == index[v]) {
      final group = stack.sublist(stack.indexOf(v));
      stack.removeRange(stack.indexOf(v), stack.length);
      if (group.length > 1) found.add((group.map(_aiName).toList()..sort()).join(' <-> '));
    }
  }

  for (final v in graph.keys.toList()..sort()) {
    if (!index.containsKey(v)) visit(v);
  }
  return found..sort();
}

/// Of the engine, the computer players import `ai_support.dart` only, which hands on no service, and they know no
/// state management. The training of the network (`learning/`) is the exception: it starts games through the services.
List<String> aiEngineImports(Repo repo) {
  final found = <String>[];
  final lib = '${packages['game_core']}/lib/';
  for (final file in repo.filesOf('game_ai')) {
    if (file.underSrc.firstOrNull == 'learning') continue;
    for (final uri in file.uris) {
      final target = repo.resolve(file, uri);
      if (target != null && target.startsWith(lib) && target != '${lib}ai_support.dart' ||
          (packageOf(uri)?.contains('riverpod') ?? false)) {
        found.add('${file.path} -> $uri');
      }
    }
  }
  return found..sort();
}

/// The session of the engine is the only way of a computer player into the game: it runs no command itself and sets no
/// state.
const aiStateWriters = {
  // Pays for and raises several buildings at once, past the command, for speed: until it is a rule of the engine.
  'packages/game_ai/lib/src/actions/upgrade_batch.dart',
};

List<String> aiOwnMoves(Repo repo) {
  final found = <String>{};
  final used = <String>{};
  for (final file in repo.filesOf('game_ai')) {
    if (file.underSrc.firstOrNull == 'learning') continue;
    final t = file.tokens;
    for (var i = 0; i < t.length; i++) {
      final what = switch (t[i]) {
        'executeCommand' || 'executeMovesAlike' || 'updateState' => t[i],
        '.' when i + 2 < t.length && (t[i + 1] == 'state' || t[i + 1] == 'real') && t[i + 2] == '=' => '.${t[i + 1]} =',
        _ => null,
      };
      if (what == null) continue;
      if (aiStateWriters.contains(file.path)) {
        used.add(file.path);
      } else {
        found.add('${file.path} -> $what');
      }
    }
  }
  for (final path in aiStateWriters) {
    if (!used.contains(path)) found.add('aiStateWriters names $path, which writes nothing: remove the line');
  }
  return found.toList()..sort();
}

/// The files of the app that may import the computer players: the two places the program starts, the two autopilots
/// that think, and the one door of the screens.
const appUsersOfAi = {
  '$appLib/main.dart',
  '$appLib/main_3d.dart',
  '$appLib/services/autopilot/combat_runner.dart',
  '$appLib/services/autopilot/settler_runner.dart',
  '$appLib/services/computer_players.dart',
};

/// Nobody else in the app imports the computer players, and in the backend only `bin/`.
List<String> computerPlayerImports(Repo repo) {
  final found = <String>[];
  final used = <String>{};
  for (final file in [...repo.appFiles.values, ...repo.filesOf('backend_service')]) {
    for (final uri in file.uris) {
      if (packageOf(uri) != 'game_ai') continue;
      if (appUsersOfAi.contains(file.path)) {
        used.add(file.path);
      } else {
        found.add('${file.path} -> $uri');
      }
    }
  }
  for (final path in appUsersOfAi) {
    if (!used.contains(path)) found.add('appUsersOfAi names $path, which does not import game_ai: remove the line');
  }
  return found..sort();
}

/// The test library of the engine: each file in it is a world or a set of helpers of its own, since their names repeat.
final _testLibrary = '${packages['game_core']}/lib/testing/';

/// The test library is for tests and tools: no program imports it.
List<String> testLibraryImports(Repo repo) {
  return [
    for (final file in [
      for (final name in packages.keys) ...repo.filesOf(name, const ['lib', 'bin', 'hook']),
      ...repo.appFiles.values,
    ])
      for (final uri in file.uris)
        if (!file.path.startsWith(_testLibrary) && (repo.resolve(file, uri)?.startsWith(_testLibrary) ?? false))
          '${file.path} -> $uri',
  ]..sort();
}

/// The imports of a screen part by a service of the app that are there today. **This list can only shrink.**
const serviceScreenImports = <String>{
  'providers/scenario_providers.dart -> ui3d/hud/faction_view.dart',
  'services/autopilot/architect_runner.dart -> ui3d/render/scene_painter.dart',
  'services/autopilot/research_planner.dart -> ui3d/hud/era_gift.dart',
  'services/autopilot/research_planner.dart -> ui3d/hud/era_view.dart',
  'services/autopilot/research_planner.dart -> ui3d/hud/mastery_panel.dart',
  'services/blueprint/blueprint_rules.dart -> ui3d/plan/wall_plan.dart',
  'services/game/game_state_notifier.dart -> widgets/map_controller.dart',
  'services/save_game_service.dart -> widgets/explored_area.dart',
};

const _screenParts = {'screens', 'ui3d', 'ui_scene', 'widgets'};

/// The services and providers of the app import no screen.
List<String> serviceImportsOfScreens(Repo repo) {
  final found = <String>[];
  final used = <String>{};
  for (final file in repo.appFiles.values) {
    final parts = file.path.substring(appLib.length + 1).split('/');
    if (parts.first != 'services' && parts.first != 'providers') continue;
    for (final uri in file.uris) {
      final target = uri.startsWith('package:flutter_city_frontend/')
          ? '$appLib/${uri.substring('package:flutter_city_frontend/'.length)}'
          : repo.resolve(file, uri);
      if (target == null || !target.startsWith('$appLib/')) continue;
      if (!_screenParts.contains(target.substring(appLib.length + 1).split('/').first)) continue;
      final line = '${file.path.substring(appLib.length + 1)} -> ${target.substring(appLib.length + 1)}';
      if (serviceScreenImports.contains(line)) {
        used.add(line);
      } else {
        found.add(line);
      }
    }
  }
  for (final line in serviceScreenImports) {
    if (!used.contains(line)) found.add('serviceScreenImports names $line, which is not there: remove the line');
  }
  return found..sort();
}

/// The static variables of the computer players that can be assigned again. A new one is refused until it is named
/// here, because what outlives a turn can make the same game come out differently (concept of the central AI, 11.4).
const aiStaticState = <String, Set<String>>{
  // Kept answers and tables keyed by what they were made from, and work areas reused from one search to the next.
  'perception/ai_view': {
    'AiView._lastOpponents', 'AiView._ownersSlot', 'AiView._partsSlot', 'AiView._groupedCities', 'AiView._cityGroups',
    'AiView._breachGen', 'AiView._nearestOwnList', 'AiView._nearestOwnMap',
  },
  'modules/sea_air/air_module': {'AirModule._airfieldsList', 'AirModule._airfieldsMap'},
  'perception/grid/cell_index': {'CellIndex._cxs', 'CellIndex._cys'},
  'modules/army/front_builder': {'FrontBuilder._detours'},
  'modules/expansion/hunt_module': {'HuntModule._landCell', 'HuntModule._landRuns', 'HuntModule._landsNext'},
  'planning/idle_army': {'_Tiles._runs'},
  'perception/land/land_field': {
    'LandField._reachCell', 'LandField._reachSeedsX', 'LandField._reachSeedsY', 'LandField._reachRuns',
    'LandField._reachSeeds', 'LandField._reachFound', 'LandField._cell', 'LandField._steps', 'LandField._runs',
  },
  'modules/army/military_module': {
    'MilitaryModule._nearBuf', 'MilitaryModule._fieldsTurn', 'MilitaryModule._fieldsMap', 'MilitaryModule._searched',
    'MilitaryModule._searchedBefore', 'MilitaryModule._searchedSince', 'MilitaryModule._searchMap',
    'MilitaryModule._searchBuildings', 'MilitaryModule._searchDams', '_UnitGrid._found',
  },
  'analysis/tactics': {'Tactics._hitBuf'},
  // Set by a tool or a trainer, empty or off in play.
  'session/ai_timing': {'AiTiming.measure'},
  'agents/network/neural_agent': {'neuralOverride'},
  'dials/ai_profile': {'AiExperiment.maxExtraRecruits'},
  'planning/purchase_guard': {'PurchaseGuard.onTrainingReserved'},
  'agents/central_players': {'CentralPlayers.verbose'},
};

/// Static variables of the computer players that [aiStaticState] does not name, and names without a variable.
List<String> aiStaticStateViolations(Repo repo) {
  final found = <String>[];
  final present = <String>{};
  for (final file in repo.filesOf('game_ai')) {
    if (!file.path.startsWith(_aiSrc)) continue;
    final name = _aiName(file.path);
    final allowed = aiStaticState[name] ?? const <String>{};
    for (final field in file.mutableStatics) {
      present.add('$name $field');
      if (!allowed.contains(field)) found.add('${file.path} -> $field');
    }
  }
  for (final MapEntry(key: name, value: fields) in aiStaticState.entries) {
    for (final field in fields) {
      if (!present.contains('$name $field')) found.add('aiStaticState names $name $field, which does not exist');
    }
  }
  return found..sort();
}
