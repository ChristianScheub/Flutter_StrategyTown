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

  test('what keeps the relations keeps the answers, what changes them does not', () {
    final war = const Diplomacy().withRelation('a', 'b', const Relation(DiplomaticStatus.war, since: 3));
    final offered = war.copyWith(traitors: {'c'});
    final ended = offered.withRelation('a', 'b', const Relation(DiplomaticStatus.peace, since: 9));
    expect([for (final id in ['a', 'b', 'c']) war.hasNoWar(id)], [false, false, true]);
    expect(offered.relation('b', 'a'), war.relation('a', 'b'));
    expect([offered.hasNoWar('a'), ended.hasNoWar('a'), ended.status('a', 'b')], [false, true, DiplomaticStatus.peace]);
    expect(war.copyWith(defaultStatus: DiplomaticStatus.war).status('a', 'c'), DiplomaticStatus.war);
    expect(war.status('a', 'c'), DiplomaticStatus.peace);
    expect(war.copyWith(defaultStatus: DiplomaticStatus.war).hasNoWar('c'), isFalse);
  });
}
