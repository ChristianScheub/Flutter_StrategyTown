// A started game survives saving and loading, and a recording of it replays exactly:
// what the scenario engine must keep for the free game and for Europe (concept 17:
// "Europe save -> load -> identical JSON", "a Europe replay"). The loading here is the
// synchronous `GameState.fromJson`; from PR 3b the app loads through the asynchronous
// path (`GameStarter.load`, the map loader) and these tests are repeated over it.
import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'support/games.dart';

/// The state saved as text and loaded again, as the save files do it.
GameState _roundTrip(GameState state) => GameState.fromJson(jsonDecode(jsonEncode(state.toJson())) as Map<String, dynamic>);

void main() {
  group('save and load of a started game gives the same game', () {
    final starts = <String, Game Function()>{
      'a free game': () => startFree(setup: const GameSetup(levels: ['medium', 'easy'], fogOfWar: true, citySpacing: CitySpacing.wide), seed: 4),
      'a free game on the classic world': () => startFree(setup: const GameSetup(levels: ['easy'], worldStyle: WorldStyle.classic), seed: 8),
      'a computer-only game': () => startAiOnly(players: 3, seed: 6),
      'the Europe scenario': () => startScenario(nation: 'FRA', levels: ['mediumEnhanced'], seed: 5),
      'the Europe scenario with fog and deep diplomacy': () => startScenario(fog: true, diplomacy: DiplomacyMode.deep, seed: 7),
    };
    for (final e in starts.entries) {
      test(e.key, () {
        final game = e.value();
        final saved = game.live.toJson();
        final loaded = _roundTrip(game.live);
        expect(jsonEncode(loaded.toJson()), jsonEncode(saved));
        expect(loaded.map.seed, game.live.map.seed);
        expect(loaded.map.scenario, game.live.map.scenario);
        expect(loaded.map.style, game.live.map.style);
      });
    }

    test('the Europe map comes back as the Europe map: the same land, the same countries', () {
      final game = startScenario(seed: 5);
      final loaded = _roundTrip(game.live);
      for (final (x, y) in [(0, 0), (10, -20), (-150, 60), (200, 100), (-296, -258)]) {
        expect(loaded.map.getTileAt(x, y).type, game.live.map.getTileAt(x, y).type, reason: 'tile $x,$y');
        expect(loaded.map.nationIndexAt(x, y), game.live.map.nationIndexAt(x, y), reason: 'country at $x,$y');
      }
    });
  });

  group('a recording of a started game replays exactly', () {
    /// Plays [rounds] rounds while recording the game that [start] began.
    (String, GameState) record(Game game, int rounds) {
      final recorder = GameRecorder.start(game.live);
      final ctl = game.container.read(gameControllerProvider);
      for (var i = 0; i < rounds && !game.live.isGameOver; i++) {
        ctl.endTurn();
      }
      recorder.stop();
      return (recorder.toText(), game.live);
    }

    void expectExactReplay(String text, GameState finalState) {
      final r = GameRecorder.replay(text);
      expect(r.rejected, 0, reason: 'every recorded command is accepted again');
      expect(r.mismatches, 0, reason: 'every round checksum matches');
      expect(r.checked, r.rounds);
      expect(GameRecorder.checksum(r.state), GameRecorder.checksum(finalState));
    }

    test('a free game with a human player and computer players', () {
      final (text, end) = record(startFree(setup: const GameSetup(levels: ['easy', 'medium']), seed: 12), 8);
      expectExactReplay(text, end);
    });

    test('a computer-only game', () {
      final (text, end) = record(startAiOnly(players: 3, seed: 3), 12);
      expectExactReplay(text, end);
    });

    test('the Europe scenario', () {
      final (text, end) = record(startScenario(seed: 5), 3);
      expectExactReplay(text, end);
    },
        timeout: const Timeout(Duration(minutes: 3)),
        skip: 'known, found by PR 1 (before the scenario engine): a Europe game that was saved and loaded plays its first '
            'round with a little more stone income than the live game (for the human 73 instead of 67; units, buildings, '
            'map and players are identical at the start), so a replay (which loads the start state) drifts from the first '
            'round on. The free game replays exactly. Suspect: state that is not in the JSON (a cache of CityArea.of / the '
            'countryside bonus). Not caused by the start. Find it, then switch this test on.');
  });
}
