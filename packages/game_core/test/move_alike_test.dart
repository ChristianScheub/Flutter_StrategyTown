import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// [PlayerSession.moveAlike] is [PlayerSession.move] unit by unit, only faster: the same state and the same recording.
Position pos(int x, int y) => Position(x: x, y: y);

GameState world({bool stealth = false}) {
  GameRng.seed(1);
  final map = TileMap(seed: 1).withTiles([
    for (var x = -10; x <= 10; x++)
      for (var y = -10; y <= 10; y++) Tile(position: pos(x, y), type: TileType.grass),
  ]);
  return GameState.empty().copyWith(
    map: map,
    playerManager: PlayerManager(players: {
      for (final id in ['a', 'b']) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
    }),
    currentPlayerId: 'a',
    buildings: [
      Building.create(BuildingType.cityCenter, pos(-8, -8), ownerID: 'a'),
      Building.create(BuildingType.cityCenter, pos(8, 8), ownerID: 'b'),
    ],
    units: [
      for (var i = 0; i < 6; i++) UnitFactory.createUnit(UnitType.soldierTroop, pos(0, 0), ownerID: 'a'),
      if (stealth) UnitFactory.createUnit(UnitType.stealthBomber, pos(6, 6), ownerID: 'b'),
      // One that does not stand with the others: the run ends before it.
      UnitFactory.createUnit(UnitType.soldierTroop, pos(3, 3), ownerID: 'a'),
    ],
  );
}

(Map<String, dynamic>, String, int) run(GameState state, {required bool together}) {
  final recorder = GameRecorder.start(state);
  final session = PlayerSession(state, 'a');
  final ids = [for (final u in state.units) if (u.ownerID == 'a') u.id];
  var moved = 0;
  if (together) {
    moved = session.moveAlike(ids, pos(1, 0));
  } else {
    while (moved < 6 && session.move(ids[moved], pos(1, 0))) {
      moved++;
    }
  }
  GameRecorder.active = null;
  return (session.real.toJson(), recorder.toText(), moved);
}

void main() {
  setUp(() => GameEventLog.enabled = false);
  tearDown(() {
    GameEventLog.enabled = true;
    GameRecorder.active = null;
  });

  for (final stealth in [false, true]) {
    test('the same state and recording as one move each${stealth ? ', with a stealth unit on the map' : ''}', () {
      final state = world(stealth: stealth);
      final (together, togetherText, togetherMoved) = run(state, together: true);
      final (alone, aloneText, aloneMoved) = run(state, together: false);
      expect(togetherMoved, 6);
      expect(aloneMoved, 6);
      expect(together, alone);
      expect(togetherText, aloneText);
    });
  }
}
