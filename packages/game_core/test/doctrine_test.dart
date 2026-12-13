import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/doctrine.dart';
import 'package:game_core/src/agents/rule_based/strategy_knobs.dart';
import 'package:game_core/src/models/game/player.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// Player a (the one choosing) and rivals, with their cities [gap] apart.
GameState world({int rivals = 1, int gap = 40, int mine = 10, int theirs = 10, int turn = 20, int techs = 0}) {
  final ids = ['a', for (var i = 0; i < rivals; i++) String.fromCharCode(98 + i)];
  return GameState.empty().copyWith(
    playerManager: PlayerManager(players: {
      for (final id in ids) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
    }),
    currentPlayerId: 'a',
    turn: turn,
    buildings: [
      for (var i = 0; i < ids.length; i++)
        Building.create(BuildingType.cityCenter, pos(i * gap, 0), ownerID: ids[i]),
      for (var n = 0; n < 5; n++) Building.create(BuildingType.farm, pos(n, 3), ownerID: 'a'),
    ],
    units: [
      for (var i = 0; i < ids.length; i++)
        for (var n = 0; n < (i == 0 ? mine : theirs); n++)
          UnitFactory.createUnit(UnitType.soldierTroop, pos(i * gap + n, 2), ownerID: ids[i]),
    ],
    research: {'a': PlayerResearch(completed: {for (var i = 0; i < techs; i++) 't$i'})},
  ).withEveryoneAtWar();
}

Doctrine pick(GameState s, [Doctrine? previous]) =>
    DoctrineChooser.choose(AiView(s, 'a'), AiMemory(), previous);

void main() {
  setUp(() => GameRng.seed(1));

  group('choosing a doctrine', () {
    test('a near neighbour: rusher; far or many rivals: boomer', () {
      expect(pick(world(gap: 20)), Doctrine.rusher);
      expect(pick(world(gap: 80)), Doctrine.boomer);
      expect(pick(world(rivals: 3, gap: 40)), Doctrine.boomer);
    });

    test('far behind in strength: turtle; far ahead and close: rusher', () {
      expect(pick(world(gap: 40, mine: 5, theirs: 40, turn: 80)), Doctrine.turtle);
      expect(pick(world(gap: 40, mine: 60, theirs: 8, turn: 80)), Doctrine.rusher);
    });

    test('a doctrine is kept while nothing changes, and a tech lead turns to sky and sea', () {
      expect(pick(world(gap: 40, turn: 90), Doctrine.boomer), Doctrine.boomer);
      expect(pick(world(gap: 40, turn: 90, techs: 35), Doctrine.boomer), isNot(Doctrine.rusher));
    });
  });

  group('a Medium player plays its doctrine', () {
    test('every rule level plays a doctrine, and the dials reach the memory', () {
      expect(AiDifficulty.medium.profile.doctrines, isTrue);
      expect(AiDifficulty.easy.profile.doctrines, isTrue);
      expect(AiDifficulty.veryEasy.profile.doctrines, isTrue);
      expect(AiProfile.balanced.doctrines, isFalse, reason: 'the plain profile takes its dials from outside');
      var s = world(gap: 20, turn: 12);
      final session = AgentSession(s, 'a');
      final agent = RuleBasedAgent(profile: AiDifficulty.medium.profile);
      agent.playTurn(session);
      expect(agent.memory.doctrine, Doctrine.rusher);
      expect(agent.memory.knobs.eagerness, StrategyKnobs.rusher.eagerness);
    });
  });
}
