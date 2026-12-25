import 'package:game_core/src/rules/rule_helpers.dart';
import 'package:test/test.dart';

void main() {
  test('adds the entry at the end of a new list, whatever the length of the old one', () {
    // Both ways of making the copy: short and even lengths, and long lists of an odd length.
    for (final n in [0, 1, 2, 15999, 16000, 16001, 16002]) {
      final list = List<int>.generate(n, (i) => i, growable: true);
      final added = withAdded<int>(list, -1);
      expect(added, [...list, -1], reason: '$n');
      expect(list, hasLength(n), reason: '$n');
      added.add(-2);
      expect(added.last, -2, reason: '$n: the list can still grow');
    }
  });
}
