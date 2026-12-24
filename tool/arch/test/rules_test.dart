/// Each rule finds what it forbids: without this, a broken scanner would pass the whole repository.
library;

import 'package:arch_checks/repo.dart';
import 'package:arch_checks/rules.dart';
import 'package:test/test.dart';

const _core = 'packages/game_core/lib/src';
const _world = 'packages/game_world/lib';
const _scenarios = 'packages/game_scenarios/lib';

void main() {
  List<String> run(List<String> Function(Repo) rule, Map<String, String> sources) => rule(Repo.of(sources));

  test('Flutter in code, in a test folder and in a pubspec', () {
    expect(
        run(flutterUses, {
          '$_core/rules/a.dart': "import 'dart:ui';",
          'packages/game_core/test/b_test.dart': "import 'package:flutter_test/flutter_test.dart';",
          'packages/game_world/pubspec.yaml': 'name: game_world\ndependencies:\n  flutter:\n    sdk: flutter\n',
        }),
        hasLength(3));
  });

  test('a platform library outside the named files, and in the alternative of a conditional import', () {
    expect(run(platformLibraryUses, {'$_core/rules/a.dart': "import 'dart:io';"}), hasLength(1));
    expect(run(platformLibraryUses, {'$_core/rules/a.dart': "import 'a.dart' if (dart.library.io) 'dart:ffi';"}),
        hasLength(1));
    expect(run(platformLibraryUses, {'$_world/src/world/file_map_loader.dart': "import 'dart:io';"}), isEmpty);
    expect(run(platformLibraryUses, {'$_world/src/world/file_map_loader.dart': "import 'dart:ffi';"}), hasLength(1));
  });

  test('a barrel that leads to dart:io, also through other files', () {
    final sources = {
      '$_world/game_world.dart': "export 'src/a.dart';",
      '$_world/src/a.dart': "import 'b.dart';",
      '$_world/src/b.dart': "import 'dart:io';",
      '$_core/game_rng.dart': '',
      'packages/game_core/lib/game_core.dart': "export 'package:game_world/game_world.dart';",
      '$_scenarios/game_scenarios.dart': '',
    };
    expect(run(nativeOnlyBehindBarrels, sources),
        everyElement(contains('packages/game_world/lib/src/b.dart -> dart:io')));
    expect(run(nativeOnlyBehindBarrels, sources), hasLength(2));
    // The io side of a conditional import is not taken in a browser.
    expect(
        run(nativeOnlyBehindBarrels, {
          ...sources,
          '$_world/src/b.dart': "import 'web.dart' if (dart.library.io) 'io.dart';",
          '$_world/src/web.dart': '',
          '$_world/src/io.dart': "import 'dart:io';",
        }),
        isEmpty);
  });

  test('a package that uses a higher one, by name, by path or in the pubspec', () {
    expect(
        run(wrongPackageDirection, {
          '$_world/src/a.dart': "import 'package:game_core/game_core.dart';",
          '$_world/src/b.dart': "import '../../../game_core/lib/game_core.dart';",
          'packages/game_world/pubspec.yaml': 'dependencies:\n  game_core:\n    path: ../game_core\n',
        }),
        hasLength(3));
    expect(run(wrongPackageDirection, {'$_core/rules/a.dart': "import 'package:game_world/game_world.dart';"}),
        isEmpty);
    expect(run(wrongPackageDirection, {'$_core/rules/a.dart': "import '../../../test/helper.dart';"}), hasLength(1));
  });

  test('a new external dependency', () {
    expect(run(newExternalImports, {'$_core/rules/a.dart': "import 'package:http/http.dart';"}), hasLength(1));
    expect(run(newExternalImports, {'$_core/rules/a.dart': "import 'package:equatable/equatable.dart';"}), isEmpty);
    expect(run(newExternalImports, {'$_world/a.dart': "import 'package:equatable/equatable.dart';"}), hasLength(1));
  });

  test('src/ of another package', () {
    expect(run(privateImportsAcrossPackages, {'$_core/rules/a.dart': "import 'package:game_world/src/a.dart';"}),
        hasLength(1));
    expect(run(privateImportsAcrossPackages, {'$_core/rules/a.dart': "import 'package:game_core/src/a.dart';"}),
        isEmpty);
  });

  test('one scenario that imports another, or the catalog', () {
    final found = run(importsBetweenScenarios, {
      '$_scenarios/src/a/a.dart': "import '../b/b.dart';\nimport '../scenario_catalog.dart';\nimport 'own.dart';",
      '$_scenarios/src/scenario_catalog.dart': "import 'a/a.dart';",
    });
    expect(found, hasLength(2));
  });

  test('upward imports, by path, by package URI and through the barrel', () {
    expect(
        run(upwardImports, {
          '$_core/models/a.dart': "import '../commands/c.dart';",
          '$_core/rules/b.dart': "import 'package:game_core/src/scenario/kit.dart';",
          '$_core/commands/c.dart': "import 'package:game_core/game_core.dart';",
          '$_core/services/d.dart': "import '../commands/c.dart';",
        }),
        hasLength(3));
  });

  test('Riverpod below services', () {
    expect(run(riverpodInEngineCore, {'$_core/models/a.dart': "import 'package:riverpod/riverpod.dart';"}),
        hasLength(1));
    expect(run(riverpodInEngineCore, {'$_core/services/a.dart': "import 'package:riverpod/riverpod.dart';"}), isEmpty);
  });

  test('the services may pause, but not read the clock', () {
    const pause = 'Future<void> f() => Future<void>.delayed(Duration.zero);';
    expect(run(nondeterminism, {'$_core/services/a.dart': pause}), isEmpty);
    expect(run(nondeterminism, {'$_core/agents/a.dart': pause}), hasLength(1));
    expect(run(nondeterminism, {'$_core/services/a.dart': 'var a = DateTime.now();'}), hasLength(1));
  });

  test('wall clock, timers and unordered collections, but not in comments or strings', () {
    for (final code in [
      'var a = DateTime.now();',
      "var a = 'at \${DateTime.timestamp()}';",
      'void f() { Timer(Duration.zero, f); }',
      'var a = Future.delayed(Duration.zero);',
      'var a = Future<List<int>>.delayed(Duration.zero);',
      'var a = HashMap<int, int>();',
      'HashSet<int>? a;',
    ]) {
      expect(run(nondeterminism, {'$_core/rules/a.dart': code}), hasLength(1), reason: code);
    }
    const clean = "// DateTime.now() and a Timer\n/* HashMap */\nconst a = 'DateTime.now() HashSet';\n"
        'Future<int> f() => Future.value(1);\nvar d = DateTime(2000);';
    expect(run(nondeterminism, {'$_core/rules/a.dart': clean}), isEmpty);
  });
}
