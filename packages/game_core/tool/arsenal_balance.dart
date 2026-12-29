import 'counter_matrix_passes.dart';
import 'counter_matrix_rows.dart';
import 'counter_matrix_strikes.dart';
import 'package:game_core/game_core.dart' show CentralAi;

void main() {
  CentralAi.install();
  final rows = {for (final row in unitRows()) row.type.name: row};
  for (final hunter in ['destroyer', 'nuclearSubmarine']) {
    final a = rows[hunter]!;
    final b = rows['missileSubmarine']!;
    for (final budget in [3360, defaultBudget]) {
      final fights = [
        engagement(a, b, budget: budget),
        for (final stride in [1, 2]) reach(a, b, stride: stride, budget: budget)
      ];
      for (final (index, fight) in fights.indexed) {
        print(
            '$hunter budget=$budget pass=$index: ${fight.forceA} vs ${fight.forceB}');
      }
    }
  }
  for (final row in strikeRows(2160)) {
    if (row['target'] == 'cityCenter' && row['batteries'] == 4) print(row);
  }
}
