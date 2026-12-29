// A session that ignores the fog: the whole map, but no stealth unit that has not been found.
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

const me = 'ai_player';

Position pos(int x, int y) => Position(x: x, y: y);

void main() {
  setUp(() => GameRng.seed(1));

  test('it sees a far enemy under fog of war, not the hidden special forces beside it', () {
    var map = TileMap(seed: 1);
    for (var x = -5; x <= 45; x++) {
      for (var y = -5; y <= 5; y++) {
        map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
      }
    }
    final far = UnitFactory.createUnit(UnitType.soldierTroop, pos(40, 0), ownerID: 'player');
    final hidden = UnitFactory.createUnit(UnitType.specialForces, pos(37, 0), ownerID: 'player');
    final state = GameState.empty().withEveryoneAtWar().copyWith(
      map: map,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: me,
      fogOfWar: true,
      units: [UnitFactory.createUnit(UnitType.soldierTroop, pos(0, 0), ownerID: me), far, hidden],
    );
    Set<String> seen(PlayerSession session) => {for (final u in session.state.units) u.id};
    expect(seen(PlayerSession(state, me)), isNot(contains(far.id)));
    final whole = PlayerSession(state, me, ignoresFog: true);
    expect(seen(whole), contains(far.id));
    expect(seen(whole), isNot(contains(hidden.id)));
    expect(whole.state, same(whole.state));
  });
}
