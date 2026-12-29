import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);
const me = 'ai_player';
const enemy = 'player';

GameState world({List<Unit> units = const [], List<Building> buildings = const []}) {
  final tiles = [
    for (var x = -30; x <= 30; x++)
      for (var y = -10; y <= 10; y++) Tile(position: pos(x, y), type: TileType.grass),
  ];
  return GameState.empty().withEveryoneAtWar().copyWith(
        map: TileMap.generated(seed: 1).withTiles(tiles),
        units: units,
        buildings: [
          ...buildings,
          for (final (i, id) in PlayerManager.withDefaultPlayersAndAI().playerIds.indexed)
            Building.create(BuildingType.cityCenter, pos(-28, 9 - i * 3), ownerID: id),
        ],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: me,
        turn: 30,
      );
}

Unit unit(UnitType t, int x, int y, [String owner = me]) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

Building field(int x, int y) => Building.create(BuildingType.airfield, pos(x, y), ownerID: me);

GameState flown(GameState state, String id) {
  GameRng.seed(1);
  final session = PlayerSession(state, me);
  AirModule(TurnContext.forPlan(session, AiMemory(), AiPlan.decide(AiView(session.state, me), AiMemory(), AiDifficulty.medium.profile))).flyUnit(id);
  return session.real;
}

