import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

void main() {
  /// A view follows its lists from those of the view before; they must hold what a filter of the whole list holds.
  test('the units of a player and of its enemies follow a list with one unit gone and others replaced', () {
    GameRng.seed(1);
    var units = <Unit>[
      for (var i = 0; i < 40; i++)
        UnitFactory.createUnit(UnitType.soldierTroop, pos(i, 0), ownerID: i.isEven ? 'a' : 'b'),
    ];
    void check() {
      final state = GameState.empty().copyWith(units: units);
      final view = AiView(state, 'a', planning: true);
      expect(view.myUnits, [for (final u in units) if (u.ownerID == 'a') same(u)]);
      expect(view.enemyUnits, [for (final u in units) if (u.ownerID != 'a') same(u)]);
    }

    check();
    Unit moved(Unit u) => u.copyWith(position: pos(u.position.x, u.position.y + 1));
    // One gone, nothing else; one gone and one replaced before and after it; the first and the last gone.
    units = [...units]..removeAt(7);
    check();
    units = [...units]..[2] = moved(units[2])..[30] = moved(units[30])..removeAt(10);
    check();
    units = [...units]..[5] = moved(units[5])..removeAt(5);
    check();
    units = [...units]..removeAt(0);
    check();
    units = [...units]..removeLast();
    check();
    // More than one gone: filtered anew.
    units = [...units]..removeRange(3, 6);
    check();
  });
}
