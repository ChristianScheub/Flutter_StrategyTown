import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import '../tool/bench/scenarios.dart';
import '../tool/bench/sim.dart';

/// Keeps the benchmark and the behaviour lock (tool/bench) honest: a game
/// fingerprints the same every time, recording it changes nothing, and the
/// stored lock knows every game it should.
void main() {
  const spec = GameSpec('t', seed: 3, players: 2, distance: StartDistance.near, levels: ['easy', 'medium'], turns: 12);

  test('the same game fingerprints the same twice', () {
    final a = playGame(spec, Mode.verify);
    final b = playGame(spec, Mode.verify);
    expect(b['behaviour'], a['behaviour']);
    expect(b['verify'], a['verify']);
    expect((a['verify'] as Map)['commands'], greaterThan(0));
  });

  test('recording the game does not change it', () {
    expect(playGame(spec, Mode.verify)['behaviour'], playGame(spec, Mode.timing)['behaviour']);
  });

  test('another seed gives another fingerprint', () {
    const other = GameSpec('t', seed: 4, players: 2, distance: StartDistance.near, levels: ['easy', 'medium'], turns: 12);
    expect((playGame(other, Mode.verify)['verify'] as Map)['trail'], isNot((playGame(spec, Mode.verify)['verify'] as Map)['trail']));
  });

  test('the stored lock holds every game of the benchmark, with the same spec', () {
    final file = File('tool/bench/baseline/golden.json');
    expect(file.existsSync(), isTrue, reason: 'run: bash tool/bench/run.sh golden-full, then golden --update');
    final games = (jsonDecode(file.readAsStringSync()) as Map<String, dynamic>)['games'] as Map<String, dynamic>;
    for (final s in lockSpecs(quick: false)) {
      expect(games.containsKey(s.name), isTrue, reason: '${s.name} is not in golden.json (run golden --suite full --update)');
      expect((games[s.name] as Map)['spec'], s.hash,
          reason: '${s.name} was changed: give a changed scenario a new name, or update the lock on purpose');
    }
  });

  test('scenario names are unique and their saves exist', () {
    final names = scenarios.map((s) => s.name).toList();
    expect(names.toSet().length, names.length);
    for (final s in scenarios) {
      final save = s.save ?? s.spec?.save;
      if (save != null) expect(findSave(save), isNotNull, reason: '${s.name}: save $save');
    }
    for (final s in lockExtras) {
      if (s.save != null) expect(findSave(s.save!), isNotNull, reason: '${s.name}: save ${s.save}');
    }
  });
}
