import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/diplomacy_module.dart';
import 'package:game_core/src/agents/rule_based/military_module.dart';
import 'package:test/test.dart';

/// Scenarios for the improvements on trial that are to end wars: cities taken
/// are held, the army goes for several cities at once and stays on one rival.
Position pos(int x, int y) => Position(x: x, y: y);
const me = 'ai_player';
const foe = 'player';

Unit unit(UnitType t, int x, int y, {String owner = me}) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

GameState world({List<Building> buildings = const [], List<Unit> units = const [], int turn = 200}) {
  var s = GameState.empty().withEveryoneAtWar().copyWith(
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    turn: turn,
    buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: me),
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

AiPlan planOf(GameState s, AiMemory mem) {
  mem.lastPhase = AiPhase.attack.name;
  return AiPlan.decide(AiView(s, me), mem, AiDifficulty.mediumEnhanced.profile);
}

/// [f] with the improvements on trial [names] played by me (none: without them).
T trying<T>(Set<String> names, T Function() f) {
  AiExperiment.fogTrial
    ..clear()
    ..add(me);
  AiExperiment.trialOnly
    ..clear()
    ..addAll(names.isEmpty ? {'none'} : names);
  try {
    return f();
  } finally {
    AiExperiment.fogTrial.clear();
    AiExperiment.trialOnly.clear();
  }
}

void main() {
  setUp(() => GameRng.seed(1));

  group('a city taken is held', () {
    // A knight next to an empty enemy city, the rest of the enemy far away.
    GameState next() => world(
          buildings: [
            Building.create(BuildingType.cityCenter, pos(10, 0), ownerID: foe),
            Building.create(BuildingType.cityCenter, pos(30, 0), ownerID: foe),
          ],
          units: [
            for (var i = 0; i < 8; i++) unit(UnitType.knight, 9, i - 4),
            unit(UnitType.knight, 26, 0, owner: foe),
          ],
        );

    Building cityAt(GameState s, Position p) =>
        s.buildings.firstWhere((b) => b.type == BuildingType.cityCenter && b.position == p);

    test('the fighter walks into the city it takes and stands on it', () {
      for (final on in [false, true]) {
        final s = next();
        final session = AgentSession(s, me);
        final mem = AiMemory();
        trying(on ? {'walkIn'} : {}, () => MilitaryModule(session, mem, planOf(s, mem)).run());
        expect(cityAt(session.state, pos(10, 0)).ownerID, me);
        final held = session.state.units.any((u) => u.ownerID == me && u.position == pos(10, 0));
        expect(held, on, reason: on ? 'walked in' : 'taken by a blow from next to it');
      }
    });

    test('a city just taken keeps a fighter on it while an enemy is near', () {
      // The city at (10, 0) became mine this turn; an enemy knight is 5 tiles
      // away, my army stands next to the city.
      final s = world(
        buildings: [
          Building.create(BuildingType.cityCenter, pos(10, 0), ownerID: me),
          Building.create(BuildingType.cityCenter, pos(30, 0), ownerID: foe),
        ],
        units: [
          for (var i = 0; i < 8; i++) unit(UnitType.knight, 9, i - 4),
          unit(UnitType.knight, 15, 0, owner: foe),
        ],
      );
      final home = s.buildings.firstWhere((b) => b.position == pos(0, 0));
      for (final on in [false, true]) {
        final session = AgentSession(s, me);
        final mem = AiMemory()..cityIds = {home.id};
        trying(on ? {'holdTaken'} : {}, () => MilitaryModule(session, mem, planOf(s, mem)).run());
        final held = session.state.units.any((u) => u.ownerID == me && u.position == pos(10, 0));
        if (on) expect(held, isTrue);
      }
    });
  });

  test('a big army goes for several cities of the rival at once', () {
    final s = world(
      buildings: [
        Building.create(BuildingType.cityCenter, pos(14, -16), ownerID: foe),
        Building.create(BuildingType.cityCenter, pos(14, 16), ownerID: foe),
        Building.create(BuildingType.cityCenter, pos(40, 0), ownerID: foe),
      ],
      units: [
        for (var i = 0; i < 48; i++) unit(UnitType.knight, 8 + i % 6, i ~/ 6 - 4),
        unit(UnitType.knight, 40, 1, owner: foe),
      ],
    );
    Set<Position> goals(bool on) {
      final session = AgentSession(s, me);
      final mem = AiMemory();
      final plan = planOf(s, mem);
      expect(plan.phase, AiPhase.attack);
      trying(on ? {'multiFront'} : {}, () => MilitaryModule(session, mem, plan).run());
      // Which of the two near cities each fighter heads for.
      final out = <Position>{};
      const a = Position(x: 14, y: -16), b = Position(x: 14, y: 16);
      for (final u in session.state.units.where((u) => u.ownerID == me && u.isCombatUnit)) {
        final before = s.units.firstWhere((x) => x.id == u.id).position;
        final toA = before.manhattanDistance(a) - u.position.manhattanDistance(a);
        final toB = before.manhattanDistance(b) - u.position.manhattanDistance(b);
        if (toA > toB + 1) out.add(a);
        if (toB > toA + 1) out.add(b);
      }
      return out;
    }

    expect(goals(false), hasLength(1));
    expect(goals(true), hasLength(2));
  });

  group('one rival at a time', () {
    const other = 'other';
    const ally = 'friend';

    GameState four({required DiplomaticStatus withOther}) {
      final players = {
        for (final id in [me, foe, other, ally]) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
      };
      Diplomacy relations(Diplomacy d) => d
          .withRelation(me, foe, const Relation(DiplomaticStatus.war, since: 100))
          .withRelation(me, ally, const Relation(DiplomaticStatus.alliance, since: 50))
          .withRelation(ally, other, const Relation(DiplomaticStatus.war, since: 100))
          .withRelation(me, other, Relation(withOther, since: 100))
          .withRelation(foe, other, const Relation(DiplomaticStatus.peace))
          .withRelation(foe, ally, const Relation(DiplomaticStatus.peace));
      final base = world(
        buildings: [
          Building.create(BuildingType.cityCenter, pos(25, 0), ownerID: foe),
          Building.create(BuildingType.cityCenter, pos(-28, 0), ownerID: other),
          Building.create(BuildingType.cityCenter, pos(0, 30), ownerID: ally),
        ],
        units: [
          for (var i = 0; i < 30; i++) unit(UnitType.knight, i % 6 - 3, i ~/ 6 + 2),
          for (var i = 0; i < 30; i++) unit(UnitType.knight, i % 6 - 3, 28 + i ~/ 6, owner: ally),
          unit(UnitType.knight, 25, 1, owner: foe),
          unit(UnitType.knight, -28, 1, owner: other),
        ],
      );
      return base.copyWith(playerManager: PlayerManager(players: players), diplomacy: relations(base.diplomacy));
    }

    test("at war with one enemy, the ally's enemy is taken on too", () {
      final s = four(withOther: DiplomaticStatus.peace);
      bool declares(bool on) {
        final session = AgentSession(s, me);
        trying(on ? {'joinAlly'} : {}, () => DiplomacyModule(session, AiMemory(), AiDifficulty.mediumEnhanced.profile).run());
        return DiplomacyRules.atWar(session.state, me, other);
      }

      expect(declares(false), isFalse);
      expect(declares(true), isTrue);
    });

    test('the army goes for the enemy the ally fights, and stays on the rival it fights', () {
      final s = four(withOther: DiplomaticStatus.war);
      String? target(Set<String> on, {String? last}) {
        final mem = AiMemory()..warTarget = last;
        return trying(on, () => planOf(s, mem).targetOwner);
      }

      // As weak and a little farther: the ally's enemy first all the same.
      expect(target({}), foe);
      expect(target({'focus'}), other);
      // The rival already under attack stays the target.
      expect(target({'stickyFoe'}, last: foe), foe);
      expect(target({'stickyFoe'}, last: other), other);
    });
  });
}
