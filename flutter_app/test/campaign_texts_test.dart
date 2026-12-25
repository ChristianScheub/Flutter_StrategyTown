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
        // One line for each defeat condition, in their order.
        expect((t['lose'] as Map? ?? {}).keys.toList(), [for (var i = 1; i <= o.defeat.length; i++) '$i'], reason: m.id);
      }
    }
  });

  test('a line of How to win is at most 55 characters in every language', () {
    final languages = jsonDecode(File('assets/i18n/translations.json').readAsStringSync()) as Map;
    for (final language in languages.keys) {
      final sections = languages[language] as Map;
      final texts = sections['campaign'] as Map;
      for (final m in Campaign.missions) {
        final o = m.objectives!;
        final t = texts[m.id] as Map;
        final lines = [
          for (final s in o.stages) for (final g in s.goals) (t['goal'] as Map)[g.id] as String,
          ...((t['lose'] as Map?)?.values.cast<String>() ?? const <String>[]),
          if (o.battle != null) ...[
            if (o.battle!.generalFrom case final from?)
              (texts['fleeRuleFogLater'] as String).replaceAll('{{act}}', '${o.stages.indexWhere((s) => s.id == from) + 1}')
            else
              texts['fleeRuleFog'] as String,
            (sections['campaignScreens']['fleeFew'] as String).replaceAll('{{count}}', '${o.battle!.fleesBelow}'),
          ],
          if (o.roundLimit != null) (sections['campaignScreens']['roundEnds'] as String).replaceAll('{{round}}', '${o.roundLimit}'),
        ];
        for (final line in lines) {
          expect(line.length, lessThanOrEqualTo(55), reason: '$language ${m.id}: $line');
        }
      }
    }
  });
}
