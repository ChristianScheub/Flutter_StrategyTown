import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';

import 'golden.dart';
import 'scenarios.dart';
import 'sim.dart';

/// Checks of the benchmark tool itself (run by hand: `bash tool/bench/run.sh selftest`,
/// about 10 seconds). Not part of `dart test` and not of any pipeline.
///
/// A game must fingerprint the same every time, recording it must change
/// nothing, one game must not leak into the next in the same process, and the
/// stored lock must hold every game with the same spec.
int selftestCommand() {
  var failed = 0;
  void check(String name, bool Function() body) {
    String? why;
    try {
      if (!body()) why = 'false';
    } catch (e) {
      why = '$e';
    }
    print('${why == null ? 'ok  ' : 'FAIL'} $name${why == null ? '' : ': $why'}');
    if (why != null) failed++;
  }

  const spec = GameSpec('t', seed: 3, players: 2, distance: StartDistance.near, levels: ['easy', 'medium'], turns: 12);
  const other = GameSpec('t2', seed: 4, players: 2, distance: StartDistance.near, levels: ['easy', 'medium'], turns: 12);
  final a = playGame(spec, Mode.verify);

  check('the same game fingerprints the same twice', () {
    final b = playGame(spec, Mode.verify);
    return '${a['behaviour']}' == '${b['behaviour']}' && '${a['verify']}' == '${b['verify']}' && ((a['verify'] as Map)['commands'] as int) > 0;
  });
  check('recording the game does not change it', () => '${a['behaviour']}' == '${playGame(spec, Mode.timing)['behaviour']}');
  check('another seed gives another fingerprint', () => (playGame(other, Mode.verify)['verify'] as Map)['trail'] != (a['verify'] as Map)['trail']);
  check('a game played after another one in the same process is unchanged', () {
    playGame(other, Mode.verify);
    return '${playGame(spec, Mode.verify)['verify']}' == '${a['verify']}';
  });
  check('no computer player crashed', () => (a['behaviour'] as Map)['agentErrors'] == 0);

  check('scenario names are unique', () {
    final names = [for (final s in scenarios) s.name, for (final s in lockExtras) s.name];
    return names.toSet().length == names.length;
  });
  check('every save the scenarios need exists', () {
    for (final s in scenarios) {
      final save = s.save ?? s.spec?.save;
      if (save != null && findSave(save) == null) throw 'save $save of ${s.name} is missing';
    }
    for (final s in lockExtras) {
      if (s.save != null && findSave(s.save!) == null) throw 'save ${s.save} of ${s.name} is missing';
    }
    return true;
  });
  check('the stored lock holds every game, with the same spec', () {
    final file = File(goldenPath);
    if (!file.existsSync()) throw '$goldenPath is missing';
    final games = (jsonDecode(file.readAsStringSync()) as Map<String, dynamic>)['games'] as Map<String, dynamic>;
    for (final s in lockSpecs(quick: false)) {
      if (!games.containsKey(s.name)) throw '${s.name} is not in the lock (golden --suite full --update)';
      if ((games[s.name] as Map)['spec'] != s.hash) {
        throw '${s.name} was changed (or its save): give a changed scenario a new name, or update the lock on purpose';
      }
    }
    return true;
  });

  print(failed == 0 ? '\nall checks passed' : '\n$failed check(s) failed');
  return failed == 0 ? 0 : 1;
}
