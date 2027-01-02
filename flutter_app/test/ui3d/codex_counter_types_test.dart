import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_section.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_window.dart';
import 'package:flutter_city_frontend/ui3d/codex/sections/counter_types_widgets.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

const _sizes = [Size(390, 844), Size(360, 640), Size(844, 390), Size(800, 330)];

void main() {
  Future<void> pump(WidgetTester tester, Size size, CodexRef? initial, {double scale = 1, String language = 'en'}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: HudStyle.theme(ThemeData()),
      locale: Locale(language),
      localizationsDelegates: AppTexts.delegates,
      supportedLocales: AppTexts.locales,
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
      home: CodexWindow(key: UniqueKey(), initial: initial, tab: CodexTab.rules),
    ));
    await tester.pumpAndSettle();
  }

  Finder tile(CombatRole role) => find.byKey(ValueKey('counter-type-${role.name}'));
  Finder unit(UnitType type) => find.byKey(ValueKey('counter-unit-${type.name}'));

  testWidgets('each list of a type names what the rules give it, under its own heading', (tester) async {
    await pump(tester, _sizes.first, CodexRef.counterTypes());
    for (final type in CounterCodex.types) {
      final sections = {
        for (final (heading, _, lines) in tester.widget<CounterTypeTile>(tile(type.role)).sections) heading: lines,
      };
      for (final (heading, relations, incoming) in [
        ('Hits harder', type.harder, false),
        ('Hits softer', type.softer, false),
        ('Hit harder by', type.hitHarderBy, true),
      ]) {
        final names = {for (final l in relations) l.role.label};
        final units = incoming && type.hitHarderByUnits.isNotEmpty;
        expect(sections.containsKey(heading), names.isNotEmpty || units, reason: '${type.role.name} $heading');
        for (final name in names) {
          expect(sections[heading], contains(name), reason: '${type.role.name} $heading');
        }
      }
    }
  });

  testWidgets('a type unfolds to its units, and a unit leads to its page', (tester) async {
    await pump(tester, _sizes.first, CodexRef.counterTypes());
    expect(find.byKey(const ValueKey('meleeCard')), findsOneWidget);
    for (final type in CounterCodex.types) {
      expect(tile(type.role), findsOneWidget, reason: type.role.name);
    }
    expect(unit(UnitType.pikeman), findsNothing);
    await tester.ensureVisible(tile(CombatRole.pikeman));
    await tester.tap(tile(CombatRole.pikeman));
    await tester.pumpAndSettle();
    await tester.ensureVisible(unit(UnitType.pikeman));
    await tester.tap(unit(UnitType.pikeman));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('codex-page-units/pikeman')), findsOneWidget);
  });

  testWidgets('the type on a unit page leads to that type, unfolded and in view', (tester) async {
    for (final size in _sizes) {
      await pump(tester, size, CodexRef.unit(UnitType.knight));
      final chip = find.byKey(const ValueKey('codex-unit-type'));
      await tester.ensureVisible(chip);
      expect(tester.getSize(chip).height, greaterThanOrEqualTo(HudStyle.touch));
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(unit(UnitType.knight).hitTestable(), findsOneWidget, reason: '$size');
    }
  });

  testWidgets('a matchup on a unit page leads to the type it names', (tester) async {
    await pump(tester, _sizes.first, CodexRef.unit(UnitType.pikeman));
    final row = find.byKey(const ValueKey('counter-ranged'));
    await tester.ensureVisible(row);
    expect(tester.getSize(row).height, greaterThanOrEqualTo(HudStyle.touch));
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(unit(UnitType.archer), findsOneWidget);
  });

  testWidgets('the combat article leads there', (tester) async {
    await pump(tester, _sizes.first, const CodexRef.rule('combat'));
    final button = find.byKey(const ValueKey('rule-counter-types'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('meleeCard')), findsOneWidget);
  });

  testWidgets('the search finds the article', (tester) async {
    for (final (language, words) in [
      ('en', ['counter', 'melee']),
      ('de', ['Konter', 'Nahkampf']),
    ]) {
      await pump(tester, const Size(1440, 900), null, language: language);
      for (final word in words) {
        await tester.enterText(find.byKey(const ValueKey('codexSearch')), word);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('codex-row-rules/counterTypes')), findsOneWidget, reason: word);
      }
    }
  });

  testWidgets('nothing overflows with large text, every type unfolded', (tester) async {
    for (final language in ['de', 'en']) {
      for (final size in _sizes) {
        for (final scale in [1.3, 2.0]) {
          for (final type in CounterCodex.types) {
            await pump(tester, size, CodexRef.counterTypes(type.role), scale: scale, language: language);
            expect(tester.takeException(), isNull, reason: '$language $size $scale ${type.role.name}');
          }
          await pump(tester, size, CodexRef.unit(UnitType.pikeman), scale: scale, language: language);
          expect(tester.takeException(), isNull, reason: '$language $size $scale unit page');
        }
      }
    }
  });
}
