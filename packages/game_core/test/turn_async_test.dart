import 'dart:async';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

/// A pause of a length no other timer of the game has, so that the pauses of a round can be counted.
const _breath = Duration(microseconds: 7);

/// What [body] returns, and how many pauses (timers of the length [_breath]) it made.
Future<(T, int)> countingPauses<T>(Future<T> Function() body) async {
  var pauses = 0;
  final result = await runZoned(body, zoneSpecification: ZoneSpecification(createTimer: (self, parent, zone, duration, f) {
    if (duration == _breath) pauses++;
    return parent.createTimer(zone, duration, f);
  }));
  return (result, pauses);
}

/// Six rounds of a game of three computer players, ended at once or in steps: the checksum of the last state and the
/// pauses of each round.
Future<(int, List<(int pauses, int computers)>)> play({required bool async}) async {
  GameRng.seed(5);
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 3, distance: StartDistance.near);
  final ctl = c.read(gameControllerProvider);
  final rounds = <(int, int)>[];
  for (var i = 0; i < 6; i++) {
    final before = c.read(gameStateProvider);
    final computers = before.playerManager.allPlayers.where((p) => p.isAI && !before.isEliminated(p.id)).length;
    final (_, pauses) = await countingPauses(() async {
      if (async) {
        final f = ctl.endTurnAsync();
        expect(c.read(turnRunningProvider), isTrue);
        // A command while the round runs is refused.
        final s = c.read(gameStateProvider);
        final r = c.read(gameStateProvider.notifier).dispatch(Harvest(s.currentPlayerId, 'none'));
        expect(r.ok, isFalse);
        await f;
        expect(c.read(turnRunningProvider), isFalse);
      } else {
        ctl.endTurn();
      }
    });
    rounds.add((pauses, computers));
  }
  final checksum = GameRecorder.checksum(c.read(gameStateProvider));
  c.dispose();
  return (checksum, rounds);
}

void main() {
  CentralAi.install();
  final slice = TurnService.slice, breath = TurnService.breath, firstBreath = TurnService.firstBreath;
  setUp(() {
    CentralPlayers.verbose = false;
    TurnService.breath = _breath;
    TurnService.firstBreath = _breath;
  });
  tearDown(() {
    TurnService.slice = slice;
    TurnService.breath = breath;
    TurnService.firstBreath = firstBreath;
  });

  test('ending a round in steps gives the same game as ending it at once, with any slice', () async {
    final (atOnce, _) = await play(async: false);
    for (final s in [Duration.zero, slice, const Duration(hours: 1)]) {
      TurnService.slice = s;
      final (inSteps, _) = await play(async: true);
      expect(inSteps, atOnce, reason: 'slice $s');
    }
  });

  test('a slice of nothing pauses before the first step and after every computer player', () async {
    TurnService.slice = Duration.zero;
    final (_, rounds) = await play(async: true);
    for (final (pauses, computers) in rounds) {
      expect(computers, 3);
      expect(pauses, 1 + computers);
    }
  });

  test('a slice longer than the round pauses only before the first step', () async {
    TurnService.slice = const Duration(hours: 1);
    final (_, rounds) = await play(async: true);
    expect([for (final (pauses, _) in rounds) pauses], List.filled(6, 1));
  });
}
