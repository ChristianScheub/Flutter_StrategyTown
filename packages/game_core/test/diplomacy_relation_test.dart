import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('a relation is that of the pair, also when several diplomacies are asked in turns', () {
    const first = Diplomacy();
    final second = first.withRelation('b', 'a', const Relation(DiplomaticStatus.war, since: 3));
    const hostile = Diplomacy(defaultStatus: DiplomaticStatus.war);
    for (var i = 0; i < 2; i++) {
      for (final (a, b) in [('a', 'b'), ('b', 'a')]) {
        expect(first.status(a, b), DiplomaticStatus.peace);
        expect(second.relation(a, b), const Relation(DiplomaticStatus.war, since: 3));
        expect(hostile.status(a, b), DiplomaticStatus.war);
      }
      expect(second.status('a', 'c'), DiplomaticStatus.peace);
    }
  });
}
