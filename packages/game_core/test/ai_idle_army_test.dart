import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_threat.dart';
import 'package:game_core/src/agents/rule_based/idle_army.dart';
import 'package:test/test.dart';

/// An army with no enemy it can walk to (see [IdleArmy]). The world: a land of grass from x -20 to 20 in a ring of water,
/// 'a' in the west, its neighbour 'b' in the east, and 'c' on an island beyond the water.
Position pos(int x, int y) => Position(x: x, y: y);

const island = 40;

GameState world({
  int mine = 20,
  int theirs = 10,
  DiplomaticStatus withB = DiplomaticStatus.peace,
  DiplomaticStatus withC = DiplomaticStatus.war,
  int turn = 50,
  List<Unit> more = const [],
  List<Tile> tiles = const [],
}) {
  final map = TileMap(seed: 1).withTiles([
    for (var x = -21; x <= island + 2; x++)
      for (var y = -11; y <= 11; y++)
        Tile(
            position: pos(x, y),
            type: (x >= -20 && x <= 20 && y >= -10 && y <= 10) || (x >= island - 1 && x <= island + 1 && y.abs() <= 1)
                ? TileType.grass
                : TileType.water),
    ...tiles,
  ]);
  final resources = ResourcesCollection.initial();
  final s = GameState.empty().copyWith(
    map: map,
    playerManager: PlayerManager(players: {
      for (final id in ['a', 'b', 'c']) id: Player.ai(id: id, name: id, resources: resources),
    }),
    currentPlayerId: 'a',
    turn: turn,
    buildings: [
      Building.create(BuildingType.cityCenter, pos(-10, 0), ownerID: 'a'),
      Building.create(BuildingType.cityCenter, pos(10, 0), ownerID: 'b'),
      Building.create(BuildingType.cityCenter, pos(island, 0), ownerID: 'c'),
    ],
    units: [
      for (var i = 0; i < mine; i++) soldier(-12 + i % 5, 2 + i ~/ 5),
      for (var i = 0; i < theirs; i++) soldier(12 + i % 5, 2 + i ~/ 5, owner: 'b'),
      ...more,
    ],
  );
  return s.copyWith(
      diplomacy: s.diplomacy
          .withRelation('a', 'b', Relation(withB, since: 1))
          .withRelation('a', 'c', Relation(withC, since: 1)));
}

Unit soldier(int x, int y, {String owner = 'a'}) =>
    UnitFactory.createUnit(UnitType.soldierTroop, pos(x, y), ownerID: owner);

final hard = AiDifficulty.hardRules.profile;

/// The status of 'a' and 'b' after the diplomacy of one turn of 'a'.
DiplomaticStatus afterTurn(GameState state) {
  final session = AgentSession(state, 'a');
  DiplomacyModule(session, AiMemory(), hard).run();
  return session.state.diplomacy.status('a', 'b');
}

