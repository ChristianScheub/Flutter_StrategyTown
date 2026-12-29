import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The AI minimum of the stealth core (arsenal concept 6.5, stage 2, D-14): the covert move at `advanced` and at no other level, the destroyer
/// that a level from `basic` wishes for once it has seen a stealth unit, and the research weights. 'player' is the AI, 'ai_player' its
/// neighbour (a city on an island of an empty sea, its land the diamond of radius 5 round the city).
const me = 'player', other = 'ai_player';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, String owner) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

GameState world({List<Unit> units = const [], List<Building> mine = const [], Set<String> done = const {}, bool war = false}) {
  var map = TileMap(seed: 1);
  for (var x = -20; x <= 20; x++) {
    for (var y = -12; y <= 12; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: x >= -1 && x <= 1 && y >= -1 && y <= 1 ? TileType.grass : TileType.water));
    }
  }
  var s = GameState.empty().copyWith(
    map: map,
    turn: 40,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    units: units,
    buildings: [Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: other), ...mine],
    research: {me: PlayerResearch(completed: done)},
  );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 5000);
  }
  s = s.updatePlayerResources(me, res);
  return war ? s.withEveryoneAtWar() : s;
}

/// The commands that the module issues, in order.
/// A session that writes down every command it is asked about ([Issued.issued]).
PlayerSession recording(GameState real, String playerId) {
  final issued = <GameCommand>[];
  final session = PlayerSession(real, playerId, permits: (session, command) {
    issued.add(command);
    return PlayerSession.usualPermits(session, command);
  });
  _issued[session] = issued;
  return session;
}

final _issued = Expando<List<GameCommand>>();

extension Issued on PlayerSession {
  List<GameCommand> get issued => _issued[this]!;
}

/// A plan in the attack phase against [target] (the fields that the module reads; the rest as the decision for the state gives it).
AiPlan planOf(PlayerSession session, ArsenalSkill skill, {AiPhase phase = AiPhase.attack, String? target = other}) {
  final profile = AiProfile.balanced.copyWith(arsenal: skill);
  final base = AiPlan.decide(AiView(session.state, me), AiMemory(), profile);
  return AiPlan(
    phase: phase,
    posture: base.posture,
    threat: base.threat,
    economyGate: base.economyGate,
    farmsTarget: base.farmsTarget,
    lumberTarget: base.lumberTarget,
    minesTarget: base.minesTarget,
    citiesTarget: base.citiesTarget,
    armyTarget: base.armyTarget,
    barracksTarget: base.barracksTarget,
    foodReserve: base.foodReserve,
    savingForBarracks: base.savingForBarracks,
    targetOwner: target,
    avoidTowers: base.avoidTowers,
    wantsResearch: true,
    profile: profile,
    wantsExpansion: base.wantsExpansion,
    breachId: base.breachId,
  );
}

