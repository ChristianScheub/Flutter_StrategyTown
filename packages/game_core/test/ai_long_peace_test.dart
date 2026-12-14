import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/agent_session.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/diplomacy_module.dart';
import 'package:game_core/src/models/game/player.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

/// Whether the long peace alone makes computer player 'a' pick 'b' (the other
/// reasons for a war are not asked here).
bool attacksAfterLongPeace({required bool human, required int mine, required int theirs}) {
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
    turn: 400,
    buildings: [
      Building.create(BuildingType.cityCenter, Position(x: 0, y: 100), ownerID: 'a'),
      Building.create(BuildingType.cityCenter, Position(x: 100, y: 100), ownerID: 'b'),
    ],
    units: [
      for (var i = 0; i < mine; i++)
        UnitFactory.createUnit(UnitType.soldierTroop, Position(x: i, y: 101), ownerID: 'a'),
      for (var i = 0; i < theirs; i++)
        UnitFactory.createUnit(UnitType.soldierTroop, Position(x: 100 - i, y: 101), ownerID: 'b'),
    ],
  );
  final session = AgentSession(state, 'a');
  return DiplomacyModule(session, AiMemory(), AiDifficulty.hardRules.profile).targetAfterLongPeace() == 'b';
}

void main() {
  test('after a long peace a computer rival is attacked even when a bit stronger', () {
    expect(attacksAfterLongPeace(human: false, mine: 8, theirs: 10), isTrue);
  });

  test('a human is left in peace without a clear edge', () {
    expect(attacksAfterLongPeace(human: true, mine: 8, theirs: 10), isFalse);
    expect(attacksAfterLongPeace(human: true, mine: 10, theirs: 10), isFalse);
  });

  test('a human is attacked when there is a chance', () {
    expect(attacksAfterLongPeace(human: true, mine: 10, theirs: 6), isTrue);
  });
}
