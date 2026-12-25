import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:flutter_city_frontend/l10n/engine_texts.dart';

void main() {
  test('every leader has a name in the file, the one the engine knows in English', () {
    for (final leader in Leaders.all) {
      expect(leaderNameOf(leader), leader.name, reason: 'leader:${leader.id}');
    }
  });
}
