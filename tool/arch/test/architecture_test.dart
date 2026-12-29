/// The rules of `lib/rules.dart`, applied to this repository. A failure lists the offending files: fix the code. A rule
/// or a table is only changed when the architecture is meant to change.
library;

import 'package:arch_checks/repo.dart';
import 'package:arch_checks/rules.dart';
import 'package:test/test.dart';

void main() {
  final repo = Repo.read('../..');

  void rule(String name, List<String> Function(Repo) violations, String fix) {
    test(name, () => expect(violations(repo), isEmpty, reason: fix));
  }

  rule('the rules can see the code', blindSpots,
      'A rule would pass without looking. Give the new package, folder or library its place in the tables of '
      'tool/arch/lib (repo.dart, rules.dart).');

  group('pure Dart', () {
    rule('no Flutter', flutterUses,
        'These packages run without Flutter (server, command line tools, tests). Code that needs Flutter belongs in '
        'flutter_app/.');
    rule('platform libraries only in the named files', platformLibraryUses,
        'The engine runs in the browser and on the server. Put platform code behind its own entry point or a '
        'conditional import and name the file in platformFiles (tool/arch/lib/rules.dart).');
    rule('every named platform file still needs its library', stalePlatformAllowances,
        'Remove the entry from platformFiles (tool/arch/lib/rules.dart).');
    rule('the public barrels stay usable in the browser', nativeOnlyBehindBarrels,
        'Do not export this file from the public barrel; offer it through an entry of its own, as '
        'package:game_world/io.dart does.');
  });

  group('package boundaries', () {
    rule('game_world <- game_core <- game_scenarios', wrongPackageDirection,
        'A lower package must not know a higher one: move the code, or pass the value in from above.');
    rule('no new external import in lib/', newExternalImports,
        'A new dependency of the engine is a design decision: if it is meant, add it to externalPackages '
        '(tool/arch/lib/rules.dart).');
    rule('every allowed external dependency is used', unusedExternalAllowances,
        'Remove the entry from externalPackages (tool/arch/lib/rules.dart).');
    rule('no src/ of another package', privateImportsAcrossPackages,
        'Import the public library of the other package, and export the name there if it is missing.');
    rule('scenarios do not import each other', importsBetweenScenarios,
        'Move what two scenarios share into the engine (game_core/lib/src/scenario).');
  });

  group('computer players', () {
    rule('no upward import between the layers inside', aiLayerViolations,
        'A file of a lower layer must not know a higher one: move what it needs down, or hand it in from above. A new '
        'file gets its layer in aiLayers (tool/arch/lib/rules.dart).');
    rule('the engine only through ai_support.dart', aiEngineImports,
        'Import package:game_core/ai_support.dart; export there what is missing. The services of the engine are not '
        'for the computer players.');
    rule('no import cycle', aiImportCycles, 'Move what both files need into a file below them.');
    rule('no unnamed static variable', aiStaticStateViolations,
        'State that outlives a turn belongs to the agent or its memory. A cache keyed by what it was made from may be '
        'added to aiStaticState (tool/arch/lib/rules.dart).');
  });

  group('engine', () {
    rule('no upward imports between the layers', upwardImports,
        'models/, rules/ and commands/ sit below agents/, services/, providers/ and the scenario kit. Move the logic '
        'down, or call it from the upper layer.');
    rule('the computer players only behind their port', computerPlayerImports,
        'Ask through ports/computer_players.dart; services/game/default_players.dart is the one file that knows who '
        'fills it.');
    rule('no Riverpod below services and agents', riverpodInEngineCore,
        'Read the providers in services/ or agents/ and hand the values to the engine.');
    rule('no DateTime.now or unordered collection, no timer below services', nondeterminism,
        'The same game must come out on every machine: take the time from the game state, use Map, Set or a '
        'SplayTreeMap.');
  });
}
