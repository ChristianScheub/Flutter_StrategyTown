import 'package:game_core/game_core.dart';
import 'package:game_ai/internals.dart';
import 'package:test/test.dart';

/// Scenarios for the parts the dials switch on (Very hard has them all, Medium only some).
Position pos(int x, int y) => Position(x: x, y: y);
const me = 'ai_player';
const foe = 'player';

Unit unit(UnitType t, int x, int y, {String owner = me, int? health}) {
  var u = UnitFactory.createUnit(t, pos(x, y), ownerID: owner);
  if (health != null) {
    u = u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: health));
  }
  return u;
}

GameState world({List<Building> buildings = const [], List<Unit> units = const [], int turn = 120}) {
  var s = GameState.empty().withEveryoneAtWar().copyWith(
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    turn: turn,
    buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: me),
      Building.create(BuildingType.cityCenter, pos(30, 0), ownerID: foe),
      Building.create(BuildingType.farm, pos(-3, 5), ownerID: me),
      Building.create(BuildingType.lumberCamp, pos(-4, 5), ownerID: me),
      Building.create(BuildingType.mine, pos(-5, 5), ownerID: me),
      ...buildings,
    ],
    units: units,
  );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 3000);
  }
  return s.updatePlayerResources(me, res);
}

AiPlan planOf(GameState s, AiDifficulty level) {
  final mem = AiMemory()..planner.lastPhase = AiPhase.attack.name;
  return AiPlan.decide(AiView(s, me), mem, level.profile);
}

/// [f] with the part [part] of the improved logic switched off.
T without<T>(String part, T Function() f) {
  AiExperiment.off.add(part);
  try {
    return f();
  } finally {
    AiExperiment.off.remove(part);
  }
}

