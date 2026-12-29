import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// A city that does not defend itself is taken, however weak the soldiers: a city centre does not shoot, so waiting next to
/// it gains nothing. The world: grass from x -20 to 20 in a ring of water, 'a' (played by the computer) with its soldiers
/// next to the city of 'b', the two at war.
Position pos(int x, int y) => Position(x: x, y: y);

/// The owner of the city of 'b' after [rounds] rounds of 'a' (null: the city is gone), and its health.
(String?, int) cityAfter({required AiProfile profile, int soldiers = 12, List<Building> more = const [], int rounds = 15}) {
  final map = TileMap(seed: 1).withTiles([
    for (var x = -21; x <= 21; x++)
      for (var y = -11; y <= 11; y++)
        Tile(position: pos(x, y), type: x.abs() <= 20 && y.abs() <= 10 ? TileType.grass : TileType.water),
  ]);
  final city = Building.create(BuildingType.cityCenter, pos(12, 0), ownerID: 'b');
  var state = GameState.empty().copyWith(
    map: map,
    playerManager: PlayerManager(players: {
      for (final id in ['a', 'b']) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
    }),
    currentPlayerId: 'a',
    turn: 50,
    buildings: [
      Building.create(BuildingType.cityCenter, pos(-15, 0), ownerID: 'a'),
      city,
      // A second city, far off, so that the fall of the first does not end the game.
      Building.create(BuildingType.cityCenter, pos(19, 9), ownerID: 'b'),
      ...more,
    ],
    units: [
      for (var i = 0; i < soldiers; i++)
        UnitFactory.createUnit(UnitType.soldierTroop, pos(9 + i % 3, -2 + i ~/ 3), ownerID: 'a'),
    ],
  );
  state = state.copyWith(diplomacy: state.diplomacy.withRelation('a', 'b', Relation(DiplomaticStatus.war, since: 1)));
  var rich = ResourcesCollection.initial();
  for (final type in ResourceType.values) {
    rich = rich.add(type, 100000);
  }
  final agent = RuleBasedAgent(profile: profile);
  for (var round = 0; round < rounds; round++) {
    state = state.copyWith(
        playerManager: PlayerManager(players: {
      for (final e in state.playerManager.players.entries) e.key: e.value.copyWith(resources: rich),
    }));
    final session = PlayerSession(state, 'a');
    agent.playTurn(session, AiDirective.free);
    state = session.real;
    final now = state.buildings.where((b) => b.id == city.id).firstOrNull;
    if (now == null || now.ownerID != 'b') break;
    do {
      state = state.nextTurn();
    } while (state.currentPlayerId != 'a');
  }
  final left = state.buildings.where((b) => b.id == city.id).firstOrNull;
  return (left?.ownerID, left is CityCenter ? left.currentHealth : 0);
}

void main() {
  setUp(() => GameRng.seed(1));
  tearDown(() => AiExperiment.off.clear());

  final hard = AiDifficulty.hardRules.profile;

  test('soldiers that need more than five rounds still take an undefended city', () {
    expect(cityAfter(profile: hard).$1, isNot('b'));
  });

  test('without the part of the logic they stand next to it', () {
    AiExperiment.off.add('openCity');
    expect(cityAfter(profile: hard), ('b', 200));
  });

  test('a city covered by a tower is still left to the siege', () {
    final tower = Building.create(BuildingType.defensiveTower, pos(14, 0), ownerID: 'b');
    expect(cityAfter(profile: hard, more: [tower]), ('b', 200));
  });
}
