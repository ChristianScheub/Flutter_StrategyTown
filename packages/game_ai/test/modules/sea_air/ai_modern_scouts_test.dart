import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import '../../support/cyber.dart' show planOf;

const me = 'ai_player';

/// The computer player with every technology but the victory, a harbour and an airfield, at peace; water from x = 1 on.
GameState _coast() {
  var map = TileMap(seed: 1);
  for (var x = -20; x <= 20; x++) {
    for (var y = -12; y <= 12; y++) {
      map = map.withTile(Tile(position: Position(x: x, y: y), type: x >= 1 ? TileType.water : TileType.grass));
    }
  }
  final s = GameState.empty().copyWith(
    map: map,
    buildings: [
      // Cities enough to be done with settling.
      for (final y in [-10, -5, 0, 5, 10]) Building.create(BuildingType.cityCenter, Position(x: -3, y: y), ownerID: me),
      for (final (i, type) in const [BuildingType.farm, BuildingType.lumberCamp, BuildingType.mine, BuildingType.library].indexed)
        Building.create(type, Position(x: -5, y: i), ownerID: me),
      Building.create(BuildingType.harbour, const Position(x: 1, y: 0), ownerID: me),
      Building.create(BuildingType.airfield, const Position(x: -6, y: 0), ownerID: me),
      for (final (i, id) in PlayerManager.withDefaultPlayersAndAI().playerIds.where((id) => id != me).indexed)
        Building.create(BuildingType.cityCenter, Position(x: -18, y: 10 - i * 4), ownerID: id),
    ],
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    turn: 60,
    research: {
      me: PlayerResearch(completed: {for (final t in TechTree.standard.technologies) if (t.id != ResearchRules.victoryTech) t.id}),
    },
  );
  var stock = s.getPlayerResources(me);
  for (final r in ResourceType.values) {
    stock = stock.add(r, 30000);
  }
  return s.updatePlayerResources(me, stock);
}

void main() {
  CentralAi.install();
  setUp(() => GameRng.seed(1));

  /// [s] after [rounds] rounds in which the player trains, upgrades and flies, its units rested each time.
  GameState play(GameState s, int rounds) {
    final memory = AiMemory();
    for (var i = 0; i < rounds; i++) {
      final session = PlayerSession(s, me);
      final t = TurnContext.forPlan(session, memory, planOf(s, AiDifficulty.hardRules, memory));
      FleetModule(t).run();
      AirModule(t)
        ..train()
        ..scout();
      UnitUpgradeModule(t).run();
      s = session.state.copyWith(turn: s.turn + 1);
      s = s.copyWith(units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)]);
    }
    return s;
  }

  int count(GameState s, Set<UnitType> types) => s.units.where((u) => u.ownerID == me && types.contains(u.type)).length;

  test('one submarine and one scout are enough, also after they became the newer kind', () {
    const boats = {UnitType.submarine, UnitType.nuclearSubmarine}, scouts = {UnitType.scoutPlane, UnitType.reconDrone};
    final start = _coast();
    final old = start.copyWith(units: [
      UnitFactory.createUnit(UnitType.submarine, const Position(x: 2, y: 0), ownerID: me),
      UnitFactory.createUnit(UnitType.scoutPlane, const Position(x: -6, y: 0), ownerID: me),
    ]);
    for (final s in [start, old]) {
      final end = play(s, 12);
      expect(count(end, boats), 1);
      expect(count(end, scouts), 1);
      expect(count(end, {UnitType.nuclearSubmarine, UnitType.reconDrone}), 2, reason: 'both are the newer kind');
    }
  });

  test('a recon drone scouts like the scout plane', () {
    final drone = UnitFactory.createUnit(UnitType.reconDrone, const Position(x: -6, y: 0), ownerID: me);
    final s = _coast().withEveryoneAtWar().copyWith(units: [drone]);
    final session = PlayerSession(s, me);
    AirModule(TurnContext.forPlan(session, AiMemory(), planOf(s, AiDifficulty.hardRules))).scout();
    expect(session.state.units.single.actionsLeft, lessThan(drone.actionsLeft));
  });
}
