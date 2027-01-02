import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_section.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_strings.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_window.dart';
import 'package:flutter_city_frontend/ui3d/codex/sections/rules_articles.dart';
import 'package:flutter_city_frontend/ui3d/codex/sections/rules_section.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

const _phone = Size(390, 844), _desk = Size(1440, 900);

void main() {
  Future<void> pumpAt(WidgetTester tester, Size size, Widget home) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: HudStyle.theme(ThemeData()), home: home));
    await tester.pumpAndSettle();
  }

  Future<CodexContext> codex(WidgetTester tester) async {
    await pumpAt(tester, _phone, const Scaffold());
    final strings = CodexStrings(tester.element(find.byType(Scaffold)));
    return CodexContext(state: null, strings: strings, wide: false, open: (_) {}, find: (_) => null);
  }

  testWidgets('every article is there, with every key and every placeholder filled', (tester) async {
    final context = await codex(tester);
    final entries = const RulesSection().entries(context);
    // Other pages link to these ids.
    expect([for (final e in entries) e.ref.id], [
      'turns', 'cities', 'capital', 'borders', 'combat', 'counterTypes', 'veterans', 'eras', //
      'diplomacy', 'events', 'fog', 'seaair', 'missiles', 'victory',
    ]);
    for (final article in RuleArticle.values) {
      final doc = RuleDoc(context, article);
      expect(doc.words, isNot(contains('codexRules')), reason: '${article.name}: a missing key');
      expect(doc.words, isNot(contains('{{')), reason: '${article.name}: an unfilled placeholder');
      expect(doc.blocks, isNotEmpty, reason: article.name);
    }
  });

  testWidgets('no sentence of the file is left unused', (tester) async {
    final context = await codex(tester);
    final words = [
      for (final a in RuleArticle.values) RuleDoc(context, a).words,
    ].join('\n');
    final file = jsonDecode(File(AppTexts.asset).readAsStringSync()) as Map<String, dynamic>;
    final rules = (file['en'] as Map<String, dynamic>)['codexRules'] as Map<String, dynamic>;
    // The longest run of words without a placeholder stands for the sentence.
    for (final article in rules.entries.where((e) => e.value is Map)) {
      for (final text in (article.value as Map<String, dynamic>).entries) {
        final part = (text.value as String).split(RegExp(r'\{\{\w+\}\}')).reduce((a, b) => a.length >= b.length ? a : b);
        expect(words, contains(part), reason: '${article.key}.${text.key}');
      }
    }
  });

  testWidgets('the search finds an article by what it says', (tester) async {
    await pumpAt(tester, _desk, const CodexWindow());
    await tester.enterText(find.byKey(const ValueKey('codexSearch')), 'strike back');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('codex-row-rules/combat')), findsOneWidget);
    expect(find.byKey(const ValueKey('codex-row-rules/victory')), findsNothing);
  });

  testWidgets('every page fits a phone and a desktop, down to its last link', (tester) async {
    for (final size in [_phone, const Size(320, 640), _desk]) {
      for (final article in RuleArticle.values) {
        final ref = CodexRef.rule(article.name);
        await pumpAt(tester, size, CodexWindow(key: ValueKey('$size $ref'), initial: ref));
        final link = find.byKey(ValueKey('rule-link-${RuleCodex.links(article).related.last.name}'));
        await tester.ensureVisible(link);
        await tester.pumpAndSettle();
        expect(link, findsOneWidget);
        expect(tester.takeException(), isNull, reason: '$ref at $size');
      }
    }
  });

  testWidgets('a link leads to the related article, and one to a unit', (tester) async {
    await pumpAt(tester, _phone, const CodexWindow(initial: CodexRef.rule('combat')));
    final related = find.byKey(const ValueKey('rule-link-veterans'));
    await tester.ensureVisible(related);
    await tester.pumpAndSettle();
    await tester.tap(related);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('codex-page-rules/veterans')), findsOneWidget);

    await pumpAt(tester, _phone, const CodexWindow(key: ValueKey('again'), initial: CodexRef.rule('combat')));
    final unit = find.text('Pikeman').first;
    await tester.ensureVisible(unit);
    await tester.pumpAndSettle();
    await tester.tap(unit);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('codex-page-units/pikeman')), findsOneWidget);
  });
}
