import 'package:test/test.dart';

import '../tool/agi_pace.dart' show referencePayments;

void main() {
  test('late_r300 research budgets pay both chapters on time', () {
    final results = referencePayments();
    // Seat 2 has no eligible research infrastructure.
    expect(results.keys,
        unorderedEquals(['ai_player_1', 'ai_player_3', 'ai_player_4']));
    for (final entry in results.entries) {
      expect(entry.value.first, inInclusiveRange(0, 60), reason: entry.key);
      expect(entry.value.second, inInclusiveRange(entry.value.first! + 1, 150),
          reason: entry.key);
    }
  });
}
