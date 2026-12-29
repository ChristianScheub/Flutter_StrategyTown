// A side that is nothing but an army (no city, no settler): told so by its directive it judges from where the army
// stands, else it storms to take a city, as in the free game.
import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

const me = 'ai_player';

Position pos(int x, int y) => Position(x: x, y: y);

Unit _unit(UnitType type, int x, int y, [String owner = me]) => UnitFactory.createUnit(type, pos(x, y), ownerID: owner);

/// Four soldiers of mine round (0, 0) and two enemies without a city: the player near by, another far off.
GameState _world({List<Unit> more = const [], List<Building> buildings = const []}) {
  var map = TileMap(seed: 1);
  for (var x = -10; x <= 30; x++) {
    for (var y = -10; y <= 10; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
    }
  }
  return GameState.empty().withEveryoneAtWar().copyWith(
    map: map,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    turn: 30,
    units: [
      for (var i = 0; i < 4; i++) _unit(UnitType.soldierTroop, i, 0),
      _unit(UnitType.soldierTroop, 8, 0, 'player'),
      ...more,
    ],
    buildings: buildings,
  );
}

AiPlan _plan(GameState s, {required bool fieldArmy}) =>
    AiPlan.decide(AiView(s, me), AiMemory(), AiDifficulty.hardRules.profile, fieldArmy: fieldArmy);

void main() {
  setUp(() => GameRng.seed(1));

  test('it weighs strength and knows whom it is against, instead of looking for a city to take', () {
    final state = _world();
    expect(AiView(state, me).fieldArmy, isTrue);
    expect(_plan(state, fieldArmy: false).phase, AiPhase.found);
    final plan = _plan(state, fieldArmy: true);
    expect(plan.phase, isNot(AiPhase.found));
    expect(plan.targetOwner, 'player');
  });

  test('a side that may not expand wants no new city, so it trains no settler', () {
    final state = _world(buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 3), ownerID: me),
      Building.create(BuildingType.farm, pos(1, 3), ownerID: me),
      Building.create(BuildingType.farm, pos(2, 3), ownerID: me),
    ]);
    final rich = state.updatePlayerResources(me, state.getPlayerResources(me).add(ResourceType.food, 2000));
    bool wants(bool mayExpand) =>
        AiPlan.decide(AiView(rich, me), AiMemory(), AiDifficulty.hardRules.profile, mayExpand: mayExpand).wantsExpansion;
    expect(wants(true), isTrue);
    expect(wants(false), isFalse);
  });

  test('the nearest enemy of the army counts, with or without a city', () {
    final view = AiView(_world(), me);
    expect(view.weakestNeighbour(), isNull, reason: 'measured from cities of which there are none');
    expect(view.weakestNeighbour(fromArmy: true), 'player');
  });

  test('a settler, a city or no army at all, and it is no field army', () {
    expect(AiView(_world(more: [_unit(UnitType.settler, 0, 2)]), me).fieldArmy, isFalse);
    final city = Building.create(BuildingType.cityCenter, pos(0, 3), ownerID: me);
    expect(AiView(_world(buildings: [city]), me).fieldArmy, isFalse);
    final unarmed = _world().copyWith(units: [_unit(UnitType.soldierTroop, 8, 0, 'player')]);
    expect(AiView(unarmed, me).fieldArmy, isFalse);
  });
}
