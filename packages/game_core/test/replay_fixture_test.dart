import 'dart:convert';
import 'dart:io';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The replay fixture of the arsenal concept (stage 1, PR 1.6): `test/fixtures/stage1_replay.jsonl` is a seeded game of three computer
/// players (Medium, Hard rules, Medium enhanced) of 60 rounds, recorded with `GameRecorder` by `tool/record_fixture.dart` on the head of
/// stage 1. It must play again exactly: every round checksum matches, every recorded command is accepted again and the state after the
/// last round has the checksum that the recording ends with.
///
/// This is the record of "the rules are the rules": a change to a rule, a number or a table makes it fail on purpose, and so does a change of
/// the world generator that alters the terrain, the forests or the resources where the game is played (the start line holds the map as its
/// seed only and rebuilds it, so the recorded commands meet other ground). **A change to what a computer player decides does not make it fail**:
/// `GameRecorder.replay` re-applies the recorded commands and the recorded id counters and never asks an agent, so an AI-only change keeps it
/// green (the AI is pinned by `determinism_base_vs_head.sh`, `bench.dart golden` and the golden choices of `ai_counter_picker_test`).
/// The pull request that turns it red (it can be another session's change of rules or of the generator) records the fixture again
/// (`dart run tool/record_fixture.dart` in `packages/game_core`) and says why in its description. `rulesVersion` is not raised by the stages of
/// the arsenal concept, so the first check below is only the guard that the fixture was made under the version at hand (a replay of another
/// version throws).
const fixturePath = 'test/fixtures/stage1_replay.jsonl';

void main() {
  late String text;
  late List<Map<String, dynamic>> entries;

  setUpAll(() {
    text = File(fixturePath).readAsStringSync();
    entries = [
      for (final line in const LineSplitter().convert(text))
        if (line.trim().isNotEmpty) jsonDecode(line) as Map<String, dynamic>,
    ];
  });

  group('the stage 1 replay fixture', () {
    test('has the shape of the tool: a start of the rules version at hand, 60 rounds, the final line, a seed for the ids', () {
      final start = entries.first;
      expect(start['e'], 'start');
      expect(start['rulesVersion'], rulesVersion, reason: 'a fixture of another rules version is not replayed: record it again');
      expect(GameRecorder.canReplayExactly(text), isTrue);
      expect(start['seed'], 1);
      expect((start['notes'] as Map)['levels'], ['medium', 'hardRules', 'mediumEnhanced']);
      expect(entries.where((e) => e['e'] == 'round'), hasLength(60));
      expect(entries.last['e'], 'final');
      expect(entries.last['t'], 61, reason: 'the state after the 60th round is the one of round 61');
      expect(entries.where((e) => e['e'] == 'cmd').length, greaterThan(1000), reason: 'a real game, not an empty one');
    });

    test('plays again exactly: no mismatch, no rejected command, the recorded final checksum', () {
      CentralPlayers.verbose = false;
      final r = GameRecorder.replay(text);
      expect(r.rounds, 60);
      expect(r.checked, 60, reason: 'every round carries a checksum');
      expect(r.mismatches, 0, reason: 'every round checksum matches: the game plays as it did when the fixture was recorded');
      expect(r.rejected, 0, reason: 'every recorded command is accepted again');
      expect(r.exact, isTrue);
      expect(GameRecorder.checksum(r.state), entries.last['h']);
    });

    test('the game it records is a real one: fights, training, and an era threshold passed', () {
      final kinds = <String, int>{};
      for (final e in entries.where((e) => e['e'] == 'cmd')) {
        final type = (e['c'] as Map)['type'] as String;
        kinds[type] = (kinds[type] ?? 0) + 1;
      }
      expect(kinds['attack'], greaterThan(100), reason: 'the matchups of the counter table decide these fights');
      expect(kinds['trainUnit'], greaterThan(100));
      expect(kinds['chooseEraGift'], greaterThan(0), reason: 'a seeded game of 60 rounds passes an era threshold, so the fixture exercises it');
    });
  });
}
