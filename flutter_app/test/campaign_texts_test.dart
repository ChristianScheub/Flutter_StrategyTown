import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_scenarios/game_scenarios.dart';

void main() {
  test('every chapter and mission has all of its texts, and none that nothing shows', () {
    final en = (jsonDecode(File('assets/i18n/translations.json').readAsStringSync()) as Map)['en'] as Map;
    final texts = en['campaign'] as Map;
    for (final chapter in Campaign.chapters) {
      expect((texts['chapters'] as Map)[chapter.id], contains('card'), reason: chapter.id);
      for (final m in chapter.missions) {
        final t = texts[m.id] as Map? ?? fail('no texts for ${m.id}');
        final o = m.objectives!;
        expect((t['goal'] as Map).keys.toSet(), {for (final s in o.stages) for (final g in s.goals) g.id, for (final g in o.stars) g.id}, reason: m.id);
        expect((t['hint'] as Map).keys.toSet(), {for (final h in o.hints) h.id}, reason: m.id);
        expect(t['title'], isNotEmpty);
        expect(t['brief'], isNotEmpty);
      }
    }
  });
}
