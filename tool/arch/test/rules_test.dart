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

  test('dart:ui_web is Flutter too', () {
    expect(run(flutterUses, {'$_core/rules/a.dart': "import 'dart:ui_web';"}), hasLength(1));
  });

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
      'packages/game_ai/lib/game_ai.dart': '',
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

  test('in a conditional import the browser takes the first alternative it meets', () {
    Map<String, String> repo(String barrel) => {
          '$_world/game_world.dart': barrel,
          '$_world/src/native.dart': "import 'dart:io';",
          '$_world/src/web.dart': '',
          'packages/game_core/lib/game_core.dart': '',
          '$_scenarios/game_scenarios.dart': '',
          'packages/game_ai/lib/game_ai.dart': '',
        };
    // The web side replaces the native one: fine.
    expect(run(nativeOnlyBehindBarrels, repo("export 'src/native.dart' if (dart.library.js_interop) 'src/web.dart';")),
        isEmpty);
    // The native side is the alternative: fine.
    expect(run(nativeOnlyBehindBarrels, repo("export 'src/web.dart' if (dart.library.io) 'src/native.dart';")),
        isEmpty);
    // No alternative for the browser: it loads the default.
    expect(run(nativeOnlyBehindBarrels, repo("export 'src/native.dart' if (dart.library.io) 'src/web.dart';")),
        hasLength(1));
    // The browser side leads to dart:io.
    expect(run(nativeOnlyBehindBarrels, repo("export 'src/web.dart' if (dart.library.js_interop) 'src/native.dart';")),
        hasLength(1));
  });

  test('code the rules do not know: a package, an engine folder, a loose file, a public library', () {
    final found = run(blindSpots, {
      'packages/game_net/pubspec.yaml': 'name: game_net',
      'packages/game_net/lib/net.dart': '',
      '$_core/helpers/h.dart': '',
      '$_core/loose.dart': '',
      'packages/game_core/lib/agents.dart': '',
      '$_world/extra.dart': '',
      // Known: not reported.
      '$_core/rules/a.dart': '',
      '$_world/io.dart': '',
      'packages/game_core/lib/game_core.dart': '',
    });
    for (final what in [
      'packages/game_net is a package',
      'helpers/h.dart is in no folder',
      'loose.dart is in no folder',
      'lib/agents.dart is not one of publicLibraries',
      'lib/extra.dart is not one of publicLibraries',
    ]) {
      expect(found, contains(contains(what)));
    }
    expect(found.where((f) => f.contains('rules/a.dart') || f.contains('io.dart') || f.contains('lib/game_core.dart')),
        isEmpty);
  });

  test('a part of a library in a higher layer', () {
    expect(run(upwardImports, {'$_core/models/a.dart': "part of '../services/x.dart';"}), hasLength(1));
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

  test('the game rules use neither the services nor, the scenario kit, the services', () {
    expect(
        run(upwardImports, {
          '$_core/models/a.dart': "import '../services/s.dart';",
          '$_core/rules/b.dart': "import '../providers/x.dart';",
          '$_core/commands/c.dart': "import '../services/s.dart';",
          '$_core/scenario/d.dart': "import '../services/s.dart';",
          '$_core/rules/e.dart': "import '../commands/c.dart';",
        }),
        hasLength(4));
  });

  test('Riverpod below services', () {
    expect(run(riverpodInEngineCore, {'$_core/models/a.dart': "import 'package:riverpod/riverpod.dart';"}),
        hasLength(1));
    expect(run(riverpodInEngineCore, {'$_core/services/a.dart': "import 'package:riverpod/riverpod.dart';"}), isEmpty);
  });

  test('the services may pause, but not read the clock', () {
    const pause = 'Future<void> f() => Future<void>.delayed(Duration.zero);';
    expect(run(nondeterminism, {'$_core/services/a.dart': pause}), isEmpty);
    expect(run(nondeterminism, {'$_core/rules/a.dart': pause}), hasLength(1));
    expect(run(nondeterminism, {'$_core/services/a.dart': 'var a = DateTime.now();'}), hasLength(1));
  });

  test('wall clock, timers and unordered collections, but not in comments or strings', () {
    for (final code in [
      'var a = DateTime.now();',
      "var a = 'at \${DateTime.timestamp()}';",
      'void f() { Timer(Duration.zero, f); }',
      'var a = Future.delayed(Duration.zero);',
      'var a = Future<List<int>>.delayed(Duration.zero);',
      'var a = Stream<int>.periodic(Duration.zero);',
      'var a = Future.value(1).timeout(Duration.zero);',
      'void f(Future<int>? a) { a?.timeout(Duration.zero); }',
      'var a = HashMap<int, int>();',
      'HashSet<int>? a;',
    ]) {
      expect(run(nondeterminism, {'$_core/rules/a.dart': code}), hasLength(1), reason: code);
    }
    const clean = "// DateTime.now() and a Timer\n/* HashMap */\nconst a = 'DateTime.now() HashSet';\n"
        'Future<int> f() => Future.value(1);\nvar d = DateTime(2000);\nint timeout(int a) => timeout(a);';
    expect(run(nondeterminism, {'$_core/rules/a.dart': clean}), isEmpty);
  });

  const ai = 'packages/game_ai/lib/src';
  const support = "import 'package:game_core/ai_support.dart';";

  test('a computer player file that imports a higher layer or a public library of the package', () {
    expect(run(aiLayerViolations, {
      '$ai/perception/ai_view.dart': "import '../dials/ai_profile.dart';",
      '$ai/dials/ai_profile.dart': '',
    }), isEmpty);
    expect(run(aiLayerViolations, {
      '$ai/perception/ai_view.dart': "import '../planning/ai_plan.dart';",
      '$ai/planning/ai_plan.dart': '',
    }), ['perception/ai_view -> planning/ai_plan']);
    expect(run(aiLayerViolations, {
      '$ai/perception/ai_view.dart': "import '../../internals.dart';",
      'packages/game_ai/lib/internals.dart': '',
    }), ['$ai/perception/ai_view.dart -> ../../internals.dart']);
  });

  test('a loose file and an unknown folder in the computer players', () {
    final found = run(blindSpots, {'$ai/loose.dart': '', '$ai/helpers/h.dart': '', '$ai/dials/a.dart': ''});
    expect(found, contains(contains('loose.dart is in no folder of aiLayers')));
    expect(found, contains(contains('helpers/h.dart is in no folder of aiLayers')));
    expect(found.where((f) => f.contains('dials/a.dart')), isEmpty);
  });

  test('a new import between the topics of modules/, and a module in orders/', () {
    List<String> news(Map<String, String> sources) =>
        run(aiTopicViolations, sources).where((l) => !l.startsWith('aiTopicImports names')).toList();
    final sources = {
      '$ai/modules/army/a.dart': "import '../safety/event_response.dart';\nimport 'b.dart';",
      '$ai/modules/army/b.dart': '',
      '$ai/modules/expansion/hunt_module.dart': "import '../army/military_module.dart';",
      '$ai/modules/army/military_module.dart': '',
      '$ai/modules/safety/event_response.dart': '',
      '$ai/orders/o.dart': '',
    };
    expect(news(sources), ['army/a -> safety/event_response']);
    expect(news({...sources, '$ai/orders/o.dart': "import '../modules/army/b.dart';"}),
        ['army/a -> safety/event_response', 'orders/o -> modules/army/b']);
    // The base right in modules/ is taken up by every topic and takes up none itself.
    final base = {...sources, '$ai/modules/ai_module.dart': '', '$ai/modules/army/b.dart': "import '../ai_module.dart';"};
    expect(news(base), ['army/a -> safety/event_response']);
    expect(news({...base, '$ai/modules/ai_module.dart': "import 'army/b.dart';"}), contains('ai_module -> army/b'));
    expect(run(aiTopicViolations, {}),
        contains(contains('aiTopicImports names expansion/hunt_module -> army/military_module')));
  });

  test('a computer player file that reaches into the engine past ai_support.dart, or takes Riverpod', () {
    final sources = {'$ai/agents/a.dart': support, '$ai/learning/env.dart': "import 'package:game_core/game_core.dart';"};
    expect(run(aiEngineImports, sources), isEmpty);
    for (final line in [
      "import 'package:game_core/game_core.dart';",
      "import 'package:game_core/src/rules/r.dart';",
      "import 'package:riverpod/riverpod.dart';",
    ]) {
      expect(run(aiEngineImports, {...sources, '$ai/agents/a.dart': line}), hasLength(1), reason: line);
    }
  });

  test('a computer player that moves past the session', () {
    List<String> news(String source) => run(aiOwnMoves, {'$ai/agents/a.dart': source})
        .where((l) => !l.startsWith('aiStateWriters names'))
        .toList();
    expect(news('void f(S s) { if (s.real == s.state) return; final state = s.state; }'), isEmpty);
    for (final code in [
      'var a = executeCommand(s, c);',
      'var a = executeMovesAlike(a, b, c, d);',
      'void f(S s, G g) { s.real = g; }',
      'void f(S s, G g) { s.state = g; }',
      'void f(N n, G g) { n.updateState(g); }',
    ]) {
      expect(news(code), hasLength(1), reason: code);
    }
    expect(run(aiOwnMoves, {}), contains(contains('upgrade_batch.dart, which writes nothing')));
  });

  test('a screen, the backend API and a service that import the computer players', () {
    const import = "import 'package:game_ai/game_ai.dart';";
    final found = run(computerPlayerImports, {
      'flutter_app/lib/main.dart': import,
      'flutter_app/lib/ui3d/a.dart': import,
      'flutter_app/lib/services/b.dart': "export 'package:game_ai/game_ai.dart' show CentralAi;",
      'backend_service/lib/api.dart': import,
      'backend_service/bin/server.dart': import,
    });
    expect(found.where((l) => !l.startsWith('appUsersOfAi names')), hasLength(3));
  });

  test('a program that imports the test library', () {
    const import = "import 'package:game_core/testing/air.dart';";
    final found = run(testLibraryImports, {
      'packages/game_core/lib/testing/air.dart': 'const a = 1;',
      'packages/game_core/test/a_test.dart': import,
      'packages/game_core/tool/t.dart': import,
      'packages/game_ai/test/support/s.dart': import,
      'packages/game_core/lib/src/rules/r.dart': "import '../../testing/air.dart';",
      'packages/game_ai/lib/src/dials/d.dart': import,
      'flutter_app/lib/main.dart': import,
    });
    expect(found, hasLength(3));
  });

  test('a service of the app that imports a screen', () {
    final found = run(serviceImportsOfScreens, {
      'flutter_app/lib/services/a.dart': "import '../screens/s.dart';",
      'flutter_app/lib/providers/b.dart': "import 'package:flutter_city_frontend/widgets/w.dart';",
      'flutter_app/lib/services/c.dart': "import '../l10n/l.dart';",
      'flutter_app/lib/screens/s.dart': "import '../widgets/w.dart';",
    });
    expect(found.where((l) => !l.startsWith('serviceScreenImports names')), hasLength(2));
  });

  test('two computer player files that import each other', () {
    final sources = {'$ai/analysis/a.dart': "import 'b.dart';", '$ai/analysis/b.dart': ''};
    expect(run(aiImportCycles, sources), isEmpty);
    expect(run(aiImportCycles, {...sources, '$ai/analysis/b.dart': "import 'a.dart';"}), ['analysis/a <-> analysis/b']);
  });

  test('a static variable of the computer players that is not named', () {
    List<String> news(String source) => run(aiStaticStateViolations, {'$ai/modules/army/new_module.dart': source})
        .where((line) => !line.startsWith('aiStaticState names'))
        .toList();
    expect(news('class A { static final Map<int, int> kept = {}; static const n = 1; int own = 0; }'), isEmpty);
    expect(news('class A { static int count = 0; }'), ['$ai/modules/army/new_module.dart -> A.count']);
    expect(news('mixin M { static int? last; } enum E { x; static var y = 0; } extension X on int { static late String z; }'),
        hasLength(3));
    expect(news('int runs = 0;\nfinal ok = <int>[];'), ['$ai/modules/army/new_module.dart -> runs']);
    expect(run(aiStaticStateViolations, {}),
        contains('aiStaticState names session/ai_timing AiTiming.measure, which does not exist'));
  });
}
