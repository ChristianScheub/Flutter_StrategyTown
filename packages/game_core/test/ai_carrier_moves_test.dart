import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/air_module.dart';
import 'package:game_core/src/agents/rule_based/carrier_module.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);
const me = 'ai_player';
const enemy = 'player';

/// Sea for y >= 0, land above; the enemy's city stands on the coast at (40, -1).
GameState world(List<Unit> units, {List<Building> buildings = const []}) => GameState.empty().withEveryoneAtWar().copyWith(
      map: TileMap(seed: 1).withTiles([
        for (var x = -10; x <= 50; x++)
          for (var y = -6; y <= 10; y++) Tile(position: pos(x, y), type: y >= 0 ? TileType.water : TileType.grass),
      ]),
      units: units,
      buildings: [
        ...buildings,
        Building.create(BuildingType.cityCenter, pos(-8, -4), ownerID: me),
        Building.create(BuildingType.cityCenter, pos(40, -1), ownerID: enemy),
      ],
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: me,
      turn: 30,
    );

Unit unit(UnitType t, int x, int y, [String owner = me]) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

/// An attack on the enemy, the rest as the decision for the state gives it.
AiPlan attack(AgentSession session) {
  final base = AiPlan.decide(AiView(session.state, me), AiMemory(), AiDifficulty.hard.profile);
  return AiPlan(
    phase: AiPhase.attack,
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
    targetOwner: enemy,
    avoidTowers: base.avoidTowers,
    wantsResearch: true,
    profile: base.profile,
    wantsExpansion: base.wantsExpansion,
    breachId: base.breachId,
  );
}

AgentSession moved(GameState state) {
  GameRng.seed(1);
  final session = AgentSession(state, me);
  CarrierModule(session, attack(session)).run();
  return session;
}

void main() {
  setUp(() => GameRng.seed(1));

  int away(AgentSession s, Unit u) => GameState.unitById(s.real.units, u.id)!.position.manhattanDistance(pos(40, -1));

  test('a carrier is brought toward the target, with its aircraft', () {
    final carrier = unit(UnitType.carrier, 10, 4);
    final fighter = unit(UnitType.fighter, 10, 4);
    final next = moved(world([carrier, fighter]));
    expect(away(next, carrier), lessThan(carrier.position.manhattanDistance(pos(40, -1))));
    expect(GameState.unitById(next.real.units, fighter.id)!.position,
        GameState.unitById(next.real.units, carrier.id)!.position);
  });

  test('it stops where its aircraft reach and goes no nearer', () {
    final fighter = unit(UnitType.fighter, 27, 0);
    final carrier = unit(UnitType.carrier, 27, 0);
    final next = moved(world([carrier, fighter]));
    expect(away(next, carrier), UnitSpecs.of(UnitType.fighter).radius - 1);
  });

  test('it stays behind its ships', () {
    final carrier = unit(UnitType.carrier, 29, 0);
    final ship = unit(UnitType.warship, 30, 0);
    final next = moved(world([carrier, ship, unit(UnitType.fighter, 29, 0)]));
    expect(away(next, carrier), greaterThanOrEqualTo(away(next, ship) + 1));
  });

  test('it does not sail into the reach of enemy ships', () {
    final carrier = unit(UnitType.carrier, 24, 4);
    final theirs = unit(UnitType.warship, 33, 4, enemy);
    final next = moved(world([carrier, theirs]));
    final at = GameState.unitById(next.real.units, carrier.id)!.position;
    expect(at.manhattanDistance(theirs.position), greaterThan(CarrierModule.shipReach));
  });

  test('aircraft relocate forward to a carrier that was brought up', () {
    final bomber = unit(UnitType.bomber, 2, -1);
    final carrier = unit(UnitType.carrier, 20, 0);
    final state = world([bomber, carrier], buildings: [Building.create(BuildingType.airfield, pos(2, -1), ownerID: me)]);
    final session = AgentSession(state, me);
    AirModule(session, attack(session), AiMemory()).flyUnit(bomber.id);
    expect(GameState.unitById(session.real.units, bomber.id)!.position, pos(20, 0));
  });

  test('behind a headland it sails round it instead of back and forth', () {
    final carrier = unit(UnitType.carrier, 5, 1);
    var state = world([carrier, unit(UnitType.fighter, 5, 1)]);
    state = state.copyWith(map: state.map.withTiles([for (var y = 0; y <= 7; y++) Tile(position: pos(8, y), type: TileType.grass)]));
    for (var round = 0; round < 10; round++) {
      final session = moved(state);
      state = session.real.copyWith(units: [for (final u in session.real.units) u.resetActions()], turn: session.real.turn + 1);
    }
    expect(GameState.unitById(state.units, carrier.id)!.position.manhattanDistance(pos(40, -1)), lessThanOrEqualTo(UnitSpecs.of(UnitType.fighter).radius));
  });
}
