import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';
import 'package:game_ai/internals.dart';

/// Plays [turns] rounds of an AI-only game with events while recording it.
(GameRecorder, GameState) record(
    {required int seed, int players = 3, int turns = 90, EventFrequency events = EventFrequency.wild, EventFrequency sky = EventFrequency.off, bool fog = false}) {
  CentralPlayers.verbose = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  addTearDown(c.dispose);
  c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players);
  final notifier = c.read(gameStateProvider.notifier);
  notifier.setEventFrequency(events);
  notifier.setSkyFrequency(sky);
  if (fog) notifier.setFogOfWar(true);
  for (final id in c.read(gameStateProvider).playerManager.playerIds.toList()) {
    notifier.setAiPlayerProfile(id, AiDifficulty.easy.profile);
  }
  final recorder = GameRecorder.start(c.read(gameStateProvider));
  final ctl = c.read(gameControllerProvider);
  for (var i = 0; i < turns && !c.read(gameStateProvider).isGameOver; i++) {
    ctl.endTurn();
  }
  recorder.stop();
  return (recorder, c.read(gameStateProvider));
}

void main() {
  CentralAi.install();
  test('a game with events replays exactly, round by round', () {
    final (recorder, live) = record(seed: 5);
    expect(live.events.log, isNotEmpty, reason: 'events happened');
    final r = GameRecorder.replay(recorder.toText());
    expect(r.rejected, 0);
    expect(r.mismatches, 0);
    expect(r.checked, r.rounds);
    expect(GameRecorder.checksum(r.state), GameRecorder.checksum(live));
    expect(r.state.events, live.events);
  }, timeout: const Timeout(Duration(minutes: 4)));

  test('a game with floods, meteorites and fog replays exactly, and its map follows', () {
    final (recorder, live) = record(seed: 11, turns: 130, sky: EventFrequency.wild, fog: true);
    final kinds = {for (final e in live.events.log) e.kind};
    expect(kinds.intersection({EventKind.flood, EventKind.meteor, EventKind.fog}), isNotEmpty, reason: 'events of the new kinds happened: $kinds');
    final r = GameRecorder.replay(recorder.toText());
    expect(r.rejected, 0);
    expect(r.mismatches, 0);
    expect(r.checked, r.rounds);
    expect(GameRecorder.checksum(r.state), GameRecorder.checksum(live));
    expect(r.state.events, live.events);
    // The tiles the water changed are the same in the replay.
    for (final c in live.events.terrain) {
      final p = Position(x: c.x, y: c.y);
      expect(r.state.map.getTile(p), live.map.getTile(p));
    }
  }, timeout: const Timeout(Duration(minutes: 6)));

  test('the same seed gives the same game twice, with events on', () {
    final a = record(seed: 8, turns: 70).$2;
    final b = record(seed: 8, turns: 70).$2;
    expect(GameRecorder.checksum(a), GameRecorder.checksum(b));
    expect(a.events, b.events);
  }, timeout: const Timeout(Duration(minutes: 4)));

  test('with events off the game is the same as one that never knew them', () {
    final off = record(seed: 8, turns: 70, events: EventFrequency.off).$2;
    // The records of fallen cities and of units moved out of foreign land are not events of the game.
    expect(off.events.copyWith(captures: const [], expulsions: const []), GameEvents.none);
    expect(off.events.isEmpty, isTrue);
    final saved = off.toJson()['events'] as Map<String, dynamic>?;
    expect(saved == null || saved.keys.every((k) => k == 'captures' || k == 'expulsions'), isTrue);
    expect(off.toJson().containsKey('eventFrequency'), isFalse);
  }, timeout: const Timeout(Duration(minutes: 4)));
}