void main() {
  setUp(() => GameRng.seed(1));

  test('a bomber strikes from its base and stays there', () {
    final bomber = unit(UnitType.bomber, 0, 0);
    final target = unit(UnitType.legionary, 8, 0, enemy);
    final next = flown(world(units: [bomber, target], buildings: [field(0, 0)]), bomber.id);
    expect(GameState.unitById(next.units, bomber.id)!.position, pos(0, 0));
    expect(GameState.unitById(next.units, target.id)?.currentHealth ?? 0, lessThan(target.currentHealth));
  });

  test('a damaged aircraft rests to be repaired', () {
    final plane = unit(UnitType.bomber, 0, 0);
    final hurt = plane.copyWith(combatCapability: plane.combatCapability!.copyWith(currentHealth: 5));
    final state = world(units: [hurt, unit(UnitType.legionary, 8, 0, enemy)], buildings: [field(0, 0)]);
    expect(GameState.unitById(flown(state, hurt.id).units, hurt.id)!.actionsLeft, hurt.actionsLeft);
  });

  test('aircraft leave an airfield that enemy troops come close to', () {
    final plane = unit(UnitType.bomber, 0, 0);
    final state = world(units: [plane, unit(UnitType.legionary, 2, 0, enemy)], buildings: [field(0, 0), field(-10, 0)]);
    expect(GameState.unitById(flown(state, plane.id).units, plane.id)!.position, pos(-10, 0));
  });

  test('a fighter patrols over a city that enemy aircraft come close to', () {
    final fighter = unit(UnitType.fighter, -26, 3);
    final state = world(units: [fighter, unit(UnitType.bomber, -20, 3, enemy)], buildings: [field(-26, 3)]);
    final next = flown(state, fighter.id);
    expect(next.patrols.map((p) => p.unitId), [fighter.id]);
  });

  test('more enemy aircraft call for more air defence', () {
    final few = AiView(world(units: [unit(UnitType.bomber, -26, 6, enemy)]), me);
    final many = AiView(world(units: [for (var i = 0; i < 15; i++) unit(UnitType.bomber, -27 + i % 3, 4 + i ~/ 3, enemy)]), me);
    final little = AirIntel()..note(few), much = AirIntel()..note(many);
    expect(much.flakTowersWanted(many), greaterThan(little.flakTowersWanted(few)));
    expect(much.samLaunchersWanted, greaterThan(little.samLaunchersWanted));
  });

  test('a bomber that struck from out of sight is remembered for ten rounds', () {
    final bomber = unit(UnitType.bomber, 24, 0, enemy);
    final full = unit(UnitType.legionary, 12, 0);
    // Its only unit there falls: nobody is left near.
    final victim = full.copyWith(combatCapability: full.combatCapability!.copyWith(currentHealth: 1));
    final strip = Building.create(BuildingType.airfield, pos(24, 0), ownerID: enemy);
    final before = world(units: [bomber, victim], buildings: [strip]).copyWith(fogOfWar: true, currentPlayerId: enemy);
    final struck = executeCommand(before, AirAttack(enemy, [bomber.id], victim.position));
    expect(struck.ok, isTrue, reason: '${struck.error}');
    AiView seen(int turn) => AiView(Perception.of(struck.state.copyWith(turn: turn), me), me);
    // Its base is out of sight: the player sees neither the bomber nor the airfield, only that it was struck.
    expect(seen(30).visibleEnemyUnits.where((u) => u.isAir), isEmpty);
    final intel = AirIntel()..note(seen(30));
    expect(intel.aircraft, 1);
    expect(intel.airSeen(seen(30)), isTrue);
    expect(intel.threatTo(seen(30), victim.position), isNotNull);
    intel.note(seen(39));
    expect(intel.aircraft, 1);
    intel.note(seen(40));
    expect(intel.aircraft, 0);
    expect(intel.any, isFalse);
  });

  Unit flownWith(GameState state, Unit plane, AiMemory memory) {
    GameRng.seed(1);
    final session = PlayerSession(state, me);
    AirModule(TurnContext.forPlan(session, memory, AiPlan.decide(AiView(session.state, me), AiMemory(), AiDifficulty.medium.profile)))
        .flyUnit(plane.id);
    return GameState.unitById(session.real.units, plane.id)!;
  }

  test('a fighter guards an airfield that a known enemy airfield can reach', () {
    final fighter = unit(UnitType.fighter, -10, 0);
    final theirs = Building.create(BuildingType.airfield, pos(0, 0), ownerID: enemy);
    final state = world(units: [fighter], buildings: [field(-10, 0), theirs]);
    GameRng.seed(1);
    final session = PlayerSession(state, me);
    AirModule(TurnContext.forPlan(session, AiMemory(), AiPlan.decide(AiView(session.state, me), AiMemory(), AiDifficulty.medium.profile)))
        .flyUnit(fighter.id);
    expect(session.real.patrols.map((p) => p.centre), [pos(-10, 0)]);
  });

  test('a fighter guards an own carrier that enemy aircraft come close to', () {
    final sea = [for (var x = 18; x <= 24; x++) Tile(position: pos(x, 8), type: TileType.water)];
    final fighter = unit(UnitType.fighter, 20, 8);
    final base = world(units: [fighter, unit(UnitType.carrier, 20, 8), unit(UnitType.bomber, 24, 0, enemy)]);
    final next = PlayerSession(base.copyWith(map: base.map.withTiles(sea)), me);
    AirModule(TurnContext.forPlan(next, AiMemory(), AiPlan.decide(AiView(next.state, me), AiMemory(), AiDifficulty.medium.profile)))
        .flyUnit(fighter.id);
    expect(next.real.patrols.map((p) => p.centre), [pos(20, 8)]);
  });

  test('a damaged aircraft rests below three quarters while nothing threatens', () {
    final plane = unit(UnitType.bomber, 0, 0);
    final worn = plane.copyWith(
        combatCapability: plane.combatCapability!.copyWith(currentHealth: (plane.maxHealth * 0.6).round()));
    // A target far from home is no threat: it waits. With an enemy at the door it flies.
    final calm = world(units: [worn, unit(UnitType.legionary, 12, 0, enemy)], buildings: [field(0, 0)]);
    expect(flownWith(calm, worn, AiMemory()).actionsLeft, worn.actionsLeft);
    final alarm = world(units: [worn, unit(UnitType.legionary, 6, 0, enemy)], buildings: [field(0, 0)]);
    expect(flownWith(alarm, worn, AiMemory()).actionsLeft, 0);
  });

  GameState hurt(GameState state, Unit u, int health) => state.copyWith(units: [
        for (final o in state.units)
          o.id == u.id ? o.copyWith(combatCapability: o.combatCapability!.copyWith(currentHealth: health)) : o,
      ]);

  Building flakOfEnemy(int x, int y, int level) {
    var flak = Building.create(BuildingType.flakTower, pos(x, y), ownerID: enemy);
    while (flak.level < level) {
      flak = flak.upgrade();
    }
    return flak;
  }

  test('a fighter is not sent on patrol through flak that would shoot it down', () {
    final fighter = unit(UnitType.fighter, -26, 3);
    var state = world(units: [fighter, unit(UnitType.bomber, -20, 3, enemy)], buildings: [field(-26, 3), flakOfEnemy(-27, 5, 15)]);
    state = hurt(state, fighter, fighter.maxHealth ~/ 2 + 1);
    final next = flown(state, fighter.id);
    expect(GameState.unitById(next.units, fighter.id)?.currentHealth, fighter.maxHealth ~/ 2 + 1);
  });

  test('a scout plane leaves a threatened airfield', () {
    final plane = unit(UnitType.scoutPlane, 0, 0);
    final state = world(units: [plane, unit(UnitType.legionary, 2, 0, enemy)], buildings: [field(0, 0), field(-10, 0)]);
    expect(GameState.unitById(flown(state, plane.id).units, plane.id)!.position, pos(-10, 0));
  });

  test('a remembered building that is gone is tried once and does not hide the real targets', () {
    final bomber = unit(UnitType.jetBomber, 0, 0);
    final scout = unit(UnitType.legionary, 14, 0);
    final real = Building.create(BuildingType.barracks, pos(8, 0), ownerID: enemy);
    final ghosts = [for (var i = 0; i < 4; i++) flakOfEnemy(14, i - 1, 1)];
    var state = world(units: [bomber, scout], buildings: [field(0, 0), real, ...ghosts]).copyWith(fogOfWar: true);
    state = FogRules.endOfRound(state, round: state.turn);
    state = state.copyWith(
        units: [bomber], buildings: [for (final b in state.buildings) if (!ghosts.any((g) => g.id == b.id)) b]);
    final memory = AiMemory();
    final session = PlayerSession(state, me);
    AirModule(TurnContext.forPlan(session, memory, AiPlan.decide(AiView(session.state, me), memory, AiDifficulty.medium.profile))).flyUnit(bomber.id);
    expect(session.real.buildings.where((b) => b.id == real.id).firstOrNull?.currentHealth ?? 0, lessThan(real.currentHealth));
  });

  test('an AWACS patrols over the own city nearest the enemy', () {
    final awacs = unit(UnitType.awacs, -26, 3);
    final state = world(units: [awacs], buildings: [field(-26, 3)]);
    final memory = AiMemory();
    final session = PlayerSession(state, me);
    AirModule(TurnContext.forPlan(session, memory, AiPlan.decide(AiView(session.state, me), memory, AiDifficulty.hard.profile))).scout();
    expect(session.real.patrols.map((p) => p.unitId), [awacs.id]);
  });

  test('a loaded transport plane drops next to a city just beyond its radius', () {
    final plane = unit(UnitType.transportPlane, -15, 0);
    final paras = [for (var i = 0; i < 4; i++) unit(UnitType.paratrooper, -15, 0)];
    final city = Building.create(BuildingType.cityCenter, pos(-1, 0), ownerID: enemy); // 14 tiles, radius 12
    var state = world(units: [plane, ...paras, unit(UnitType.legionary, -20, 0)], buildings: [field(-15, 0), city]);
    // A strait shuts the way by land, so that a drop is worth it.
    state = state.copyWith(map: state.map.withTiles([for (var y = -10; y <= 10; y++) Tile(position: pos(-8, y), type: TileType.water)]));
    state = state.copyWith(cargo: {plane.id: [for (final p in paras) p.id]}, buildings: [
      for (final b in state.buildings)
        if (b.ownerID != enemy || b.id == city.id) b,
    ]);
    final memory = AiMemory();
    final session = PlayerSession(state, me);
    final module = AirModule(TurnContext.forPlan(session, memory, AiPlan.decide(AiView(session.state, me), memory, AiDifficulty.hard.profile)));
    module.airlift();
    expect(session.real.cargo[plane.id] ?? const <String>[], isEmpty);
  });

  test('a maritime patrol aircraft patrols where an enemy submarine was seen', () {
    final bomber = unit(UnitType.patrolBomber, 0, 0);
    final state = world(units: [bomber], buildings: [field(0, 0)]);
    Position? patrolOf(AiMemory memory) {
      GameRng.seed(1);
      final session = PlayerSession(state, me);
      AirModule(TurnContext.forPlan(session, memory, AiPlan.decide(AiView(session.state, me), memory, AiDifficulty.hard.profile))).huntSubmarines();
      return session.real.patrols.firstOrNull?.centre;
    }

    expect(patrolOf(AiMemory()), isNull);
    expect(patrolOf(AiMemory()..submarineSeen = (pos(6, 0), 30)), pos(6, 0));
    expect(patrolOf(AiMemory()..submarineSeen = (pos(6, 0), 30 - 60)), isNull, reason: 'long ago');
  });

  test('the patrol goes out before the strikes, so that the submarine it uncovers is attacked in the same turn', () {
    final bombers = [unit(UnitType.patrolBomber, 0, 0), unit(UnitType.patrolBomber, 0, 0)];
    final boat = unit(UnitType.submarine, 6, 0, enemy);
    // (The computer player flies only with its basic economy.)
    var state = world(units: [...bombers, boat], buildings: [
      field(0, 0),
      for (final (i, type) in [BuildingType.farm, BuildingType.lumberCamp, BuildingType.mine].indexed)
        Building.create(type, pos(-20, i * 2), ownerID: me),
    ]);
    state = state.copyWith(map: state.map.withTiles([for (var x = 4; x <= 8; x++) for (var y = -2; y <= 2; y++) Tile(position: pos(x, y), type: TileType.water)]));
    final memory = AiMemory()..submarineSeen = (pos(6, 0), 30);
    GameRng.seed(1);
    final session = PlayerSession(state, me);
    final air = AirModule(TurnContext.forPlan(session, memory, AiPlan.decide(AiView(session.state, me), memory, AiDifficulty.hard.profile)));
    air.fly();
    expect(session.real.patrols, hasLength(1), reason: 'one aircraft is enough to look');
    expect(GameState.unitById(session.real.units, boat.id)?.currentHealth ?? 0, lessThan(boat.currentHealth));
  });

  test('a place where the patrol finds nothing is forgotten', () {
    final memory = AiMemory()..submarineSeen = (pos(6, 0), 30);
    GameRng.seed(1);
    final session = PlayerSession(world(units: [unit(UnitType.patrolBomber, 0, 0)], buildings: [field(0, 0)]), me);
    AirModule(TurnContext.forPlan(session, memory, AiPlan.decide(AiView(session.state, me), memory, AiDifficulty.hard.profile))).huntSubmarines();
    expect(memory.submarineSeen, isNull);
  });
}
