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
    expect(run(upwardImports, {'$_core/models/a.dart': "part of '../agents/x.dart';"}), hasLength(1));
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

  test('the game rules use neither the computer players nor the services, the scenario kit not the services', () {
    expect(
        run(upwardImports, {
          '$_core/models/a.dart': "import '../services/s.dart';",
          '$_core/rules/b.dart': "import '../agents/x.dart';",
          '$_core/commands/c.dart': "import '../services/s.dart';",
          '$_core/scenario/d.dart': "import '../services/s.dart';",
          '$_core/rules/e.dart': "import '../commands/c.dart';",
          '$_core/commands/f.dart': "import '../ports/p.dart';",
          '$_core/ports/g.dart': "import '../commands/c.dart';",
        }),
        hasLength(5));
  });

  test('the computer players are imported by the barrels only', () {
    expect(
        run(computerPlayerImports, {
          '$_core/services/services.dart': "export '../agents/a.dart';",
          '$_core/services/game/b.dart': "import '../../agents/a.dart';",
          '$_core/rules/c.dart': "import 'package:game_core/src/agents/a.dart';",
          '$_core/agents/d.dart': "import 'a.dart';",
        }),
        hasLength(2));
  });

  test('a computer player file that reaches into the engine past ai_support.dart', () {
    final sources = {
      '$_core/agents/neural/episode.dart': "import '../../services/s.dart';",
      '$_core/agents/neural/features.dart': '',
      '$_core/agents/neural/game_env.dart': '',
      '$_core/agents/notifier_dials.dart': '',
      '$_core/agents/a.dart': "import 'package:game_core/ai_support.dart';\nimport 'b.dart';",
      '$_core/agents/b.dart': '',
    };
    expect(run(aiEngineImports, sources), isEmpty);
    expect(run(aiEngineImports, {...sources, '$_core/agents/b.dart': "import '../rules/r.dart';"}), hasLength(1));
    expect(run(aiEngineImports, {...sources, '$_core/agents/b.dart': "import 'package:game_core/game_core.dart';"}),
        hasLength(1));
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

  const ai = '$_core/agents';

  /// Every file of the tables, empty, so that only the case under test is reported.
  Map<String, String> aiFiles([Map<String, String> changed = const {}]) => {
        for (final names in aiLayers.values)
          for (final name in names) '$ai/$name.dart': '',
        ...changed,
      };

  test('a computer player file that imports a higher layer, the barrel, or has no layer', () {
    expect(run(aiLayerViolations, aiFiles()), isEmpty);
    expect(run(aiLayerViolations, aiFiles({'$ai/rule_based/ai_view.dart': "import 'ai_plan.dart';"})),
        ['$ai/rule_based/ai_view.dart (picture) -> rule_based/ai_plan (mind)']);
    expect(run(aiLayerViolations, aiFiles({'$ai/rule_based/ai_plan.dart': "import 'ai_view.dart';"})), isEmpty);
    expect(run(aiLayerViolations, aiFiles({'$ai/rule_based/ai_view.dart': "import '../agents.dart';", '$ai/agents.dart': ''})),
        ['$ai/rule_based/ai_view.dart -> agents.dart']);
    expect(run(aiLayerViolations, aiFiles({'$ai/rule_based/new_module.dart': ''})),
        ['$ai/rule_based/new_module.dart has no layer in aiLayers']);
    expect(run(aiLayerViolations, aiFiles()..remove('$ai/agent_session.dart')),
        ['aiLayers names agent_session, which does not exist']);
  });

  test('orders and empire do not import each other', () {
    expect(
        run(aiLayerViolations,
            aiFiles({'$ai/scripted/scripted_agents.dart': "import '../rule_based/economy_module.dart';"})),
        hasLength(1));
  });

  test('two computer player files that import each other', () {
    expect(run(aiImportCycles, aiFiles({'$ai/rule_based/tactics.dart': "import 'military_module.dart';"})), isEmpty);
    expect(
        run(aiImportCycles, aiFiles({
          '$ai/rule_based/tactics.dart': "import 'military_module.dart';",
          '$ai/rule_based/military_module.dart': "import 'tactics.dart';",
        })),
        ['rule_based/military_module <-> rule_based/tactics']);
  });

  test('a static variable of the computer players that is not named', () {
    List<String> news(String source) => run(aiStaticStateViolations, {'$ai/rule_based/new_module.dart': source})
        .where((line) => !line.startsWith('aiStaticState names'))
        .toList();
    expect(news('class A { static final Map<int, int> kept = {}; static const n = 1; int own = 0; }'), isEmpty);
    expect(news('class A { static int count = 0; }'), ['$ai/rule_based/new_module.dart -> A.count']);
    expect(news('mixin M { static int? last; } enum E { x; static var y = 0; } extension X on int { static late String z; }'),
        hasLength(3));
    expect(news('int runs = 0;\nfinal ok = <int>[];'), ['$ai/rule_based/new_module.dart -> runs']);
    expect(run(aiStaticStateViolations, {}), contains('aiStaticState names ai_timing AiTiming.measure, which does not exist'));
  });
}
