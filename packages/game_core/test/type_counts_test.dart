import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/type_counts.dart';
import 'package:game_core/src/models/list_changes.dart';
import 'package:test/test.dart';

void main() {
  test('the counts of a list made by replacing entries equal a count of it, and the earlier counts stay', () {
    Unit unit(String owner, UnitType type) => UnitFactory.createUnit(type, const Position(x: 0, y: 0), ownerID: owner);
    final first = [unit('a', UnitType.archer), unit('a', UnitType.farmer), unit('b', UnitType.archer)];
    int count(List<Unit> l, String o, UnitType t) => TypeCounts.units(l, o, t);
    expect(count(first, 'a', UnitType.archer), 1);
    var last = first;
    // The same owner and type, then another type, another owner and a new owner.
    for (final (at, next) in [
      (0, unit('a', UnitType.archer)),
      (1, unit('a', UnitType.archer)),
      (0, unit('b', UnitType.archer)),
      (2, unit('c', UnitType.miner)),
    ]) {
      final copy = [...last]..[at] = next;
      ListChanges.replaced(copy, last, [at]);
      for (final owner in ['a', 'b', 'c']) {
        for (final type in [UnitType.archer, UnitType.farmer, UnitType.miner]) {
          expect(count(copy, owner, type), copy.where((u) => u.ownerID == owner && u.type == type).length,
              reason: '$owner ${type.name}');
        }
      }
      last = copy;
    }
    expect(count(first, 'a', UnitType.archer), 1);
    expect(count(first, 'a', UnitType.farmer), 1);
    expect(count(first, 'b', UnitType.archer), 1);
  });
}
