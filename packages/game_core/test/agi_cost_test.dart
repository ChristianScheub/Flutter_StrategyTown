import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('AGI prices use all ordinary chapter costs once and twice', () {
    const tree = TechTree.standard;
    final ordinary = tree.technologies.where((t) => t.era == 6 && !t.id.startsWith('agi_'));
    expect(ordinary, hasLength(39));
    final first = tree.byId('agi_1')!, last = tree.byId('agi_2')!;
    expect(first.requires, unorderedEquals(ordinary.map((t) => t.id)));
    expect(last.requires, ['agi_1']);
    expect(first.turns, 18);
    expect(last.turns, 18);
    for (final resource in ResourceType.values) {
      final sum = ordinary.fold<int>(0, (v, t) => v + (t.cost[resource] ?? 0));
      expect(first.cost[resource] ?? 0, sum);
      expect(last.cost[resource] ?? 0, 2 * sum);
      expect(2 * sum, lessThanOrEqualTo(Resource.maxAmount));
    }
  });
}
