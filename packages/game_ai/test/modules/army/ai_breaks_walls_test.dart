import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_ai/internals.dart';

/// Walls in the way: the computer attacks them and gets through. The world: a land of grass from x -20 to 20 in a ring of
/// water, 'a' (played by the computer) in the west, 'b' (which does nothing) in the east, the two at war.
Position pos(int x, int y) => Position(x: x, y: y);

Unit soldier(int x, int y) => UnitFactory.createUnit(UnitType.soldierTroop, pos(x, y), ownerID: 'a');
Building wall(int x, int y) => Building.create(BuildingType.wall, pos(x, y), ownerID: 'b');

/// The square of walls [r] tiles around ([cx], [cy]).
List<Building> ring(int cx, int cy, int r) => [
      for (var x = cx - r; x <= cx + r; x++)
        for (var y = cy - r; y <= cy + r; y++)
          if (max((x - cx).abs(), (y - cy).abs()) == r) wall(x, y),
    ];

/// A wall from shore to shore.
List<Building> across() => [for (var y = -10; y <= 10; y++) wall(0, y)];

List<Unit> mainArmy() => [for (var i = 0; i < 20; i++) soldier(-12 + i % 5, -5 + i ~/ 5)];

/// Plays up to [rounds] rounds of 'a' and answers whether one of the walls of [walls] that [watched] picks has fallen.
bool breaksThrough(List<Building> walls, List<Unit> army, {bool Function(Position)? watched, int rounds = 20}) {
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
      Building.create(BuildingType.cityCenter, pos(12, 0), ownerID: 'b'),
      ...walls,
    ],
    units: army,
  );
  state = state.copyWith(diplomacy: state.diplomacy.withRelation('a', 'b', Relation(DiplomaticStatus.war, since: 1)));
  final watchedIds = {for (final w in walls) if (watched == null || watched(w.position)) w.id};
  var rich = ResourcesCollection.initial();
  for (final type in ResourceType.values) {
    rich = rich.add(type, 100000);
  }
  final agent = RuleBasedAgent(profile: AiDifficulty.hardRules.profile);
  for (var round = 0; round < rounds; round++) {
    // No hunger in this test: it is about walls.
    state = state.copyWith(
        playerManager: PlayerManager(players: {
      for (final e in state.playerManager.players.entries) e.key: e.value.copyWith(resources: rich),
    }));
    final session = PlayerSession(state, 'a');
    agent.playTurn(session, AiDirective.free);
    state = session.real;
    if (state.buildings.where((b) => watchedIds.contains(b.id)).length < watchedIds.length) return true;
    do {
      state = state.nextTurn();
    } while (state.currentPlayerId != 'a');
  }
  return false;
}

void main() {
  // One sequence of ids for everything, so that no two buildings share one.
  setUp(() => GameRng.seed(1));

  test('walls all round the enemy city are attacked', () {
    expect(breaksThrough(ring(12, 0, 2), mainArmy()), isTrue);
  });

  test('a wall across the whole land is attacked', () {
    expect(breaksThrough(across(), mainArmy()), isTrue);
  });

  test('soldiers walled in by the enemy break out, also while the army works on another wall', () {
    bool pocket(Position p) => p.x < 0;
    final army = [...mainArmy(), for (var i = 0; i < 6; i++) soldier(-6 + i % 3, 6 + i ~/ 3)];
    expect(breaksThrough([...ring(-5, 6, 3), ...across()], army, watched: pocket), isTrue);
  });
}
