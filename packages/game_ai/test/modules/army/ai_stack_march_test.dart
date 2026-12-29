import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Units of one kind on one tile do as the first of them did ('stackMarch'). The world: grass from x -20 to 20, 'a'
/// (played by the computer) with a stack of soldiers far from the city of 'b', the two at war.
Position pos(int x, int y) => Position(x: x, y: y);

/// Where the soldiers of 'a' stand after one turn.
List<Position> afterOneTurn() {
  GameRng.seed(1);
  final map = TileMap(seed: 1).withTiles([
    for (var x = -21; x <= 21; x++)
      for (var y = -11; y <= 11; y++)
        Tile(position: pos(x, y), type: x.abs() <= 20 && y.abs() <= 10 ? TileType.grass : TileType.water),
  ]);
  var state = GameState.empty().copyWith(
    map: map,
    playerManager: PlayerManager(players: {
      for (final id in ['a', 'b']) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
    }),
    currentPlayerId: 'a',
    turn: 50,
    buildings: [
      Building.create(BuildingType.cityCenter, pos(-15, 0), ownerID: 'a'),
      Building.create(BuildingType.cityCenter, pos(16, 0), ownerID: 'b'),
    ],
    units: [
      for (var i = 0; i < 8; i++) UnitFactory.createUnit(UnitType.soldierTroop, pos(-5, 2), ownerID: 'a'),
    ],
  );
  state = state.copyWith(diplomacy: state.diplomacy.withRelation('a', 'b', Relation(DiplomaticStatus.war, since: 1)));
  final session = PlayerSession(state, 'a');
  RuleBasedAgent(profile: AiDifficulty.hardRules.profile).playTurn(session, AiDirective.free);
  return [
    for (final u in session.real.units)
      if (u.ownerID == 'a' && u.type == UnitType.soldierTroop) u.position,
  ];
}

void main() {
  tearDown(AiExperiment.eachUnit.clear);

  test('a stack marches as its units would one by one', () {
    final together = afterOneTurn();
    AiExperiment.eachUnit.add('a');
    final alone = afterOneTurn();
    expect(together, alone);
    expect(together.where((p) => p != pos(-5, 2)), isNotEmpty);
  });
}