void main() {
  setUp(() => GameRng.seed(1));
  tearDown(() => AiExperiment.off.clear());

  group('what the army can walk to', () {
    test('an enemy across the water is out of reach, the neighbour borders the army', () {
      final reach = IdleArmy.reachOf(AiView(world(), 'a'), AiMemory());
      expect(reach.complete, isTrue);
      expect(reach.wars, isEmpty);
      expect(reach.shutBorders, {'b'});
      expect(reach.mostlyShut, isTrue);
    });

    test('a neighbour at war is in reach', () {
      final reach = IdleArmy.reachOf(AiView(world(withB: DiplomaticStatus.war), 'a'), AiMemory());
      expect(reach.wars, {'b'});
      expect(reach.shut, 0);
    });

    test('soldiers on a tile of mine that a neighbour encloses are shut in though the others are not', () {
      // (18, 0) is cut off by water on all sides.
      final s = world(
        mine: 5,
        withB: DiplomaticStatus.war,
        more: [for (var i = 0; i < 20; i++) soldier(18, 0)],
        tiles: [
          for (final p in [pos(17, 0), pos(19, 0), pos(18, 1), pos(18, -1)]) Tile(position: p, type: TileType.water),
        ],
      );
      final reach = IdleArmy.reachOf(AiView(s, 'a'), AiMemory());
      expect((reach.army, reach.shut), (25, 20));
      expect(reach.mostlyShut, isTrue);
    });

    test('the attack goes for an enemy that can be walked to', () {
      final s = world(withB: DiplomaticStatus.war);
      expect(IdleArmy.preferReachable(AiView(s, 'a'), AiMemory(), hard, 'c'), 'b');
      expect(IdleArmy.preferReachable(AiView(s, 'a'), AiMemory(), AiDifficulty.easy.profile, 'c'), 'c');
    });
  });

  group('with a runaway to stand against (see coalition_test.dart)', () {
    // c, on its island, has six cities to one of a and of b.
    GameState behindTheLeader() {
      final s = world(more: [for (var i = 0; i < 10; i++) soldier(island, 1, owner: 'c')]);
      return s.copyWith(buildings: [
        ...s.buildings,
        for (final p in [pos(39, -1), pos(39, 1), pos(40, -1), pos(41, -1), pos(41, 1)])
          Building.create(BuildingType.cityCenter, p, ownerID: 'c'),
      ]);
    }

    test('the idle army is not sent against one who trails the same leader', () {
      expect(afterTurn(behindTheLeader()), DiplomaticStatus.peace);
    });

    test('and is not refused a pact as the next one to be attacked', () {
      final answer = DiplomacyModule.prognosis(behindTheLeader(), 'a', 'b', ProposalKind.pact,
          profile: hard, memory: AiMemory()..standsAgainst = ('c', 45));
      expect(answer.yes, isTrue, reason: answer.why);
    });
  });

  group('a war for the idle army', () {
    test('with no enemy in reach a clearly weaker neighbour is attacked', () {
      expect(afterTurn(world()), DiplomaticStatus.war);
    });

    test('at peace with everybody as well', () {
      expect(afterTurn(world(withC: DiplomaticStatus.peace)), DiplomaticStatus.war);
    });

    test('not a neighbour about as strong', () {
      expect(afterTurn(world(theirs: 19)), DiplomaticStatus.peace);
    });

    test('not against a pact', () {
      expect(afterTurn(world(withB: DiplomaticStatus.pact)), DiplomaticStatus.pact);
    });

    test('not without the part switched on', () {
      AiExperiment.off.add('idleArmy');
      expect(afterTurn(world()), DiplomaticStatus.peace);
    });

    test('the longer it stands, the smaller the edge it asks for, never less than an even match', () {
      final view = AiView(world(), 'a');
      String? against(int since, double theirs) =>
          IdleArmy.warTarget(view, AiMemory()..idleSince = since, 100, (_) => theirs);
      expect(against(50, 90), isNull);
      expect(against(50 - 2 * IdleArmy.waitStep, 90), 'b');
      expect(against(-1000, 101), isNull);
    });
  });

  group('soldiers without an enemy in reach', () {
    bool enough(GameState s) => IdleArmy.enoughSoldiers(AiView(s, 'a'), AiMemory(), hard, Posture.calm);

    test('no more once the army is larger than the neighbour justifies', () {
      expect(enough(world(mine: 40)), isTrue);
    });

    test('more while a neighbour at peace has nearly as many', () {
      expect(enough(world(mine: 40, theirs: 35)), isFalse);
    });

    test('more while the enemy can be walked to', () {
      expect(enough(world(mine: 40, withB: DiplomaticStatus.war)), isFalse);
    });
  });

  group('a third country between the army and its war', () {
    /// One row of land: 'a' in the west, 'b' (at peace) across the whole way, 'c' (at war) behind it; with [sea] the
    /// row is cut by water behind 'b' instead.
    GameState corridor({bool sea = false}) {
      // A round in which 'a', the first player, looks for a way out (every fourth).
      final s = world(mine: 0, theirs: 0, turn: 52);
      final map = TileMap(seed: 1).withTiles([
        for (var x = -21; x <= 21; x++)
          for (var y = -3; y <= 3; y++)
            Tile(position: pos(x, y), type: y == 0 && x.abs() <= 20 && !(sea && x == 8) ? TileType.grass : TileType.water),
      ]);
      return s.copyWith(
        map: map,
        buildings: [
          Building.create(BuildingType.cityCenter, pos(-15, 0), ownerID: 'a'),
          Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'b'),
          Building.create(BuildingType.cityCenter, pos(15, 0), ownerID: 'c'),
        ],
        // 'b' is as strong, so no war on it is the way out.
        units: [for (var i = 0; i < 20; i++) ...[soldier(-14, 0), soldier(1, 0, owner: 'b')]],
      );
    }

    test('it asks that country for the right of passage and offers the enemy peace', () {
      final view = AiView(corridor(), 'a');
      expect(IdleArmy.passageFrom(view, AiMemory(), hard), 'b');
      expect(IdleArmy.shutByPeace(view, AiMemory(), hard), ['c']);
      final session = AgentSession(corridor(), 'a');
      DiplomacyModule(session, AiMemory(), hard).run();
      final sent = session.state.diplomacy.proposals.where((p) => p.from == 'a').toList();
      expect(sent.any((p) => p.to == 'b' && (p.terms?.passage ?? false)), isTrue);
      expect(sent.any((p) => p.to == 'c' && p.kind == ProposalKind.peace), isTrue);
    });

    test('neither when the sea is in the way', () {
      final view = AiView(corridor(sea: true), 'a');
      expect(IdleArmy.passageFrom(view, AiMemory(), hard), isNull);
      expect(IdleArmy.shutByPeace(view, AiMemory(), hard), isEmpty);
    });
  });
}
