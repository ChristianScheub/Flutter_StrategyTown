import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

/// Whether computer player 'a' sees a chance against 'b' in [turn] of an
/// unbroken peace ([mine] soldiers stand [from] tiles from the city of 'b').
bool seesChance({required int mine, required int theirs, required int turn, bool human = true, int from = 100}) {
  GameRng.seed(1);
  final resources = ResourcesCollection.initial();
  final state = GameState.empty().copyWith(
    playerManager: PlayerManager(players: {
      'a': Player.ai(id: 'a', name: 'a', resources: resources),
      'b': human
          ? Player.human(id: 'b', name: 'b', resources: resources)
          : Player.ai(id: 'b', name: 'b', resources: resources),
    }),
    currentPlayerId: 'a',
    turn: turn,
    buildings: [
      Building.create(BuildingType.cityCenter, Position(x: 0, y: 100), ownerID: 'a'),
      Building.create(BuildingType.cityCenter, Position(x: 100, y: 100), ownerID: 'b'),
    ],
    units: [
      for (var i = 0; i < mine; i++)
        UnitFactory.createUnit(UnitType.soldierTroop, Position(x: 100 - from + i % 3, y: 101 + i ~/ 3),
            ownerID: 'a'),
      // Their army stands far from their city.
      for (var i = 0; i < theirs; i++)
        UnitFactory.createUnit(UnitType.soldierTroop, Position(x: 200 + i, y: 101), ownerID: 'b'),
    ],
  );
  final session = AgentSession(state, 'a');
  return DiplomacyModule(session, AiMemory(), AiDifficulty.hardRules.profile).targetWhenTheChanceComes() == 'b';
}

void main() {
  for (final human in [true, false]) {
    final who = human ? 'a human' : 'a computer player';
    test('$who with an equal army is left in peace at first, not for ever', () {
      expect(seesChance(human: human, mine: 10, theirs: 10, turn: 200), isFalse);
      expect(seesChance(human: human, mine: 10, theirs: 10, turn: 700), isTrue);
    });

    test('$who with a clearly weaker army is attacked after a long peace', () {
      expect(seesChance(human: human, mine: 13, theirs: 10, turn: 200), isTrue);
    });

    test('$who whose army is twice mine is never attacked for the wait alone', () {
      expect(seesChance(human: human, mine: 10, theirs: 20, turn: 5000), isFalse);
    });

    test('$who with an open city is attacked when my soldiers stand next to it', () {
      expect(seesChance(human: human, mine: 10, theirs: 20, turn: 60, from: 6), isTrue);
      expect(seesChance(human: human, mine: 10, theirs: 20, turn: 60, from: 40), isFalse);
    });
  }
}