void main() {
  setUp(() => GameRng.seed(1));

  group('the dial of the skill', () {
    test('only `advanced` crosses covertly, `basic` and `advanced` want detectors, and the levels have the values of 6.5', () {
      expect([for (final s in ArsenalSkill.values) s.crossesCovertly], [false, false, true]);
      expect([for (final s in ArsenalSkill.values) s.wantsDetectors], [false, true, true]);
      expect([for (final l in AiDifficulty.values) if (l.available) l.profile.arsenal.crossesCovertly], [false, false, false, true, true, true]);
    });
  });

  group('the covert move (advanced only)', () {
    test('Very easy, Easy and Medium send no covert move and create no incident: the module does nothing below advanced', () {
      for (final skill in [ArsenalSkill.none, ArsenalSkill.basic]) {
        final sub = unit(UnitType.submarine, -8, 0, me).copyWith(actionsLeft: 24);
        final session = recording(world(units: [sub]), me);
        CovertModule(TurnContext.forPlan(session, AiMemory(), planOf(session, skill))).run();
        expect(session.issued, isEmpty, reason: skill.name);
        expect(session.real.units.single.position, pos(-8, 0));
      }
    });

    test('an advanced AI in the attack phase moves the submarine next to a city of its target with the covert flag, and declares no war', () {
      final sub = unit(UnitType.submarine, -12, 3, me).copyWith(actionsLeft: 24);
      final session = recording(world(units: [sub]), me);
      CovertModule(TurnContext.forPlan(session, AiMemory(), planOf(session, ArsenalSkill.advanced))).run();
      final moves = session.issued.whereType<MoveUnit>().toList();
      expect(moves, hasLength(1));
      expect(moves.single.covert, isTrue);
      final after = session.real.units.single.position;
      expect(after.manhattanDistance(pos(0, 0)), lessThan(Position(x: -12, y: 3).manhattanDistance(pos(0, 0))), reason: 'it came closer to the city');
      expect(Territory.of(session.real).buildingOwnerIdAt(after.x, after.y), isNull, reason: 'never on a building tile');
      expect(DiplomacyRules.atWar(session.real, me, other), isFalse);
      expect(session.issued.whereType<DeclareWar>(), isEmpty);
    });

    test('outside the attack phase it keeps still while a detector that it sees covers the way', () {
      final sub = unit(UnitType.submarine, -12, 3, me).copyWith(actionsLeft: 24);
      final covered = world(units: [sub, unit(UnitType.destroyer, -4, 2, other)]);
      var session = recording(covered, me);
      CovertModule(TurnContext.forPlan(session, AiMemory(), planOf(session, ArsenalSkill.advanced, phase: AiPhase.armUp))).run();
      expect(session.issued.whereType<MoveUnit>(), isEmpty, reason: 'the destroyer is in view and covers the way');
    });

    test('an exposed submarine on closed land walks out of closed land with the flag', () {
      final sub = unit(UnitType.submarine, 2, 1, me).copyWith(actionsLeft: 24);
      var s = StealthRules.expose(world(units: [sub]), [sub.id]);
      final session = recording(s, me);
      expect(TerritoryRules.isClosedAt(s, me, pos(2, 1)), isTrue);
      CovertModule(TurnContext.forPlan(session, AiMemory(), planOf(session, ArsenalSkill.advanced, phase: AiPhase.grow, target: null))).run();
      final move = session.issued.whereType<MoveUnit>().single;
      expect(move.covert, isTrue);
      expect(TerritoryRules.isClosedAt(session.real, me, session.real.units.single.position), isFalse);
    });
  });

  group('what the AI remembers and wishes for', () {
    test('only advanced requests a first covert scout independently of surface fleet demand', () {
      final harbour = Building.create(BuildingType.harbour, pos(-6, 8), ownerID: me);
      final city = Building.create(BuildingType.cityCenter, pos(-8, 8), ownerID: me);
      final real = world(mine: [city, harbour], done: {'naval_mines', 'steel_hulls', 'submarines', 'shipbuilding', 'navigation', 'fishing'});
      for (final skill in ArsenalSkill.values) {
        final session = recording(real, me);
        FleetModule(TurnContext.forPlan(session, AiMemory(), planOf(session, skill, phase: AiPhase.found, target: null))).run();
        final subs = session.issued.whereType<TrainUnit>().where((c) => c.unitType == UnitType.submarine);
        expect(subs.length, skill == ArsenalSkill.advanced ? 1 : 0, reason: skill.name);
        expect(session.real.units.any((u) => u.type == UnitType.submarine), skill == ArsenalSkill.advanced, reason: skill.name);
      }
    });

    test('`stealthSeen` is set when a stealth unit of another player is in the perception, and a destroyer is wished for from basic', () {
      final harbour = Building.create(BuildingType.harbour, pos(-6, 8), ownerID: me);
      final city = Building.create(BuildingType.cityCenter, pos(-8, 8), ownerID: me);
      final real = world(units: [unit(UnitType.submarine, 9, 9, other)], mine: [city, harbour], done: {'naval_mines', 'steel_hulls', 'submarines', 'sonar', 'shipbuilding', 'navigation', 'fishing'});
      final seen = StealthRules.expose(real, [real.units.single.id]);
      for (final skill in ArsenalSkill.values) {
        final mem = AiMemory();
        final session = recording(seen, me);
        final plan = planOf(session, skill, phase: AiPhase.grow, target: null);
        CovertModule(TurnContext.forPlan(session, mem, plan)).note();
        expect(mem.stealthSeen, 40, reason: skill.name);
        FleetModule(TurnContext.forPlan(session, mem, plan)).run();
        final trained = session.issued.whereType<TrainUnit>().map((c) => c.unitType).toList();
        expect(trained.contains(UnitType.destroyer), skill.wantsDetectors, reason: skill.name);
        expect(session.real.units.any((u) => u.type == UnitType.destroyer), skill.wantsDetectors, reason: skill.name);
      }
      // Nothing seen: no destroyer wish.
      final mem = AiMemory();
      final session = recording(real, me);
      FleetModule(TurnContext.forPlan(session, mem, planOf(session, ArsenalSkill.advanced, phase: AiPhase.grow, target: null))).run();
      expect(session.issued.whereType<TrainUnit>().map((c) => c.unitType), isNot(contains(UnitType.destroyer)));
    });

    test('the research wishes: submarines for a level that crosses covertly, sonar and the way to it for a level that has seen a stealth unit', () {
      int wish(ArsenalSkill s, bool seen, String id) => ResearchWishes.covert(s, seen, id);
      const sub = ResearchWishes.wishPlanned, sighted = ResearchWishes.wishSighted, none = ResearchWishes.wishNone;
      expect([for (final s in ArsenalSkill.values) wish(s, false, 'submarines')], [none, none, sub]);
      expect([for (final s in ArsenalSkill.values) wish(s, true, 'submarines')], [none, sighted, sighted]);
      expect([for (final s in ArsenalSkill.values) wish(s, true, 'sonar')], [none, sighted, sighted]);
      expect([for (final s in ArsenalSkill.values) wish(s, false, 'sonar')], [none, none, none]);
      expect(wish(ArsenalSkill.advanced, true, 'naval_mines'), sighted);
      expect(wish(ArsenalSkill.advanced, false, 'tools'), none);
      expect((AiMemory()..stealthSeen = 30).sawStealthRecently(40), isTrue);
      expect((AiMemory()..stealthSeen = 30).sawStealthRecently(90), isFalse);
      expect(AiMemory().sawStealthRecently(40), isFalse);
    });
  });
}
