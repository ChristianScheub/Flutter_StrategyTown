import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_end_view.dart';
import 'package:flutter_test/flutter_test.dart';

import 'waterloo_world.dart';

void main() {
  testWidgets('a battle that cannot be won ends with the army saved, and nothing celebrates', (tester) async {
    await tester.runAsync(AppTexts.load);
    final data = GameEndData.of(waterlooSaved());
    expect(data.word, 'Army saved');
    expect(data.why, 'You brought the Emperor away in round 31.');
    expect(data.festive, isFalse);
    expect(data.stars, 3);
  });
}
