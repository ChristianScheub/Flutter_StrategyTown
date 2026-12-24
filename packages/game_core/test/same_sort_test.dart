import 'package:game_core/src/models/same_sort.dart';
import 'package:test/test.dart';

/// Runs natively and, in CI, as JavaScript: entries that compare as equal must come out in the same order in both.
void main() {
  /// A number made of the order of [list] (small enough to be exact in JavaScript).
  int digest(List<int> list) => list.fold(0, (d, v) => (d * 31 + v) % 1000000007);

  test('entries that compare as equal are ordered the same way everywhere', () {
    final digests = <int>[];
    for (final length in [2, 7, 32, 33, 34, 100, 1000]) {
      final list = [for (var i = 0; i < length; i++) i]..sortSame((a, b) => (a % 5).compareTo(b % 5));
      expect([for (final v in list) v % 5], orderedEquals([for (final v in list) v % 5]..sort()), reason: '$length');
      expect(list.toSet().length, length);
      digests.add(digest(list));
    }
    expect(digests, _native);
  });
}

/// What the native build gives.
const _native = [1, 144250041, 363212566, 257110099, 952624060, 861376505, 778869050];