void main() {
  setUp(() => GameRng.seed(1));

  test('Very hard plays every package of the dials; Medium only the cheaper ones', () {
    final veryHard = AiDifficulty.mediumEnhanced.profile, medium = AiDifficulty.medium.profile;
    expect(veryHard.has(AiLevels.playsToWin), isTrue);
    expect(veryHard.coordination, Coordination.full);
    expect(medium.has(AiLevels.playsToWin), isFalse);
    expect(medium.has(AiLevels.strategicArmy), isTrue);
    expect(AiDifficulty.mediumEnhanced.available, isTrue);
    expect(veryHard.handicap, AiLevels.headStartWithSight);
    expect(veryHard.level, AiDifficulty.mediumEnhanced);
    expect(medium.level, AiDifficulty.medium);
    expect(AiDifficulty.byName('mediumEnhanced'), AiDifficulty.mediumEnhanced);
    expect(AiDifficulty.byName('mediumNext'), AiDifficulty.mediumNext);
    expect(AiDifficulty.mediumNext.profile.next, isTrue);
    expect(AiDifficulty.mediumNext.profile.level, AiDifficulty.mediumNext);
    expect(AiDifficulty.mediumNext.available, isFalse);
  });

  group('turn order', () {
    GameState ais(int n, int turn) {
      final players = {
        for (var i = 1; i <= n; i++)
          'ai_$i': Player.ai(id: 'ai_$i', name: 'AI $i', resources: ResourcesCollection.initial()),
      };
      // Everybody owns a city, so nobody counts as out of the game.
      return GameState.empty().copyWith(playerManager: PlayerManager(players: players), turn: turn, buildings: [
        for (var i = 1; i <= n; i++) Building.create(BuildingType.cityCenter, pos(-20 * i, 20), ownerID: 'ai_$i'),
      ]);
    }

    test('of two, the last of a round moves again first in the next one', () {
      // Round 4: ai_1 then ai_2; round 5: ai_2 then ai_1.
      final s = ais(2, 4);
      expect(Tactics.turnsBeforeMyNext(s, 'ai_2'), {'ai_1': 0});
      expect(Tactics.turnsBeforeMyNext(s, 'ai_1'), {'ai_2': 2});
    });

    test('of three, every player counts its own turns', () {
      // Round 3: ai_1, ai_2, ai_3; round 4: ai_2, ai_3, ai_1.
      final s = ais(3, 3);
      expect(Tactics.turnsBeforeMyNext(s, 'ai_1'), {'ai_2': 2, 'ai_3': 2});
      expect(Tactics.turnsBeforeMyNext(s, 'ai_3'), {'ai_1': 0, 'ai_2': 1});
    });

    test('an enemy that moves twice threatens farther, one that does not move not at all', () {
      final s0 = ais(2, 4);
      final mine = unit(UnitType.soldierTroop, 0, 0, owner: 'ai_1');
      final archer = unit(UnitType.archer, 8, 0, owner: 'ai_2');
      final s = s0.withEveryoneAtWar().copyWith(units: [mine, archer]);
      // ai_2 moves twice before ai_1 again: 8 tiles is within walk + reach.
      expect(Tactics(s, 'ai_1').incoming(mine, mine.position), greaterThan(0));
      // ai_1 moves again before ai_2: nothing can hurt it in between.
      final mine2 = unit(UnitType.soldierTroop, 7, 0, owner: 'ai_2');
      final s2 = s0.withEveryoneAtWar().copyWith(units: [mine2, unit(UnitType.archer, 9, 0, owner: 'ai_1')]);
      expect(Tactics(s2, 'ai_2').incoming(mine2, mine2.position), 0);
    });
  });

  group('tactics', () {
    test('damage follows the rules, a hit that kills is worth most', () {
      final s = world();
      final t = Tactics(s, me);
      final archer = unit(UnitType.archer, 0, 0);
      final hurt = unit(UnitType.soldierTroop, 2, 0, owner: foe, health: 5);
      final fresh = unit(UnitType.soldierTroop, 2, 1, owner: foe);
      // The raw damage of the archer on a soldier troop (defence 5), rounded, times the 1.2 of the ranged role against the footman role.
      expect(t.damage(archer, fresh), (((12 * (1 - 5 * 0.05)).round()) * 1.2).roundToDouble());
      expect(t.kills(archer, hurt), isTrue);
      expect(t.attackValue(archer, hurt), greaterThan(t.attackValue(archer, fresh)));
    });

    test('a lone unit waits at the edge of a stronger group instead of walking into its reach', () {
      final soldier = unit(UnitType.soldierTroop, 10, 0);
      final enemies = [
        for (final p in [pos(16, -1), pos(16, 0), pos(16, 1), pos(17, 0)]) unit(UnitType.archer, p.x, p.y, owner: foe),
      ];
      final s = world(units: [soldier, ...enemies]);
      final t = Tactics(s, me);
      final step = t.safeAdvance(soldier, pos(12, 0), pos(30, 0));
      // The planned step is inside the reach of all four archers; where it
      // stops instead, they could do little harm.
      expect(t.incoming(soldier, pos(12, 0)), greaterThanOrEqualTo(Tactics.safeShare * soldier.currentHealth));
      final stop = step ?? soldier.position;
      expect(t.incoming(soldier, stop), lessThan(Tactics.safeShare * soldier.currentHealth));
    });

    test('a unit that stands in reach of a stronger group steps out of it', () {
      final soldier = unit(UnitType.soldierTroop, 2, -4);
      final enemies = [for (var i = 0; i < 5; i++) unit(UnitType.archer, 6 + i % 2, -6 + i, owner: foe)];
      final s = world(units: [soldier, ...enemies]);
      final t = Tactics(s, me);
      expect(t.incoming(soldier, soldier.position), greaterThanOrEqualTo(Tactics.safeShare * soldier.currentHealth));
      final step = t.evade(soldier, pos(0, 0));
      expect(step, isNotNull);
      expect(t.incoming(soldier, step!), lessThan(t.incoming(soldier, soldier.position)));
    });

    test('a strong army advances anyway', () {
      final mine = [for (var i = 0; i < 12; i++) unit(UnitType.soldierTroop, 11 + i % 3, i ~/ 3 - 2)];
      final enemy = unit(UnitType.archer, 18, 0, owner: foe);
      final s = world(units: [...mine, enemy]);
      final t = Tactics(s, me);
      expect(t.safeAdvance(mine.first, pos(13, -2), pos(30, 0)), pos(13, -2));
    });
  });

  test('the army finishes off the wounded enemy rather than scratching a fresh one', () {
    // Enemies at the doorstep: the army defends.
    final archer = unit(UnitType.archer, 2, 0);
    final fresh = unit(UnitType.knight, 4, 0, owner: foe);
    final hurt = unit(UnitType.knight, 2, 3, owner: foe, health: 4);
    final s = world(units: [archer, fresh, hurt]);
    final session = PlayerSession(s, me);
    // (Without the garrison, which would post the archer on the city.)
    without('garrison', () => MilitaryModule(TurnContext.forPlan(session, AiMemory(), planOf(s, AiDifficulty.mediumEnhanced))).run());
    expect(session.state.units.any((u) => u.id == hurt.id), isFalse);
    expect(session.state.units.firstWhere((u) => u.id == fresh.id).currentHealth, fresh.currentHealth);
  });

  test('an army on campaign sends a few units home against raiders, not all and not none', () {
    // A big army stands on the way to the enemy city; two raiders come near home.
    final army = [for (var i = 0; i < 16; i++) unit(UnitType.soldierTroop, 6 + 2 * (i % 4), i ~/ 4 - 6)];
    final raiders = [unit(UnitType.soldierTroop, 3, 3, owner: foe), unit(UnitType.soldierTroop, 4, 3, owner: foe)];
    final s = world(units: [...army, ...raiders]);
    final plan = planOf(s, AiDifficulty.mediumEnhanced);
    expect(plan.phase, AiPhase.attack);
    final session = PlayerSession(s, me);
    MilitaryModule(TurnContext.forPlan(session, AiMemory(), plan)).run();
    int homeward(GameState st) => st.units
        .where((u) => u.ownerID == me && army.any((a) => a.id == u.id))
        .where((u) =>
            u.position.manhattanDistance(pos(3, 3)) <
            army.firstWhere((a) => a.id == u.id).position.manhattanDistance(pos(3, 3)) - 1)
        .length;
    // Without the split the army marches on and leaves the raiders be; with it a few go home.
    final old = PlayerSession(s, me);
    without('allocate', () => MilitaryModule(TurnContext.forPlan(old, AiMemory(), plan)).run());
    expect(homeward(session.state), greaterThan(homeward(old.state)));
    expect(homeward(session.state), greaterThan(0));
    expect(homeward(session.state), lessThan(army.length ~/ 2));
  });

  group('the library', () {
    test('at war a few fighters stay at the library, the rest goes on', () {
      final army = [for (var i = 0; i < 8; i++) unit(UnitType.soldierTroop, 8 + i % 4, -6 + i ~/ 4)];
      final s = world(
        buildings: [Building.create(BuildingType.library, pos(-3, -3), ownerID: me)],
        units: [...army],
      );
      // (Posted at once here; see the next test for when they take post.)
      AiExperiment.off.add('guardNear');
      final session = PlayerSession(s, me);
      try {
        MilitaryModule(TurnContext.forPlan(session, AiMemory(), planOf(s, AiDifficulty.mediumEnhanced))).run();
      } finally {
        AiExperiment.off.remove('guardNear');
      }
      int nearLibrary(GameState st) => st.units
          .where((u) => u.ownerID == me && u.position.manhattanDistance(pos(-3, -3)) <
              army.firstWhere((a) => a.id == u.id).position.manhattanDistance(pos(-3, -3)))
          .length;
      expect(nearLibrary(session.state), MilitaryModule.libraryGuards);
      final old = PlayerSession(s, me);
      without('library', () => MilitaryModule(TurnContext.forPlan(old, AiMemory(), planOf(s, AiDifficulty.mediumEnhanced))).run());
      expect(nearLibrary(old.state), lessThan(MilitaryModule.libraryGuards));
    });

    test('the improved Medium posts the guards only when an enemy comes near the library', () {
      final army = [for (var i = 0; i < 8; i++) unit(UnitType.soldierTroop, 8 + i % 4, -6 + i ~/ 4)];
      final library = Building.create(BuildingType.library, pos(-3, -3), ownerID: me);
      int nearLibrary(GameState st) => st.units
          .where((u) => u.ownerID == me && army.any((a) => a.id == u.id))
          .where((u) => u.position.manhattanDistance(pos(-3, -3)) <
              army.firstWhere((a) => a.id == u.id).position.manhattanDistance(pos(-3, -3)))
          .length;
      int guardsWith(List<Unit> enemies) {
        final s = world(buildings: [library], units: [...army, ...enemies]);
        final session = PlayerSession(s, me);
        MilitaryModule(TurnContext.forPlan(session, AiMemory(), planOf(s, AiDifficulty.mediumEnhanced))).run();
        return nearLibrary(session.state);
      }

      expect(guardsWith(const []), 0);
      expect(guardsWith([unit(UnitType.soldierTroop, -6, -9, owner: foe)]), greaterThan(0));
    });

    test('a tower goes up next to the library', () {
      final s = world(
        buildings: [Building.create(BuildingType.library, pos(-3, -3), ownerID: me)],
        units: [unit(UnitType.architect, -1, -3)],
      );
      int towersAtLibrary(GameState st) => st.buildings
          .where((b) => b.ownerID == me && b.type == BuildingType.defensiveTower && b.position.manhattanDistance(pos(-3, -3)) <= 2)
          .length;
      final session = PlayerSession(s, me);
      DefenceModule(TurnContext.forPlan(session, AiMemory(), planOf(s, AiDifficulty.mediumEnhanced))).run();
      expect(towersAtLibrary(session.state), 1);
      final old = PlayerSession(s, me);
      DefenceModule(TurnContext.forPlan(old, AiMemory(), planOf(s, AiDifficulty.medium))).run();
      expect(towersAtLibrary(old.state), 0);
    });

    test('once its towers stand, walls close the tiles next to the library', () {
      final s = world(
        buildings: [
          Building.create(BuildingType.library, pos(-3, -3), ownerID: me),
          Building.create(BuildingType.defensiveTower, pos(-3, -5), ownerID: me),
          Building.create(BuildingType.defensiveTower, pos(-5, -3), ownerID: me),
        ],
        units: [unit(UnitType.architect, -3, -2)],
      );
      final session = PlayerSession(s, me);
      DefenceModule(TurnContext.forPlan(session, AiMemory(), planOf(s, AiDifficulty.mediumEnhanced))).run();
      expect(session.state.buildings.where((b) => b.type == BuildingType.wall && b.position == pos(-3, -2)), hasLength(1));
    });

    test('with full stores the towers and walls by the library grow past the usual level cap', () {
      final tower = (Building.create(BuildingType.defensiveTower, pos(-3, -5), ownerID: me) as DefensiveTower)
          .copyWith(level: 9);
      var s = world(buildings: [
        Building.create(BuildingType.library, pos(-3, -3), ownerID: me),
        tower,
        Building.create(BuildingType.wall, pos(-3, -2), ownerID: me),
      ]);
      var res = s.getPlayerResources(me);
      for (final t in ResourceType.values) {
        res = res.add(t, 10000000);
      }
      s = s.updatePlayerResources(me, res);
      int level(GameState st) => st.buildings.firstWhere((b) => b.id == tower.id).level;
      int wallLevel(GameState st) => st.buildings.firstWhere((b) => b.type == BuildingType.wall).level;
      final session = PlayerSession(s, me);
      UpgradeModule(TurnContext.forPlan(session, AiMemory(), planOf(s, AiDifficulty.mediumEnhanced))).run();
      expect(level(session.state), greaterThan(9));
      expect(wallLevel(session.state), greaterThan(1));
      final old = PlayerSession(s, me);
      UpgradeModule(TurnContext.forPlan(old, AiMemory(), planOf(s, AiDifficulty.medium))).run();
      expect(level(old.state), 9);
      expect(wallLevel(old.state), 1);
    });

    test('the campaign goes for the enemy library rather than a nearer city', () {
      final army = [for (var i = 0; i < 20; i++) unit(UnitType.soldierTroop, 10 + i % 5, -8 + i ~/ 5)];
      final s = world(
        buildings: [
          Building.create(BuildingType.cityCenter, pos(20, -6), ownerID: foe),
          Building.create(BuildingType.library, pos(33, 2), ownerID: foe),
        ],
        units: army,
      );
      final v = AiView(s, me);
      expect(AiPlan.campaignTargetOf(v, foe), pos(33, 2));
      AiExperiment.off.add('library');
      try {
        expect(AiPlan.campaignTargetOf(v, foe), pos(20, -6));
      } finally {
        AiExperiment.off.remove('library');
      }
    });
  });

  test('after a peace that ended a war, war is not declared again at once unless far stronger', () {
    // Even armies, peace made 4 rounds ago after a long war.
    GameState at(int myArmy) {
      final base = world(
        turn: 200,
        units: [
          for (var i = 0; i < myArmy; i++) unit(UnitType.soldierTroop, -6 + i % 6, -8 + i ~/ 6),
          for (var i = 0; i < 12; i++) unit(UnitType.soldierTroop, 30 + i % 4, 6 + i ~/ 4, owner: foe),
        ],
      );
      return base.copyWith(
          diplomacy: base.diplomacy.withRelation(me, foe, const Relation(DiplomaticStatus.peace, since: 196)));
    }

    bool declares(GameState s, AiDifficulty level) {
      final mem = AiMemory()..lastWarTurn = 195;
      final session = PlayerSession(s, me);
      DiplomacyModule(TurnContext(session, mem, level.profile)).run();
      return DiplomacyRules.atWar(session.state, me, foe);
    }

    expect(declares(at(12), AiDifficulty.medium), isTrue);
    expect(declares(at(12), AiDifficulty.mediumEnhanced), isFalse);
    expect(declares(at(24), AiDifficulty.mediumEnhanced), isTrue);
  });

  test('the improved Medium does not offer peace in a long war it is clearly winning', () {
    // At war for 100 rounds, my army far stronger than what is seen of theirs.
    final base = world(turn: 200, units: [
      for (var i = 0; i < 30; i++) unit(UnitType.soldierTroop, -6 + i % 6, -8 + i ~/ 6),
      for (var i = 0; i < 8; i++) unit(UnitType.soldierTroop, 30 + i % 4, 6 + i ~/ 4, owner: foe),
    ]);
    final s = base.copyWith(
        diplomacy: base.diplomacy.withRelation(me, foe, const Relation(DiplomaticStatus.war, since: 100)));
    bool offersPeace(AiDifficulty level) {
      final session = PlayerSession(s, me);
      DiplomacyModule(TurnContext(session, AiMemory(), level.profile)).run();
      return session.state.diplomacy.proposals.any((p) => p.from == me && p.kind == ProposalKind.peace);
    }

    expect(offersPeace(AiDifficulty.medium), isTrue);
    expect(offersPeace(AiDifficulty.mediumEnhanced), isFalse);
  });

  test('the improved Medium keeps up a long even war while it holds far more land', () {
    // Armies of the same size, at war for 100 rounds; six cities against two.
    final base = world(turn: 200, buildings: [
      for (var i = 1; i <= 5; i++) Building.create(BuildingType.cityCenter, pos(-12 + 6 * i, -12), ownerID: me),
      Building.create(BuildingType.cityCenter, pos(30, 12), ownerID: foe),
    ], units: [
      for (var i = 0; i < 10; i++) unit(UnitType.soldierTroop, -6 + i % 5, -8 + i ~/ 5),
      for (var i = 0; i < 10; i++) unit(UnitType.soldierTroop, 30 + i % 5, 6 + i ~/ 5, owner: foe),
    ]);
    final atWar = base.copyWith(
        diplomacy: base.diplomacy.withRelation(me, foe, const Relation(DiplomaticStatus.war, since: 100)));
    final asked = atWar.copyWith(
        diplomacy: atWar.diplomacy.copyWith(proposals: [const Proposal(foe, me, ProposalKind.peace, 199)]));
    (bool, bool) peace(AiDifficulty level) {
      final offer = PlayerSession(atWar, me);
      DiplomacyModule(TurnContext(offer, AiMemory(), level.profile)).run();
      final answer = PlayerSession(asked, me);
      DiplomacyModule(TurnContext(answer, AiMemory(), level.profile)).run();
      return (
        offer.state.diplomacy.proposals.any((p) => p.from == me && p.kind == ProposalKind.peace),
        answer.state.diplomacy.status(me, foe) == DiplomaticStatus.peace,
      );
    }

    expect(without('holdLead', () => without('lastFoe', () => peace(AiDifficulty.mediumEnhanced))), (true, true));
    expect(peace(AiDifficulty.mediumEnhanced), (false, false));
  });

  test('the improved Medium keeps such a war even with a somewhat smaller army', () {
    final base = world(turn: 200, buildings: [
      for (var i = 1; i <= 5; i++) Building.create(BuildingType.cityCenter, pos(-12 + 6 * i, -12), ownerID: me),
      Building.create(BuildingType.cityCenter, pos(30, 12), ownerID: foe),
    ], units: [
      for (var i = 0; i < 10; i++) unit(UnitType.soldierTroop, -6 + i % 5, -8 + i ~/ 5),
      for (var i = 0; i < 14; i++) unit(UnitType.soldierTroop, 30 + i % 5, 6 + i ~/ 5, owner: foe),
    ]);
    final asked = base.copyWith(
        diplomacy: base.diplomacy
            .withRelation(me, foe, const Relation(DiplomaticStatus.war, since: 100))
            .copyWith(proposals: [const Proposal(foe, me, ProposalKind.peace, 199)]));
    bool accepts(AiDifficulty level) {
      final answer = PlayerSession(asked, me);
      DiplomacyModule(TurnContext(answer, AiMemory(), level.profile)).run();
      return answer.state.diplomacy.status(me, foe) == DiplomaticStatus.peace;
    }

    expect(accepts(AiDifficulty.medium), isTrue);
    expect(accepts(AiDifficulty.mediumEnhanced), isFalse);
  });

  test('the improved Medium gives up booming at war with a stronger army', () {
    final s = world(turn: 50, units: [
      for (var i = 0; i < 10; i++) unit(UnitType.soldierTroop, -6 + i % 5, -8 + i ~/ 5),
      for (var i = 0; i < 14; i++) unit(UnitType.soldierTroop, 8 + i % 5, 6 + i ~/ 5, owner: foe),
    ]);
    Doctrine pick({required bool improved}) =>
        DoctrineChooser.choose(AiView(s, me), AiMemory(), Doctrine.boomer, improved: improved);
    expect(pick(improved: false), Doctrine.boomer);
    expect(pick(improved: true), Doctrine.balanced);
  });

  group('allies', () {
    const ally = 'ally';
    GameState three() {
      final players = {
        for (final id in [me, ally, foe, 'other'])
          id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
      };
      final base = world(units: [
        for (var i = 0; i < 12; i++) unit(UnitType.soldierTroop, -6 + i % 6, -8 + i ~/ 6),
        for (var i = 0; i < 12; i++) unit(UnitType.soldierTroop, -6 + i % 6, 12 + i ~/ 6, owner: ally),
        // In sight, so that I know I am the weaker alone.
        for (var i = 0; i < 16; i++) unit(UnitType.soldierTroop, 6 + i % 4, 2 + i ~/ 4, owner: foe),
        for (var i = 0; i < 12; i++) unit(UnitType.soldierTroop, -40 + i % 4, -36 + i ~/ 4, owner: 'other'),
      ]);
      var d = base.diplomacy
          .withRelation(me, ally, const Relation(DiplomaticStatus.alliance, since: 50))
          .withRelation(me, foe, const Relation(DiplomaticStatus.peace, since: 0))
          .withRelation(ally, foe, const Relation(DiplomaticStatus.war, since: 100))
          .withRelation(me, 'other', const Relation(DiplomaticStatus.peace))
          .withRelation(ally, 'other', const Relation(DiplomaticStatus.peace))
          .withRelation(foe, 'other', const Relation(DiplomaticStatus.peace));
      return base.copyWith(
        playerManager: PlayerManager(players: players),
        diplomacy: d,
        buildings: [
          ...base.buildings,
          Building.create(BuildingType.cityCenter, pos(-6, 20), ownerID: ally),
          // A fourth player, at peace with everyone: the foe is not the last rival.
          Building.create(BuildingType.cityCenter, pos(-40, -40), ownerID: 'other'),
        ],
      );
    }

    test("joins the ally's war against a common enemy when together clearly stronger", () {
      final s = three();
      bool declares(AiDifficulty level) {
        final session = PlayerSession(s, me);
        // A war ended recently: no war out of boredom.
        DiplomacyModule(TurnContext(session, AiMemory()..lastWarTurn = 110, level.profile)).run();
        return DiplomacyRules.atWar(session.state, me, foe);
      }

      expect(declares(AiDifficulty.mediumEnhanced), isTrue);
      expect(declares(AiDifficulty.medium), isFalse);
    });

    test("no pact with the ally's enemy", () {
      final s = three();
      final offered = s.copyWith(
          diplomacy: s.diplomacy.copyWith(proposals: [const Proposal(foe, me, ProposalKind.pact, 119)]));
      bool accepts(AiDifficulty level) {
        final session = PlayerSession(offered, me);
        DiplomacyModule(TurnContext(session, AiMemory(), level.profile)).run();
        return session.state.diplomacy.status(me, foe) == DiplomaticStatus.pact;
      }

      expect(accepts(AiDifficulty.mediumEnhanced), isFalse);
    });
  });

  test('after heavy losses the improved Medium still strikes back at raiders it clearly outweighs', () {
    // A big army at home, two enemy raiders close to my city, the rest of the
    // enemy army in sight and far weaker than mine; earlier attacks went badly.
    final army = [for (var i = 0; i < 30; i++) unit(UnitType.soldierTroop, -6 + i % 6, -8 + i ~/ 6)];
    final raiders = [unit(UnitType.soldierTroop, 3, 2, owner: foe), unit(UnitType.soldierTroop, 4, 2, owner: foe)];
    final rest = [for (var i = 0; i < 12; i++) unit(UnitType.soldierTroop, -6 + i % 6, -13 + i ~/ 6, owner: foe)];
    final s = world(units: [...army, ...raiders, ...rest]);
    AiPhase phase(AiDifficulty level) {
      final mem = AiMemory()
        ..planner.lastPhase = AiPhase.defend.name
        ..attackPenalty = 3.0;
      return AiPlan.decide(AiView(s, me), mem, level.profile).phase;
    }

    expect(phase(AiDifficulty.medium), AiPhase.defend);
    expect(phase(AiDifficulty.mediumEnhanced), AiPhase.attack);
  });

  test('the improved Medium gathers its defence where the strongest attack stands, not at a lone raider', () {
    // A lone raider by the home city, a strong attack on the second city; the
    // army stands between the two.
    final second = Building.create(BuildingType.cityCenter, pos(-14, 0), ownerID: me);
    final raider = unit(UnitType.soldierTroop, 1, 1, owner: foe);
    final attack = [for (var i = 0; i < 16; i++) unit(UnitType.soldierTroop, -17 + i % 6, 4 + i ~/ 6, owner: foe)];
    final army = [for (var i = 0; i < 24; i++) unit(UnitType.soldierTroop, -8 + i % 6, -10 + i ~/ 6)];
    final s = world(buildings: [second], units: [raider, ...attack, ...army]);
    int closer(AiDifficulty level) {
      final plan = AiPlan.decide(
          AiView(s, me),
          AiMemory()
            ..planner.lastPhase = AiPhase.defend.name
            ..attackPenalty = 3.0,
          level.profile);
      expect(plan.phase, AiPhase.defend);
      final session = PlayerSession(s, me);
      MilitaryModule(TurnContext.forPlan(session, AiMemory(), plan)).run();
      return session.state.units
          .where((u) => army.any((a) => a.id == u.id))
          .where((u) => u.position.manhattanDistance(pos(-14, 3)) <
              army.firstWhere((a) => a.id == u.id).position.manhattanDistance(pos(-14, 3)))
          .length;
    }

    final enhanced = closer(AiDifficulty.mediumEnhanced);
    final old = closer(AiDifficulty.medium);
    expect(enhanced, greaterThan(old));
    expect(enhanced, greaterThan(army.length ~/ 2));
  });

  test('the improved Medium finds the way round a mountain range to the attack it defends against', () {
    // An attack on my second city; the defender stands north of a mountain
    // range that only ends near my home city.
    final second = Building.create(BuildingType.cityCenter, pos(-14, 0), ownerID: me);
    final attack = [for (var i = 0; i < 6; i++) unit(UnitType.soldierTroop, -16 + i % 3, 5 + i ~/ 3, owner: foe)];
    final defender = unit(UnitType.soldierTroop, -14, -8);
    var s = world(buildings: [second], units: [...attack, defender]);
    var map = s.map;
    for (var x = -30; x <= 6; x++) {
      for (var y = -14; y <= 10; y++) {
        map = map.withTile(Tile(position: pos(x, y), type: y == -7 && x <= -2 ? TileType.mountain : TileType.grass));
      }
    }
    s = s.copyWith(map: map);
    Position after(AiDifficulty level) {
      final plan = AiPlan.decide(
          AiView(s, me),
          AiMemory()
            ..planner.lastPhase = AiPhase.defend.name
            ..attackPenalty = 3.0,
          level.profile);
      expect(plan.phase, AiPhase.defend);
      final session = PlayerSession(s, me);
      MilitaryModule(TurnContext.forPlan(session, AiMemory(), plan)).run();
      return session.state.units.firstWhere((u) => u.id == defender.id).position;
    }

    expect(without('rally', () => after(AiDifficulty.mediumEnhanced)), defender.position);
    expect(after(AiDifficulty.mediumEnhanced), isNot(defender.position));
  });

  test('the improved Medium does not call off an attack under way at the first bad sight', () {
    // Under way against a rival whose army has just come into sight and is
    // too strong for an attack to be started now.
    final s = world(turn: 200, units: [
      for (var i = 0; i < 20; i++) unit(UnitType.soldierTroop, 10 + i % 5, 2 + i ~/ 5),
      for (var i = 0; i < 30; i++) unit(UnitType.soldierTroop, 22 + i % 6, 2 + i ~/ 6, owner: foe),
    ]);
    List<AiPhase> rounds(AiDifficulty level) {
      final mem = AiMemory()
        ..planner.lastPhase = AiPhase.attack.name
        ..planner.phaseSince = 150;
      return [for (var i = 0; i < 4; i++) AiPlan.decide(AiView(s, me), mem, level.profile).phase];
    }

    expect(without('stickyAttack', () => rounds(AiDifficulty.mediumEnhanced)).first, isNot(AiPhase.attack));
    final next = rounds(AiDifficulty.mediumEnhanced);
    expect(next.take(AiPlan.stickyRounds - 1), everyElement(AiPhase.attack));
    expect(next.last, isNot(AiPhase.attack));
  });

  test('the improved Medium remembers a rival army that went out of sight', () {
    final seen = world(turn: 200, units: [
      for (var i = 0; i < 20; i++) unit(UnitType.soldierTroop, 10 + i % 5, 2 + i ~/ 5),
      for (var i = 0; i < 30; i++) unit(UnitType.soldierTroop, 22 + i % 6, 2 + i ~/ 6, owner: foe),
    ]);
    final gone = world(turn: 201, units: [
      for (var i = 0; i < 20; i++) unit(UnitType.soldierTroop, 10 + i % 5, 2 + i ~/ 5),
    ]);
    bool readyAfter(AiDifficulty level) {
      final mem = AiMemory()..planner.lastPhase = AiPhase.armUp.name;
      AiPlan.decide(AiView(seen, me), mem, level.profile);
      return AiPlan.decide(AiView(gone, me), mem, level.profile).attackReady;
    }

    expect(without('remember', () => readyAfter(AiDifficulty.mediumEnhanced)), isTrue);
    expect(readyAfter(AiDifficulty.mediumEnhanced), isFalse);
  });

  test('the improved Medium goes on settling while the enemy is only at a farm in the field', () {
    GameState at(int y) => world(buildings: [
      Building.create(BuildingType.farm, pos(0, 12), ownerID: me),
      Building.create(BuildingType.farm, pos(1, 12), ownerID: me),
    ], units: [
      for (var i = 0; i < 3; i++) unit(UnitType.soldierTroop, i, y, owner: foe),
    ]);
    int settlersTrained(GameState s, AiDifficulty level) {
      final plan = planOf(s, level);
      expect(plan.phase, AiPhase.defend);
      final session = PlayerSession(s, me);
      TrainingModule(TurnContext.forPlan(session, AiMemory(), plan)).run();
      return session.state.units.where((u) => u.ownerID == me && u.type == UnitType.settler).length;
    }

    // Enemies at the farm, far from the city: no fight at the doorstep.
    final field = at(16);
    expect(planOf(field, AiDifficulty.mediumEnhanced).doorstep, isFalse);
    expect(without('settleInWar', () => settlersTrained(field, AiDifficulty.mediumEnhanced)), 0);
    expect(settlersTrained(field, AiDifficulty.mediumEnhanced), 1);
    // Enemies close to the city: the settling stops as before.
    final doorstep = at(4);
    expect(planOf(doorstep, AiDifficulty.mediumEnhanced).doorstep, isTrue);
    expect(settlersTrained(doorstep, AiDifficulty.mediumEnhanced), 0);
  });

  test('the improved Medium keeps its campaign city while the army marches', () {
    GameState armyAt(int x, int y) => world(buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 30), ownerID: foe),
    ], units: [
      for (var i = 0; i < 20; i++) unit(UnitType.soldierTroop, x, y),
    ]);
    // On the way the army stands nearer the second city than the first.
    final start = armyAt(15, 13);
    final later = armyAt(13, 15);
    Position? goalLater(AiDifficulty level) {
      final mem = AiMemory()..planner.lastPhase = AiPhase.attack.name;
      final first = AiPlan.decide(AiView(start, me), mem, level.profile).campaignTarget;
      expect(first, pos(30, 0));
      return AiPlan.decide(AiView(later, me), mem, level.profile).campaignTarget;
    }

    expect(without('stickyCampaign', () => goalLater(AiDifficulty.mediumEnhanced)), pos(0, 30));
    expect(goalLater(AiDifficulty.mediumEnhanced), pos(30, 0));
  });

  test('the improved Medium keeps its army near the size of the largest rival army it has seen', () {
    final s = world(units: [
      for (var i = 0; i < 9; i++) unit(UnitType.soldierTroop, 20, -12 + 3 * i),
      for (var i = 0; i < 150; i++) unit(UnitType.soldierTroop, 23 + i % 6, -12 + i ~/ 6, owner: foe),
    ]);
    final enhanced = without('matchArmy', () => planOf(s, AiDifficulty.mediumEnhanced)).armyTarget;
    final next = planOf(s, AiDifficulty.mediumEnhanced).armyTarget;
    expect(enhanced, lessThan(120));
    expect(next, greaterThanOrEqualTo(120));
  });

  test('the improved Medium takes a tower in breach before the city, and leaves a high one it cannot break alone', () {
    Building tower(int health) {
      final t = Building.create(BuildingType.defensiveTower, pos(28, 1), ownerID: foe).copyWith(level: 20);
      return t.copyWith(maxHealth: 5000, currentHealth: health);
    }

    final soldier = unit(UnitType.soldierTroop, 29, 1);
    Building after(Building t, AiDifficulty level) {
      final s = world(buildings: [t], units: [soldier]);
      final session = PlayerSession(s, me);
      final plan = planOf(s, level);
      MilitaryModule(TurnContext.forPlan(session, AiMemory(), plan)).run();
      return session.state.buildings.firstWhere((b) => b.id == t.id);
    }

    // In breach (health below a quarter): the soldier takes it over, at half the levels.
    final breached = tower(900);
    final taken = after(breached, AiDifficulty.mediumEnhanced);
    expect(taken.ownerID, me);
    expect(taken.level, 10);
    // Not in breach, and a lone soldier cannot break it: it is left alone (health untouched).
    final whole = tower(4000);
    final left = after(whole, AiDifficulty.mediumEnhanced);
    expect(left.ownerID, foe);
    expect(left.currentHealth, 4000);
  });

  Building raised(int level, Position at, String owner) {
    var b = Building.create(BuildingType.defensiveTower, at, ownerID: owner);
    while (b.level < level) {
      b = b.upgrade();
    }
    return b;
  }

  test('the improved Medium breaks a tower with cannons and takes it with a soldier', () {
    final tower = raised(10, pos(28, 1), foe);
    final units = [
      for (var i = 0; i < 14; i++) unit(UnitType.cannon, 26 + i % 2, -1 + i ~/ 2),
      unit(UnitType.soldierTroop, 27, 1),
    ];
    final s = world(buildings: [tower], units: units);
    final session = PlayerSession(s, me);
    final plan = planOf(s, AiDifficulty.mediumEnhanced);
    MilitaryModule(TurnContext.forPlan(session, AiMemory(), plan)).run();
    final after = session.state.buildings.where((b) => b.id == tower.id).firstOrNull;
    // The cannons wore it down (gone, or the soldier took it, or at least hurt it).
    expect(after == null || after.ownerID == me || after.currentHealth < tower.currentHealth, isTrue);
    expect(session.state.units.where((u) => u.type == UnitType.cannon && u.position.manhattanDistance(tower.position) <= 4), isNotEmpty);
    final view = AiView(s, me);
    expect(view.canBreak(tower), isTrue);
    expect(view.roundsToBreach(tower), lessThanOrEqualTo(2));
  });

  test('the estimate of a siege: rounds to breach from the army damage against the repair of a tenth a round', () {
    final t = raised(25, pos(28, 1), foe);
    final few = world(buildings: [t], units: [for (var i = 0; i < 20; i++) unit(UnitType.cannon, 26, i - 10)]);
    final many = world(buildings: [t], units: [for (var i = 0; i < 80; i++) unit(UnitType.cannon, 26 + i % 3, i ~/ 3 - 10)]);
    // 20 cannons: 1400 a round against a repair of 1192 and 8900 to go: too slow.
    expect(AiView(few, me).canBreak(t), isFalse);
    // 80 cannons: 5600 a round, a few rounds (the tower fells units meanwhile, but not a third of them).
    expect(AiView(many, me).roundsToBreach(t), lessThanOrEqualTo(3));
    expect(AiView(many, me).siegeUnitsFor(t, UnitType.cannon), inInclusiveRange(30, 30), reason: 'beyond what the training asks for');
    final small = raised(8, pos(28, 1), foe);
    expect(AiView(world(buildings: [small]), me).siegeUnitsFor(small, UnitType.cannon), inInclusiveRange(2, 6));
  });

  test('computer players do not stall in front of towers: an army with cannons breaks a tower and takes it from the breach', () {
    // A city of the foe with two towers (level 8) next to it, repaired a tenth a round and firing every round.
    final towers = [raised(8, pos(28, 1), foe), raised(8, pos(28, -2), foe)];
    final units = [
      for (var i = 0; i < 30; i++) unit(UnitType.soldierTroop, 16 + i % 6, -3 + i ~/ 6),
      for (var i = 0; i < 24; i++) unit(UnitType.cannon, 14 + i % 6, -4 + i ~/ 6),
    ];
    var s = world(buildings: towers, units: units);
    // A field to march over (the empty world has no land to walk on).
    var map = s.map;
    for (var x = -2; x <= 40; x++) {
      for (var y = -12; y <= 12; y++) {
        map = map.withTile(Tile(position: pos(x, y), type: TileType.grass, hasBuilding: s.buildings.any((b) => b.position == pos(x, y))));
      }
    }
    s = s.copyWith(map: map);
    var firstGone = -1;
    for (var round = 1; round <= 25; round++) {
      final session = PlayerSession(s, me);
      final plan = planOf(s, AiDifficulty.mediumEnhanced);
      MilitaryModule(TurnContext.forPlan(session, AiMemory(), plan)).run();
      s = session.state;
      // The foe's turn: its towers fire, it repairs a tenth, my units get their actions back.
      for (final t in s.buildings.where((b) => b.ownerID == foe && b.type == BuildingType.defensiveTower).toList()) {
        s = (s.buildings.firstWhere((b) => b.id == t.id) as DefensiveTower).performAutoAttack(s);
      }
      s = s.copyWith(buildings: [
        for (final b in s.buildings)
          b.ownerID == foe && b.type == BuildingType.defensiveTower
              ? b.copyWith(currentHealth: (b.currentHealth + (b.maxHealth * 0.1).ceil()).clamp(0, b.maxHealth))
              : b
      ], units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)]);
      final left = s.buildings.where((b) => b.ownerID == foe && b.type == BuildingType.defensiveTower).length;
      if (left < 2 && firstGone < 0) firstGone = round;
    }
    expect(firstGone, inInclusiveRange(1, 15), reason: 'a tower fell (gone, or taken from a breach) within 15 rounds');
    expect(s.buildings.where((b) => b.type == BuildingType.defensiveTower && b.ownerID == me || b.type == BuildingType.cityCenter && b.ownerID == me && b.position == pos(30, 0)), isNotEmpty);
    expect(s.units.where((u) => u.ownerID == me && u.isCombatUnit).length, greaterThan(10));
  });

  test('computer players do not stall in front of cities: cannons break the city and a soldier takes it from the breach', () {
    final city = Building.create(BuildingType.cityCenter, pos(28, 1), ownerID: foe).copyWith(level: 6);
    final units = [
      for (var i = 0; i < 16; i++) unit(UnitType.soldierTroop, 16 + i % 6, -3 + i ~/ 6),
      for (var i = 0; i < 12; i++) unit(UnitType.cannon, 14 + i % 6, -4 + i ~/ 6),
    ];
    var s = world(buildings: [city], units: units);
    var map = s.map;
    for (var x = -2; x <= 40; x++) {
      for (var y = -12; y <= 12; y++) {
        map = map.withTile(Tile(position: pos(x, y), type: TileType.grass, hasBuilding: s.buildings.any((b) => b.position == pos(x, y))));
      }
    }
    s = s.copyWith(map: map);
    var taken = -1;
    for (var round = 1; round <= 25 && taken < 0; round++) {
      final session = PlayerSession(s, me);
      final plan = planOf(s, AiDifficulty.mediumEnhanced);
      MilitaryModule(TurnContext.forPlan(session, AiMemory(), plan)).run();
      s = session.state;
      // The foe repairs a tenth a round; my units get their actions back.
      s = s.copyWith(buildings: [
        for (final b in s.buildings)
          b.ownerID == foe && b.type == BuildingType.cityCenter
              ? b.copyWith(currentHealth: (b.currentHealth + (b.maxHealth * 0.1).ceil()).clamp(0, b.maxHealth))
              : b
      ], units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)]);
      if (s.buildings.any((b) => b.id == city.id && b.ownerID == me)) taken = round;
    }
    expect(taken, inInclusiveRange(1, 25), reason: 'the city was taken within 25 rounds');
    final held = s.buildings.firstWhere((b) => b.id == city.id);
    expect(held.level, 3);
    final record = s.events.captures.where((c) => c.cityId == city.id).single;
    expect((record.taker, record.oldLevel, record.newLevel), (me, 6, 3));
  });

  test('the improved Medium garrisons a threatened tower of its own', () {
    final mine = Building.create(BuildingType.defensiveTower, pos(4, 4), ownerID: me).copyWith(level: 6);
    final guards = [for (var i = 0; i < 6; i++) unit(UnitType.soldierTroop, 4 + i % 2, 6 + i ~/ 2)];
    final raider = unit(UnitType.soldierTroop, 8, 4, owner: foe);
    final s = world(buildings: [mine], units: [...guards, raider]);
    int onTower(bool on) {
      final session = PlayerSession(s, me);
      final plan = planOf(s, AiDifficulty.mediumEnhanced);
      void run() => MilitaryModule(TurnContext.forPlan(session, AiMemory(), plan)).run();
      on ? run() : without('towerGarrison', run);
      return session.state.units.where((u) => u.ownerID == me && u.position == mine.position).length;
    }

    expect(onTower(true), greaterThan(0));
    expect(onTower(false), 0);
  });

  test('the improved Medium gathers at the edge of the towers before it goes in', () {
    final tower = Building.create(BuildingType.defensiveTower, pos(29, 0), ownerID: foe).copyWith(level: 10);
    // Each one step outside the tower's reach.
    final front = [
      unit(UnitType.soldierTroop, 25, -2),
      unit(UnitType.soldierTroop, 25, 2),
      unit(UnitType.soldierTroop, 24, -1),
      unit(UnitType.soldierTroop, 24, 1),
    ];
    final back = [for (var i = 0; i < 40; i++) unit(UnitType.soldierTroop, i % 8 - 4, 8 + i ~/ 8)];
    final s = world(buildings: [tower], units: [...front, ...back]);
    int inReach(AiDifficulty level) {
      final plan = planOf(s, level);
      expect(plan.phase, AiPhase.attack);
      final session = PlayerSession(s, me);
      MilitaryModule(TurnContext.forPlan(session, AiMemory(), plan)).run();
      return session.state.units
          .where((u) => front.any((f) => f.id == u.id) && u.position.manhattanDistance(tower.position) <= 5)
          .length;
    }

    expect(without('staging', () => inReach(AiDifficulty.mediumEnhanced)), greaterThan(0));
    expect(inReach(AiDifficulty.mediumEnhanced), 0);
  });

  test('the improved Medium puts a fighter on a city an enemy could take', () {
    final raider = unit(UnitType.soldierTroop, 4, 0, owner: foe);
    final mine = unit(UnitType.soldierTroop, 0, 2);
    final s = world(units: [raider, mine]);
    (Position?, String) after(AiDifficulty level) {
      final session = PlayerSession(s, me);
      MilitaryModule(TurnContext.forPlan(session, AiMemory(), planOf(s, level))).run();
      final onCity = session.state.units.where((u) => u.position == pos(0, 0)).firstOrNull;
      // The raider walks up and strikes the city.
      final enemy = PlayerSession(session.state.copyWith(currentPlayerId: foe), foe);
      final r = GameState.unitById(enemy.state.units, raider.id);
      if (r != null) {
        for (final p in [pos(1, 0), pos(0, 1), pos(-1, 0), pos(0, -1)]) {
          if (enemy.move(r.id, p)) break;
        }
        enemy.attack(r.id, pos(0, 0));
      }
      final city = enemy.state.buildings.firstWhere((b) => b.position == pos(0, 0));
      return (onCity?.position, city.ownerID);
    }

    expect(without('garrison', () => after(AiDifficulty.mediumEnhanced)).$1, isNot(pos(0, 0)));
    expect(after(AiDifficulty.mediumEnhanced), (pos(0, 0), me));
  });

  test('the improved Medium attacks while the enemy army only stands out at its farms', () {
    // Five raiders by the farms (far from the city), a big army of mine.
    final raiders = [for (var i = 0; i < 5; i++) unit(UnitType.soldierTroop, -6 + i, 9, owner: foe)];
    final army = [for (var i = 0; i < 48; i++) unit(UnitType.soldierTroop, 14 + i % 8, -3 + i ~/ 8)];
    // As many defend the enemy city: not twice as strong, no attack the usual way.
    final home = [for (var i = 0; i < 36; i++) unit(UnitType.soldierTroop, 24 + i % 5, -3 + i ~/ 5, owner: foe)];
    final s = world(units: [...raiders, ...army, ...home]);
    expect(without('fieldWar', () => planOf(s, AiDifficulty.mediumEnhanced)).phase, AiPhase.defend);
    expect(planOf(s, AiDifficulty.mediumEnhanced).phase, AiPhase.attack);
    // At the city's door it defends.
    final close = world(units: [for (final r in raiders) r.copyWith(position: pos(r.position.x + 4, 2)), ...army, ...home]);
    expect(planOf(close, AiDifficulty.mediumEnhanced).phase, AiPhase.defend);
  });

  test('the improved Medium builds a siege tower among its army and raises it above the enemy tower', () {
    final enemy = Building.create(BuildingType.defensiveTower, pos(28, 1), ownerID: foe).copyWith(level: 20);
    final architect = unit(UnitType.architect, 23, 1);
    final home = unit(UnitType.architect, -1, -1);
    // The army in the tower's reach, far more than its shots, and more behind.
    final army = [
      for (var i = 0; i < 20; i++) unit(UnitType.soldierTroop, 23 + i % 5, const [-3, -2, 4, 5][i ~/ 5]),
      for (var i = 0; i < 30; i++) unit(UnitType.soldierTroop, 14 + i % 6, -2 + i ~/ 6),
    ];
    // A tower only goes up where it touches land of an own city, tower or fortress, and nobody builds on land of the enemy
    // tower (4 tiles for a level 20 tower): an own fortress holds the front, the siege tower stands between its land and the
    // enemy's, 5 tiles from the enemy tower.
    final front = Building.create(BuildingType.fortress, pos(19, 1), ownerID: me);
    var s = world(buildings: [front, enemy], units: [architect, home, ...army]);
    // Open grass between the army and the tower.
    var map = s.map;
    for (var x = 13; x <= 27; x++) {
      for (var y = -4; y <= 6; y++) {
        map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
      }
    }
    s = s.copyWith(map: map);
    var res = s.getPlayerResources(me);
    for (final t in ResourceType.values) {
      res = res.add(t, 1000000000);
    }
    s = s.updatePlayerResources(me, res);
    Position? walkedTo;
    List<Building> siegeTowers(AiDifficulty level) {
      final mem = AiMemory()..planner.lastPhase = AiPhase.attack.name;
      final plan = AiPlan.decide(AiView(s, me), mem, level.profile);
      expect(plan.phase, AiPhase.attack);
      final session = PlayerSession(s, me);
      final siege = SiegeModule(TurnContext.forPlan(session, mem, plan))..claim();
      siege.run();
      walkedTo = GameState.unitById(session.state.units, architect.id)?.position;
      return session.state.buildings
          .where((b) => b.ownerID == me && b.type == BuildingType.defensiveTower)
          .toList();
    }

    final built = siegeTowers(AiDifficulty.mediumEnhanced);
    expect(built, hasLength(1));
    expect(built.single.position.manhattanDistance(enemy.position), lessThanOrEqualTo(5));
    expect(built.single.level, greaterThan(enemy.level));
    // From two tiles away it walks onto a site (and builds next turn).
    final keep = s;
    s = s.copyWith(units: [architect.copyWith(position: pos(21, 1)), home, ...army]);
    expect(siegeTowers(AiDifficulty.mediumEnhanced), isEmpty);
    expect(walkedTo!.manhattanDistance(enemy.position), lessThanOrEqualTo(5));
    s = keep;
    // Without the army around, no tower is built (it would be shot down).
    s = s.copyWith(units: [architect, home]);
    expect(siegeTowers(AiDifficulty.mediumEnhanced), isEmpty);
  });

  test('the improved Medium sends a crew of architects to the siege', () {
    final enemy = Building.create(BuildingType.defensiveTower, pos(28, 1), ownerID: foe).copyWith(level: 20);
    final architects = [unit(UnitType.architect, 23, 1), unit(UnitType.architect, 20, 0), unit(UnitType.architect, -1, -1)];
    final army = [
      for (var i = 0; i < 20; i++) unit(UnitType.soldierTroop, 23 + i % 5, const [-3, -2, 4, 5][i ~/ 5]),
      for (var i = 0; i < 30; i++) unit(UnitType.soldierTroop, 14 + i % 6, -2 + i ~/ 6),
    ];
    var s = world(buildings: [enemy], units: [...architects, ...army]);
    int crew(AiDifficulty level) {
      final mem = AiMemory()..planner.lastPhase = AiPhase.attack.name;
      final plan = AiPlan.decide(AiView(s, me), mem, level.profile);
      SiegeModule(TurnContext.forPlan(PlayerSession(s, me), mem, plan)).claim();
      return mem.siegeArchitects.length;
    }

    expect(without('siegeCrew', () => crew(AiDifficulty.mediumEnhanced)), 1);
    expect(crew(AiDifficulty.mediumEnhanced), 2);
    // With a fourth architect the bigger crew takes three; one stays at home.
    s = world(buildings: [enemy], units: [...architects, unit(UnitType.architect, 21, 2), ...army]);
    expect(without('siegeMore', () => crew(AiDifficulty.mediumEnhanced)), 2);
    expect(crew(AiDifficulty.mediumEnhanced), 3);
  });

  test('the improved Medium wants more than ten cities in a long game', () {
    final s = world(turn: 300);
    expect(planOf(s, AiDifficulty.medium).citiesTarget, lessThanOrEqualTo(10));
    expect(planOf(s, AiDifficulty.mediumEnhanced).citiesTarget, greaterThan(10));
  });

  test('a high-level farm gets a tower of its own', () {
    final farm = Building.create(BuildingType.farm, pos(-2, -4), ownerID: me).copyWith(level: 12);
    final s = world(buildings: [farm], units: [unit(UnitType.architect, -1, -3)]);
    int towersByFarm(GameState st) => st.buildings
        .where((b) => b.type == BuildingType.defensiveTower && b.position.manhattanDistance(farm.position) <= 3)
        .length;
    final session = PlayerSession(s, me);
    DefenceModule(TurnContext.forPlan(session, AiMemory(), planOf(s, AiDifficulty.mediumEnhanced))).run();
    expect(towersByFarm(session.state), 1);
    final old = PlayerSession(s, me);
    DefenceModule(TurnContext.forPlan(old, AiMemory(), planOf(s, AiDifficulty.medium))).run();
    expect(towersByFarm(old.state), 0);
  });

  group('the market', () {
    GameState rich({required int food, required int iron, List<Building> extra = const [], List<Unit> units = const []}) {
      var s = world(
          buildings: [
            Building.create(BuildingType.library, pos(-2, -2), ownerID: me),
            Building.create(BuildingType.university, pos(-3, -2), ownerID: me),
            Building.create(BuildingType.university, pos(-4, -2), ownerID: me),
            ...extra,
          ],
          units: units);
      s = s.copyWith(research: {...s.research, me: PlayerResearch(completed: {'trade', 'writing', 'tools'})});
      var res = s.getPlayerResources(me);
      res = res.subtractMultiple({
        ResourceType.food: res.getAmount(ResourceType.food),
        ResourceType.iron: res.getAmount(ResourceType.iron),
      }).add(ResourceType.food, food).add(ResourceType.iron, iron);
      return s.updatePlayerResources(me, res);
    }

    test('idle food is turned into iron, and what is short is bought first', () {
      final market = Building.create(BuildingType.market, pos(2, -3), ownerID: me);
      final s = rich(food: 100000, iron: 10, extra: [market]);
      final session = PlayerSession(s, me);
      TradeModule(TurnContext(session, AiMemory(), AiProfile.balanced)).run();
      final res = session.state.getPlayerResources(me);
      expect(res.getAmount(ResourceType.iron), greaterThan(10000));
      // Enough food stays for a good while of upkeep and training.
      expect(res.getAmount(ResourceType.food), greaterThanOrEqualTo(4 * TradeModule.target(ResourceType.food, 1)));
    });

    test('nothing is sold below twice its wanted stock, and short food is bought', () {
      final market = Building.create(BuildingType.market, pos(2, -3), ownerID: me);
      final s = rich(food: 1500, iron: 10, extra: [market]);
      final session = PlayerSession(s, me);
      TradeModule(TurnContext(session, AiMemory(), AiProfile.balanced)).run();
      final res = session.state.getPlayerResources(me);
      expect(res.getAmount(ResourceType.food), greaterThan(1500));
      expect(res.getAmount(ResourceType.iron), greaterThan(10));
      for (final t in [ResourceType.wood, ResourceType.stone]) {
        expect(res.getAmount(t), greaterThanOrEqualTo(2 * TradeModule.target(t, 1)));
      }
    });

    test('every level that researches builds a market once trade is known', () {
      bool builds(AiDifficulty level) {
        final architect = unit(UnitType.architect, 1, -1);
        final s = rich(food: 50000, iron: 500, units: [architect]);
        final session = PlayerSession(s, me);
        final mem = AiMemory();
        for (var round = 0; round < 6; round++) {
          ResearchModule(TurnContext.forPlan(session, mem, AiPlan.decide(AiView(session.state, me), mem, level.profile))).run();
          session.state = session.state.copyWith(units: session.state.units.map((u) => u.resetActions()).toList());
        }
        return session.state.buildings.any((b) => b.type == BuildingType.market);
      }

      expect(builds(AiDifficulty.mediumEnhanced), isTrue);
      expect(builds(AiDifficulty.easy), isTrue);
      expect(without('trade', () => builds(AiDifficulty.easy)), isFalse);
    });
  });

  GameState rich(GameState s) {
    var res = s.getPlayerResources(me);
    for (final t in ResourceType.values) {
      res = res.add(t, 100000000);
    }
    return s.updatePlayerResources(me, res);
  }

  test('the improved Medium raises a new tower at once to the level of the others', () {
    final old = [
      for (var i = 0; i < 3; i++)
        Building.create(BuildingType.defensiveTower, pos(-6 + i, -6), ownerID: me).copyWith(level: 30),
    ];
    final fresh = Building.create(BuildingType.defensiveTower, pos(2, -3), ownerID: me);
    final s = rich(world(buildings: [...old, fresh]));
    int level(AiDifficulty d) {
      final session = PlayerSession(s, me);
      UpgradeModule(TurnContext.forPlan(session, AiMemory(), planOf(s, d))).run();
      return session.state.buildings.firstWhere((b) => b.id == fresh.id).level;
    }

    expect(without('holdCities', () => level(AiDifficulty.mediumEnhanced)), lessThan(15));
    expect(level(AiDifficulty.mediumEnhanced), greaterThanOrEqualTo(27));
  });

  test('the improved Medium gives a city at the front more towers once the stores are full', () {
    final towers = [
      for (final p in [pos(2, 0), pos(0, 2), pos(-2, 0)]) Building.create(BuildingType.defensiveTower, p, ownerID: me),
    ];
    // An enemy city 12 tiles away.
    final s = rich(world(
      buildings: [...towers, Building.create(BuildingType.cityCenter, pos(12, 0), ownerID: foe)],
      units: [unit(UnitType.architect, 2, -1)],
    ));
    int towersNow(AiDifficulty d) {
      final session = PlayerSession(s, me);
      DefenceModule(TurnContext.forPlan(session, AiMemory(), planOf(s, d))).run();
      return session.state.buildings
          .where((b) => b.ownerID == me && b.type == BuildingType.defensiveTower && b.position.manhattanDistance(pos(0, 0)) <= 4)
          .length;
    }

    expect(without('holdCities', () => towersNow(AiDifficulty.mediumEnhanced)), 3);
    expect(towersNow(AiDifficulty.mediumEnhanced), 4);
  });

  test('a bomber of the improved Medium hits an enemy unit instead of a tower it cannot hurt', () {
    final field = Building.create(BuildingType.airfield, pos(5, 0), ownerID: me);
    final bomber = unit(UnitType.bomber, 5, 0);
    final tower = raised(30, pos(9, 0), foe);
    final soldier = unit(UnitType.soldierTroop, 8, 2, owner: foe);
    final s = world(buildings: [field, tower], units: [bomber, soldier]);
    (int, int) hit(AiDifficulty d) {
      final session = PlayerSession(s, me);
      AirModule(TurnContext.forPlan(session, AiMemory(), planOf(s, d))).flyUnit(bomber.id);
      final t = session.state.buildings.firstWhere((b) => b.id == tower.id);
      final u = session.state.units.firstWhere((x) => x.id == soldier.id);
      return (tower.currentHealth - t.currentHealth, soldier.currentHealth - u.currentHealth);
    }

    final old = without('airPower', () => hit(AiDifficulty.mediumEnhanced));
    // The old logic spends the attack on the tower (a scratch at most).
    expect(old.$2, 0);
    expect(old.$1, greaterThan(0));
    final next = hit(AiDifficulty.mediumEnhanced);
    expect(next.$2, greaterThan(0));
  });

  test('the improved Medium wants more than sixteen cities in a long game', () {
    final s = world(turn: 450);
    expect(planOf(s, AiDifficulty.mediumEnhanced).citiesTarget, greaterThan(16));
    expect(planOf(s, AiDifficulty.medium).citiesTarget, lessThanOrEqualTo(16));
    expect(without('expandMax', () => planOf(s, AiDifficulty.mediumEnhanced)).citiesTarget, lessThanOrEqualTo(16));
  });

  test('the improved Medium makes no peace with its last rival in an even war', () {
    // Two players left, even armies, at war for 100 rounds; the rival asks for peace.
    final base = world(turn: 200, units: [
      for (var i = 0; i < 12; i++) unit(UnitType.soldierTroop, -6 + i % 6, -8 + i ~/ 6),
      for (var i = 0; i < 12; i++) unit(UnitType.soldierTroop, 30 + i % 4, 6 + i ~/ 4, owner: foe),
    ]);
    final atWar = base.copyWith(
        diplomacy: base.diplomacy.withRelation(me, foe, const Relation(DiplomaticStatus.war, since: 100)));
    final asked = atWar.copyWith(
        diplomacy: atWar.diplomacy.copyWith(proposals: [const Proposal(foe, me, ProposalKind.peace, 199)]));
    (bool, bool) peace(AiDifficulty level) {
      final offer = PlayerSession(atWar, me);
      DiplomacyModule(TurnContext(offer, AiMemory(), level.profile)).run();
      final answer = PlayerSession(asked, me);
      DiplomacyModule(TurnContext(answer, AiMemory(), level.profile)).run();
      return (
        offer.state.diplomacy.proposals.any((p) => p.from == me && p.kind == ProposalKind.peace),
        answer.state.diplomacy.status(me, foe) == DiplomaticStatus.peace,
      );
    }

    expect(peace(AiDifficulty.medium), (true, true));
    expect(without('lastFoe', () => peace(AiDifficulty.mediumEnhanced)), (true, true));
    expect(peace(AiDifficulty.mediumEnhanced), (false, false));
  });

  test('the improved Medium wants more than thirty cities late in a long game', () {
    final s = world(turn: 800);
    expect(without('expandAll', () => planOf(s, AiDifficulty.mediumEnhanced)).citiesTarget, 30);
    expect(planOf(s, AiDifficulty.mediumEnhanced).citiesTarget, greaterThan(30));
  });

  test('the next logic wants more than fifty cities very late in a long game', () {
    final s = world(turn: 1000);
    expect(planOf(s, AiDifficulty.mediumEnhanced).citiesTarget, 50);
    expect(without('expandHuge', () => planOf(s, AiDifficulty.mediumNext)).citiesTarget, 50);
    expect(planOf(s, AiDifficulty.mediumNext).citiesTarget, greaterThan(50));
  });
}
