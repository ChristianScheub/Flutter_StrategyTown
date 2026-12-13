import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// Players a, b, c, d, each with a city far apart, at peace.
GameState world({List<Unit> units = const [], List<Building> extra = const []}) {
  final ids = ['a', 'b', 'c', 'd'];
  return GameState.empty().copyWith(
    playerManager: PlayerManager(players: {
      for (final id in ids) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
    }),
    currentPlayerId: 'a',
    turn: 5,
    buildings: [
      for (var i = 0; i < ids.length; i++)
        Building.create(BuildingType.cityCenter, pos(i * 100, 100), ownerID: ids[i]),
      ...extra,
    ],
    units: units,
  );
}

GameState run(GameState s, GameCommand c) {
  final r = executeCommand(s, c);
  expect(r.ok, isTrue, reason: '${c.type}: ${r.error}');
  return r.state;
}

ActionError? fail(GameState s, GameCommand c) => executeCommand(s, c).error;

GameState rounds(GameState s, int n) {
  for (var i = 0; i < n; i++) {
    s = s.nextTurn();
  }
  return s;
}

void main() {
  setUp(() => GameRng.seed(1));

  group('peace is the start, war is a decision', () {
    test('everybody starts at peace and cannot attack', () {
      final a = UnitFactory.createUnit(UnitType.soldierTroop, pos(0, 0), ownerID: 'a');
      final b = UnitFactory.createUnit(UnitType.soldierTroop, pos(1, 0), ownerID: 'b');
      final s = world(units: [a, b]);
      expect(DiplomacyRules.statusOf(s, 'a', 'b'), DiplomaticStatus.peace);
      expect(CombatRules.canAttack(s, a, b.position), isFalse);
      expect(fail(s, Attack('a', a.id, b.position)), isNotNull);
    });

    test('after a declaration of war they fight', () {
      final a = UnitFactory.createUnit(UnitType.soldierTroop, pos(0, 0), ownerID: 'a');
      final b = UnitFactory.createUnit(UnitType.soldierTroop, pos(1, 0), ownerID: 'b');
      var s = run(world(units: [a, b]), const DeclareWar('a', 'b'));
      expect(DiplomacyRules.atWar(s, 'b', 'a'), isTrue);
      expect(DiplomacyRules.atWar(s, 'a', 'c'), isFalse);
      s = run(s, Attack('a', a.id, b.position));
      expect(s.units.firstWhere((u) => u.id == b.id).currentHealth, lessThan(b.currentHealth));
    });

    test('towers, flak and mines leave players who are not at war alone', () {
      final tower = Building.create(BuildingType.defensiveTower, pos(0, 0), ownerID: 'a') as DefensiveTower;
      final b = UnitFactory.createUnit(UnitType.soldierTroop, pos(1, 0), ownerID: 'b');
      var s = world(units: [b], extra: [tower]);
      expect(tower.performAutoAttack(s).units.single.currentHealth, b.currentHealth);
      s = run(s, const DeclareWar('a', 'b'));
      expect(tower.performAutoAttack(s).units.single.currentHealth, lessThan(b.currentHealth));
    });

    test('walls and buildings of a player at peace still keep a unit out', () {
      final wall = Building.create(BuildingType.wall, pos(1, 0), ownerID: 'b');
      final farm = Building.create(BuildingType.farm, pos(-1, 0), ownerID: 'b');
      final a = UnitFactory.createUnit(UnitType.soldierTroop, pos(0, 0), ownerID: 'a');
      final s = world(units: [a], extra: [wall, farm]);
      final reach = PathFinder.reachable(s, a, 2).keys;
      expect(reach.contains(pos(1, 0)), isFalse);
      expect(reach.contains(pos(-1, 0)), isFalse);
      expect(reach.contains(pos(0, 1)), isTrue);
      // Units of players at peace do not block each other.
      final b = UnitFactory.createUnit(UnitType.soldierTroop, pos(0, 1), ownerID: 'b');
      final s2 = world(units: [a, b]);
      expect(MovementRules.moveUnit(s2, 'a', a.id, pos(0, 1)).ok, isTrue);
    });
  });

  group('peace treaty', () {
    test('needs both sides, and war cannot be declared again for two rounds', () {
      var s = run(world(), const DeclareWar('a', 'b'));
      expect(fail(s, const Propose('a', 'c', ProposalKind.peace)), ActionError.diplomacyInvalid);
      s = run(s, const Propose('a', 'b', ProposalKind.peace));
      expect(DiplomacyRules.atWar(s, 'a', 'b'), isTrue, reason: 'b has not said yes yet');
      s = run(s, const Respond('b', 'a', true));
      expect(DiplomacyRules.statusOf(s, 'a', 'b'), DiplomaticStatus.peace);
      expect(fail(s, const DeclareWar('b', 'a')), ActionError.peaceLock);
      s = rounds(s, 2);
      expect(executeCommand(s, const DeclareWar('b', 'a')).ok, isTrue);
    });

    test('a no leaves the war as it is', () {
      var s = run(world(), const DeclareWar('a', 'b'));
      s = run(s, const Propose('a', 'b', ProposalKind.peace));
      s = run(s, const Respond('b', 'a', false));
      expect(DiplomacyRules.atWar(s, 'a', 'b'), isTrue);
      expect(s.diplomacy.proposals, isEmpty);
    });

    test('an open proposal lapses after a round', () {
      var s = run(world(), const DeclareWar('a', 'b'));
      s = run(s, const Propose('a', 'b', ProposalKind.peace));
      s = rounds(s, 2);
      expect(s.diplomacy.proposals, isEmpty);
      expect(fail(s, const Respond('b', 'a', true)), ActionError.noProposal);
    });
  });

  group('non-aggression pact', () {
    test('holds for ten rounds, cannot be broken by war, then becomes peace', () {
      var s = run(world(), const Propose('a', 'b', ProposalKind.pact));
      s = run(s, const Respond('b', 'a', true));
      expect(DiplomacyRules.statusOf(s, 'a', 'b'), DiplomaticStatus.pact);
      expect(fail(s, const DeclareWar('a', 'b')), ActionError.diplomacyInvalid);
      s = rounds(s, 9);
      expect(DiplomacyRules.statusOf(s, 'a', 'b'), DiplomaticStatus.pact);
      s = rounds(s, 1);
      expect(DiplomacyRules.statusOf(s, 'a', 'b'), DiplomaticStatus.peace);
      expect(executeCommand(s, const DeclareWar('a', 'b')).ok, isTrue, reason: 'no lock after a pact');
    });
  });

  group('alliance', () {
    GameState allied(GameState s, String x, String y) {
      s = run(s, Propose(x, y, ProposalKind.alliance));
      for (final p in [...s.diplomacy.proposals]) {
        s = run(s, Respond(p.to, p.from, true));
      }
      return s;
    }

    test('cannot be left for fifteen rounds; leaving means peace, not war, and a traitor mark', () {
      var s = allied(world(), 'a', 'b');
      expect(DiplomacyRules.statusOf(s, 'a', 'b'), DiplomaticStatus.alliance);
      expect(fail(s, const LeaveAlliance('a')), ActionError.allianceLocked);
      expect(fail(s, const DeclareWar('a', 'b')), ActionError.diplomacyInvalid);
      s = rounds(s, 15);
      s = run(s, const LeaveAlliance('a'));
      expect(DiplomacyRules.statusOf(s, 'a', 'b'), DiplomaticStatus.peace);
      expect(s.diplomacy.traitors, {'a'});
      expect(executeCommand(s, const DeclareWar('a', 'b')).ok, isTrue, reason: 'war is the next, own step');
    });

    test('three players at most; a newcomer needs everybody to agree', () {
      var s = allied(world(), 'a', 'b');
      s = run(s, const Propose('c', 'a', ProposalKind.alliance));
      expect(s.diplomacy.proposals.map((p) => p.to).toSet(), {'a', 'b'});
      s = run(s, const Respond('a', 'c', true));
      expect(DiplomacyRules.statusOf(s, 'c', 'a'), DiplomaticStatus.peace, reason: 'b has not agreed');
      s = run(s, const Respond('b', 'c', true));
      expect(s.diplomacy.groupOf('c'), {'a', 'b', 'c'});
      expect(DiplomacyRules.statusOf(s, 'c', 'b'), DiplomaticStatus.alliance);
      expect(fail(s, const Propose('d', 'a', ProposalKind.alliance)), ActionError.groupTooBig);
    });

    test('no alliance that unites everybody still in the game', () {
      GameState only(GameState s, Set<String> left) => s.copyWith(
            buildings: [for (final b in s.buildings) if (left.contains(b.ownerID)) b],
            units: [for (final u in s.units) if (left.contains(u.ownerID)) u],
          );
      // Two players left: no alliance at all.
      final two = only(world(), {'a', 'b'});
      expect(fail(two, const Propose('a', 'b', ProposalKind.alliance)), ActionError.allianceEndsGame);
      // Three left: a pair may ally, but not the third with them.
      var three = allied(only(world(), {'a', 'b', 'c'}), 'a', 'b');
      expect(three.diplomacy.groupOf('a'), {'a', 'b'});
      expect(fail(three, const Propose('c', 'a', ProposalKind.alliance)), ActionError.allianceEndsGame);
      // Two offers to the same player at once: the second one cannot be taken.
      three = only(world(), {'a', 'b', 'c'});
      three = run(three, const Propose('a', 'c', ProposalKind.alliance));
      three = run(three, const Propose('b', 'c', ProposalKind.alliance));
      three = run(three, const Respond('c', 'a', true));
      expect(executeCommand(three, const Respond('c', 'b', true)).error, ActionError.allianceEndsGame);
      expect(three.isGameOver, isFalse);
    });

    test('one no ends an alliance proposal for everybody', () {
      var s = allied(world(), 'a', 'b');
      s = run(s, const Propose('c', 'a', ProposalKind.alliance));
      s = run(s, const Respond('a', 'c', true));
      s = run(s, const Respond('b', 'c', false));
      expect(s.diplomacy.groupOf('c'), {'c'});
      expect(s.diplomacy.proposals, isEmpty);
    });

    test('someone who leaves a group of three leaves the others allied', () {
      var s = allied(world(), 'a', 'b');
      s = allied(s, 'c', 'a');
      s = rounds(s, 16);
      s = run(s, const LeaveAlliance('c'));
      expect(s.diplomacy.groupOf('a'), {'a', 'b'});
      expect(DiplomacyRules.statusOf(s, 'c', 'a'), DiplomaticStatus.peace);
    });

    test('the game ends when one alliance is left, and it wins together', () {
      var s = allied(world(), 'a', 'b');
      s = allied(s, 'c', 'a');
      expect(s.isGameOver, isFalse, reason: 'd is still in the game');
      // d loses its city.
      s = s.copyWith(buildings: s.buildings.where((b) => b.ownerID != 'd').toList());
      expect(s.isEliminated('d'), isTrue);
      expect(s.isGameOver, isTrue);
      expect(s.winnerIds.toSet(), {'a', 'b', 'c'});
      expect(s.winnerId, isNull);
    });
  });

  group('saving and the command interface', () {
    test('the relations survive a save, and the commands go through JSON', () {
      var s = run(world(), const DeclareWar('a', 'b'));
      s = run(s, const Propose('c', 'd', ProposalKind.pact));
      final back = GameState.fromJson(s.toJson());
      expect(back.diplomacy, s.diplomacy);
      for (final cmd in <GameCommand>[
        const DeclareWar('a', 'b'),
        const Propose('a', 'b', ProposalKind.alliance),
        const Respond('b', 'a', true),
        const LeaveAlliance('a'),
      ]) {
        final decoded = CommandCodec.fromJson(CommandCodec.toJson(cmd));
        expect(decoded.runtimeType, cmd.runtimeType);
        expect(CommandCodec.toJson(decoded), CommandCodec.toJson(cmd));
      }
    });
  });
}
