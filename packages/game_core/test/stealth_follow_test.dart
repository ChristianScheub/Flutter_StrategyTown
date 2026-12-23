import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/list_changes.dart';
import 'package:test/test.dart';

void main() {
  test('a unit that moves next to a stealth unit finds it, one that moves far away changes nothing', () {
    final boat = UnitFactory.createUnit(UnitType.submarine, const Position(x: 0, y: 0), ownerID: 'ai_player');
    final ship = UnitFactory.createUnit(UnitType.cruiser, const Position(x: 30, y: 0), ownerID: 'player');
    var state = GameState.empty().withEveryoneAtWar().copyWith(
        playerManager: PlayerManager.withDefaultPlayersAndAI(), units: [boat, ship]);
    Set<String> hidden(GameState s) => StealthRules.concealedFrom(s, {'player'});
    GameState move(GameState s, int x) {
      final units = [...s.units]..[1] = s.units[1].copyWith(position: Position(x: x, y: 0));
      ListChanges.replaced(units, s.units, [1]);
      return s.copyWith(units: units);
    }

    expect(hidden(state), {boat.id});
    state = move(state, 40);
    expect(hidden(state), {boat.id});
    state = move(state, 1);
    expect(hidden(state), isEmpty);
    state = move(state, 30);
    expect(hidden(state), {boat.id});
  });
}
