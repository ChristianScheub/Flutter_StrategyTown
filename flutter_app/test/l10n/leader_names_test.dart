import 'dart:convert';
import 'dart:io';

import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// Every leader has its entry in the file, with the name the engine knows. Read from the file itself: the app falls back
/// to the engine's name, so asking the app would not notice a missing entry.
void main() {
  test('every leader has its name in the translations file', () {
    final en = (jsonDecode(File(AppTexts.asset).readAsStringSync()) as Map<String, dynamic>)['en'] as Map<String, dynamic>;
    expect(en['leader'], {for (final l in Leaders.all) l.id: l.name});
  });

  test('German has a name for every leader too', () {
    final de = (jsonDecode(File(AppTexts.asset).readAsStringSync()) as Map<String, dynamic>)['de'] as Map<String, dynamic>;
    expect((de['leader'] as Map<String, dynamic>).keys, unorderedEquals([for (final l in Leaders.all) l.id]));
  });
}
