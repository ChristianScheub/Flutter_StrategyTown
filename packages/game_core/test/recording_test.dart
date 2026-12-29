import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';
import 'package:game_ai/internals.dart';

/// Plays [turns] rounds of an AI-only game while recording it.
(GameRecorder, GameState) record({
  required int seed,
  int players = 3,
  int turns = 60,
  List<AiDifficulty> levels = const [AiDifficulty.easy],
}) {
  CentralPlayers.verbose = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  addTearDown(c.dispose);
  c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players);
  final notifier = c.read(gameStateProvider.notifier);
  final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
  for (var i = 0; i < ids.length; i++) {
    notifier.setAiPlayerProfile(ids[i], levels[i % levels.length].profile);
  }
  final recorder = GameRecorder.start(c.read(gameStateProvider), notes: {
    'levels': [for (var i = 0; i < ids.length; i++) levels[i % levels.length].name],
  });
  final ctl = c.read(gameControllerProvider);
  for (var i = 0; i < turns && !c.read(gameStateProvider).isGameOver; i++) {
    ctl.endTurn();
  }
  recorder.stop();
  return (recorder, c.read(gameStateProvider));
}

void main() {
  CentralAi.install();
  group('recording and replay', () {
    test('a replay of a recorded AI game comes out exactly the same', () {
      final (recorder, finalState) = record(seed: 3, turns: 70);
      final text = recorder.toText();
      expect(text.split('\n').first, contains('"rulesVersion":$rulesVersion'));
      final r = GameRecorder.replay(text);
      expect(r.rounds, greaterThan(40));
      expect(r.rejected, 0, reason: 'every recorded command is accepted again');
      expect(r.mismatches, 0, reason: 'every round checksum matches');
      expect(r.checked, r.rounds);
      expect(GameRecorder.checksum(r.state), GameRecorder.checksum(finalState));
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('a game that is not seeded, as in the app, replays exactly, also with levels changed in between', () {
      CentralPlayers.verbose = false;
      GameRng.unseed();
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 3);
      final notifier = c.read(gameStateProvider.notifier);
      final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
      for (final id in ids) {
        notifier.setAiPlayerProfile(id, AiDifficulty.easy.profile);
      }
      final ctl = c.read(gameControllerProvider);
      for (var i = 0; i < 10; i++) {
        ctl.endTurn();
      }
      final recorder = GameRecorder.start(c.read(gameStateProvider));
      for (var i = 0; i < 50 && !c.read(gameStateProvider).isGameOver; i++) {
        if (i == 15) ctl.setAiDifficultyFor(ids.first, AiDifficulty.hardRules.name);
        if (i == 30) ctl.setAiDifficulty(AiDifficulty.medium.name);
        ctl.endTurn();
      }
      recorder.stop();
      final live = c.read(gameStateProvider);
      expect(GameRng.worldSeed, isNull, reason: 'later games stay random');
      final text = recorder.toText();
      expect(GameRecorder.canReplayExactly(text), isTrue);
      final r = GameRecorder.replay(text);
      expect(r.rejected, 0);
      expect(r.mismatches, 0);
      expect(GameRecorder.checksum(r.state), GameRecorder.checksum(live));
      GameRng.unseed();
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('an old recording without any seed is recognised', () {
      expect(GameRecorder.canReplayExactly('{"e":"start","seed":null}\n'), isFalse);
      expect(GameRecorder.canReplayExactly('{"e":"start","seed":4}\n'), isTrue);
    });

    test('the checksum is the hash of the state as JSON text', () {
      int byText(GameState state) {
        final json = state.toJson()
          ..remove('map')
          ..remove('cameraPosition')
          ..remove('currentPlayerId')
          ..remove('history');
        for (final b in json['buildings'] as List<dynamic>) {
          (b as Map<String, dynamic>).removeWhere((k, _) => Building.saveOnlyKeys.contains(k));
        }
        var h = 0x811c9dc5;
        for (final unit in jsonEncode(json).codeUnits) {
          h = ((h ^ unit) * 0x01000193) & 0xffffffff;
        }
        return h;
      }

      final (_, state) = record(seed: 6, players: 2, turns: 20);
      expect(GameRecorder.checksum(state), byText(state));
      // Text with characters that JSON escapes or that are not ASCII.
      final odd = state.copyWith(cargo: {
        'bo"at\\\n\u0001': ['ä', 'x\ty', '\u{1F600}'],
      });
      expect(GameRecorder.checksum(odd), byText(odd));
      expect(GameRecorder.checksum(odd), isNot(GameRecorder.checksum(state)));
      expect(GameRecorder.checksumOfText(odd), byText(odd));
    });

    test('the checksum holds with fog of war, remembered buildings and names that are no bytes', () {
      final (_, played) = record(seed: 6, players: 3, turns: 40);
      final ids = played.playerManager.playerIds.toList();
      // Owners with a Latin-1 letter (a byte) and with one that is not; texts of every length of the last few bytes.
      final odd = [
        for (var i = 0; i < 8; i++)
          Wall(position: Position(x: i, y: 40), id: 'w$i', level: 1, ownerID: ['b\u00e9', '\u0141\u00f3d\u017a'][i % 2] + 'x' * i),
      ];
      final state = played.copyWith(fogOfWar: true, buildings: [...played.buildings, ...odd], fogMemory: {
        ids[0]: FogMemory.empty,
        ids[1]: FogMemory({for (final b in odd) b.id: RememberedBuilding(b, 7)}),
        ids[2]: FogMemory({for (final b in played.buildings) b.id: RememberedBuilding(b, 12)}),
      });
      expect(GameRecorder.checksum(state), GameRecorder.checksumOfText(state));
      // Asked again, from the kept texts.
      expect(GameRecorder.checksum(state), GameRecorder.checksumOfText(state));
      expect(GameRecorder.checksum(state), isNot(GameRecorder.checksum(state.copyWith(fogMemory: const {}))));
      // No memory to write: no key.
      final empty = state.copyWith(fogMemory: {ids[0]: FogMemory.empty});
      expect(GameRecorder.checksum(empty), GameRecorder.checksumOfText(empty));
    });

    test('the checksum holds for every kind of unit', () {
      final (_, state) = record(seed: 6, players: 2, turns: 5);
      final extra = [
        for (final t in UnitType.values)
          if (t != UnitType.virtualTower) // made by towers only
          UnitFactory.createUnit(t, const Position(x: -3, y: 70000), ownerID: 'ow"n\u00e9r'),
      ];
      final all = state.copyWith(units: [...state.units, ...extra]);
      expect(GameRecorder.checksum(all), GameRecorder.checksumOfText(all));
      expect(GameRecorder.checksum(all), isNot(GameRecorder.checksum(state)));
    });

    test('it holds the commands of every player and the level notes', () {
      final (recorder, _) = record(seed: 4, players: 2, turns: 30, levels: [AiDifficulty.veryEasy, AiDifficulty.easy]);
      final text = recorder.toText();
      expect(text, contains('"playerId":"ai_player_1"'));
      expect(text, contains('"playerId":"ai_player_2"'));
      expect(text, contains('"levels":["veryEasy","easy"]'));
    });

    test('a recording of other rules is refused', () {
      final (recorder, _) = record(seed: 5, players: 2, turns: 5);
      final changed = recorder.toText().replaceFirst('"rulesVersion":$rulesVersion', '"rulesVersion":${rulesVersion + 1}');
      expect(() => GameRecorder.replay(changed), throwsStateError);
    });

    test('a replay does not record itself', () {
      final (recorder, _) = record(seed: 6, players: 2, turns: 8);
      final again = GameRecorder.start(GameState.empty());
      GameRecorder.replay(recorder.toText());
      expect(again.lines.length, 1);
      again.stop();
    });
  });
}
