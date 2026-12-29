import 'dart:convert';
import 'dart:io';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

/// Records the replay fixture of the arsenal concept (stage 1, PR 1.6): a seeded game between computer players, played with the
/// code at hand and written as a `GameRecorder` recording that `test/replay_fixture_test.dart` plays again and expects to come out
/// exactly the same (no mismatch of a round checksum, no rejected command, the recorded final checksum).
///
///   dart run tool/record_fixture.dart            writes test/fixtures/stage1_replay.jsonl (seed 1, three players, 60 rounds)
///   dart run tool/record_fixture.dart --check    plays the file again and exits 1 unless it comes out exactly the same
///   dart run tool/record_fixture.dart [--seed 1] [--players 3] [--turns 60] [--levels medium,hardRules,mediumEnhanced]
///       [--out test/fixtures/stage1_replay.jsonl]
///
/// Run it from `packages/game_core`. The file is lines of JSON, as `GameRecorder.toText()` writes them, and one more at the end that
/// the recorder does not know (a replay skips it): `{"e":"final","t":<rounds>,"h":<checksum of the state after the last round>}`.
/// The first line holds the whole start state; the map is written as its seed (and style) and rebuilt from it, so the line is small (2.4 KB)
/// and the file is large only because of its commands; what it weighs is printed.
///
/// The fixture replays only while the rules play as they did when it was recorded, which is the point of it: a pull request that changes a
/// rule, a number or a table, or the world generator where the game is played (terrain, forests, resources), makes `replay_fixture_test`
/// fail, records the fixture again with this tool and says why in its description (the table of the baseline files of section 16 of
/// `docs/concept/arsenal/ConceptArsenal.md`). **What a computer player decides is not part of it**: `GameRecorder.replay` re-applies the
/// recorded commands and id counters and never asks an agent, so an AI-only change leaves it green (the AI is pinned by
/// `determinism_base_vs_head.sh` and `bench.dart golden`). `rulesVersion` is not raised by the stages of that concept.
void main(List<String> args) {
  CentralAi.install();
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final out = opt('out', 'test/fixtures/stage1_replay.jsonl');
  if (args.contains('--check')) {
    exit(check(File(out)) ? 0 : 1);
  }
  final seed = int.parse(opt('seed', '1'));
  final players = int.parse(opt('players', '3'));
  final turns = int.parse(opt('turns', '60'));
  final levels = opt('levels', 'medium,hardRules,mediumEnhanced').split(',');

  CentralPlayers.verbose = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players);
  final notifier = c.read(gameStateProvider.notifier);
  final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
  final names = <String>[];
  for (var i = 0; i < ids.length; i++) {
    final level = AiDifficulty.byName(levels[i < levels.length ? i : levels.length - 1]) ?? AiDifficulty.easy;
    names.add(level.name);
    // The way a game takes: the state names the level. A level that is not built yet has no such way.
    if (!c.read(gameControllerProvider).setAiDifficultyFor(ids[i], level.name)) notifier.setAiPlayerProfile(ids[i], level.profile);
    if (!level.profile.handicap.isNone) {
      notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), ids[i], level.profile.handicap));
    }
  }
  final recorder = GameRecorder.start(c.read(gameStateProvider), notes: {'levels': names, 'tool': 'tool/record_fixture.dart'});
  final ctl = c.read(gameControllerProvider);
  for (var i = 0; i < turns && !c.read(gameStateProvider).isGameOver; i++) {
    ctl.endTurn();
  }
  recorder.stop();
  final end = c.read(gameStateProvider);
  final finalChecksum = GameRecorder.checksum(end);
  recorder.lines.add(jsonEncode({'e': 'final', 't': end.turn, 'h': finalChecksum}));
  final text = recorder.toText();
  final file = File(out)..createSync(recursive: true);
  file.writeAsStringSync(text);

  final lines = const LineSplitter().convert(text);
  print('wrote $out: ${text.length} bytes, ${lines.length} lines, the start line ${lines.first.length} bytes');
  print('seed $seed, $players players (${names.join(', ')}), ${recorder.lines.where((l) => l.startsWith('{"e":"round"')).length} rounds, '
      '${recorder.lines.where((l) => l.startsWith('{"e":"cmd"')).length} commands, final checksum $finalChecksum');
  print('highest era per player: ${[for (final id in end.playerManager.playerIds) '$id ${EraRules.eraOf(end, id)}'].join(', ')}');
  c.dispose();
  // The file must replay now: the tool never writes a fixture that its own test would reject.
  exit(check(file) ? 0 : 1);
}

/// Plays [file] again and prints how it came out; true when it was exactly the same.
bool check(File file) {
  if (!file.existsSync()) {
    stderr.writeln('${file.path} does not exist');
    return false;
  }
  final text = file.readAsStringSync();
  final lines = const LineSplitter().convert(text).where((l) => l.trim().isNotEmpty).toList();
  final last = jsonDecode(lines.last) as Map<String, dynamic>;
  final expected = last['e'] == 'final' ? last['h'] as int : null;
  if (!GameRecorder.canReplayExactly(text)) {
    stderr.writeln('the recording says nothing of its id seed: it cannot be replayed exactly');
    return false;
  }
  CentralPlayers.verbose = false;
  final r = GameRecorder.replay(text);
  final finalChecksum = GameRecorder.checksum(r.state);
  final ok = r.exact && r.checked == r.rounds && expected != null && finalChecksum == expected;
  print('replay of ${file.path}: ${r.rounds} rounds, ${r.checked} checked, ${r.mismatches} mismatches, ${r.rejected} rejected, '
      'final checksum $finalChecksum (recorded $expected): ${ok ? 'exact' : 'NOT EXACT'}');
  return ok;
}
