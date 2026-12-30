import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_section.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_strings.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_widgets.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_window.dart';
import 'package:flutter_city_frontend/ui3d/codex/sections/start_section.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';

const _phone = Size(390, 844), _desk = Size(1440, 900);

void main() {
  final state = eraWorld();

  Future<void> pumpAt(WidgetTester tester, Size size, Widget home) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: HudStyle.theme(ThemeData()), home: home));
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, Size size, {CodexRef? target, CodexTab tab = CodexTab.units}) async {
    await pumpAt(
        tester,
        size,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => CodexWindow.open(context, state: state, target: target, tab: tab),
              child: const Text('open'),
            ),
          ),
        ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// What the tabs list, asked outside the window.
  Future<CodexContext> codex(WidgetTester tester) async {
    await pumpAt(tester, _phone, const Scaffold());
    final strings = CodexStrings(tester.element(find.byType(Scaffold)));
    return CodexContext(state: state, strings: strings, wide: false, open: (_) {}, find: (_) => null);
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    // The chips of a phone scroll sideways.
    await tester.ensureVisible(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }

  Finder page(CodexRef ref) => find.byKey(ValueKey('codex-page-$ref'));
  Finder row(CodexRef ref) => find.byKey(ValueKey('codex-row-$ref'));
  final settler = CodexRef.unit(UnitType.settler);

  testWidgets('on a phone the list leads to a page and back', (tester) async {
    await open(tester, _phone);
    expect(page(settler), findsNothing);
    await tester.tap(row(settler));
    await tester.pumpAndSettle();
    expect(page(settler), findsOneWidget);
    await tapKey(tester, 'codexBack');
    expect(page(settler), findsNothing);
    expect(row(settler), findsOneWidget);
  });

  testWidgets('from the page it opened at, the back button of the phone leaves the window', (tester) async {
    await open(tester, _phone, target: settler);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(CodexWindow), findsNothing);
    // A link leads on to another page: from there first to the list.
    final architect = CodexRef.unit(UnitType.architect), wall = CodexRef.building(BuildingType.wall);
    await open(tester, _phone, target: architect);
    await tapKey(tester, 'codex-link-wall');
    expect(page(wall), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(row(wall), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    // Once the list was seen, it leads there first, also from the same page.
    await open(tester, _phone, target: settler);
    await tapKey(tester, 'codexBack');
    await tester.tap(row(settler));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(row(settler), findsOneWidget);
  });

  testWidgets('the back button of the phone leaves the page first, then the window', (tester) async {
    await open(tester, _phone);
    await tester.tap(row(settler));
    await tester.pumpAndSettle();
    expect(page(settler), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(CodexWindow), findsOneWidget);
    expect(row(settler), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(CodexWindow), findsNothing);
  });

  testWidgets('on a wide screen the page stands beside the list, from the start', (tester) async {
    await open(tester, _desk);
    expect(row(settler), findsOneWidget);
    expect(page(settler), findsOneWidget);
    await tapKey(tester, 'codex-tab-buildings');
    expect(page(CodexRef.building(BuildingType.values.first)), findsOneWidget);
    expect(row(settler), findsNothing);
  });

  testWidgets('a link opens an entry far down its list', (tester) async {
    final last = CodexRef.building(BuildingType.values.last);
    await open(tester, _desk, target: last);
    expect(page(last), findsOneWidget);
    expect(row(last), findsOneWidget, reason: 'the list shows the row');
  });

  testWidgets('a link scrolls the list to its row in the middle of it', (tester) async {
    for (final type in [UnitType.cannon, UnitType.tank, UnitCatalog.inGroup(UnitGroup.air).first]) {
      final ref = CodexRef.unit(type);
      await pumpAt(tester, _desk, CodexWindow(key: ValueKey(type), state: state, initial: ref));
      expect(row(ref).hitTestable(), findsOneWidget, reason: type.name);
    }
  });

  testWidgets('a chip narrows the units to one group', (tester) async {
    await open(tester, _phone);
    await tapKey(tester, 'codex-filter-ranged');
    expect(row(settler), findsNothing);
    expect(row(CodexRef.unit(UnitType.archer)), findsOneWidget);
    await tapKey(tester, 'codex-filter-all');
    expect(row(settler), findsOneWidget);
  });

  testWidgets('the search goes through every tab', (tester) async {
    await open(tester, _desk);
    await tester.enterText(find.byKey(const ValueKey('codexSearch')), 'farm');
    await tester.pumpAndSettle();
    expect(row(CodexRef.building(BuildingType.farm)), findsOneWidget);
    expect(row(settler), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('codexSearch')), 'zzzz');
    await tester.pumpAndSettle();
    expect(find.text('Nothing found.'), findsOneWidget);
  });

  testWidgets('a tab without an entry is not shown', (tester) async {
    final context = await codex(tester);
    final filled = {for (final s in codexSections) if (s.entries(context).isNotEmpty) s.tab};
    await open(tester, _phone);
    for (final section in codexSections) {
      expect(find.byKey(ValueKey('codex-tab-${section.tab.name}')),
          filled.contains(section.tab) ? findsOneWidget : findsNothing,
          reason: section.tab.name);
    }
  });

  testWidgets('a locked entry names the technology it needs', (tester) async {
    final type = UnitCatalog.units.firstWhere((t) => !ResearchRules.canTrain(state, 'h', t));
    await open(tester, _phone, target: CodexRef.unit(type));
    expect(find.text('Needs research: ${UnitCatalog.unlockerOf(type)!.name}'), findsOneWidget);
  });

  testWidgets('every entry is listed once and its page fits a phone and a desktop', (tester) async {
    final context = await codex(tester);
    final refs = [for (final s in codexSections) for (final e in s.entries(context)) e.ref];
    expect(refs.toSet(), hasLength(refs.length));
    expect(refs.where((r) => r.tab == CodexTab.units), hasLength(UnitCatalog.units.length));
    expect(refs.where((r) => r.tab == CodexTab.buildings), hasLength(BuildingType.values.length));
    expect(refs.where((r) => r.tab == CodexTab.research), hasLength(TechTree.standard.technologies.length));
    for (final size in [_phone, _desk]) {
      for (final ref in refs) {
        // A new key each time: the window starts over on this entry.
        await pumpAt(tester, size, CodexWindow(key: ValueKey('$size $ref'), state: state, initial: ref));
        expect(page(ref), findsOneWidget, reason: '$ref at $size');
        expect(tester.takeException(), isNull, reason: '$ref at $size');
      }
    }
  });

  testWidgets('without a game the encyclopedia opens on the start pages and every page still works', (tester) async {
    await pumpAt(tester, _desk, const CodexWindow());
    expect(row(const CodexRef(CodexTab.start, 'welcome')), findsOneWidget);
    expect(page(const CodexRef(CodexTab.start, 'welcome')), findsOneWidget);
    final context = await codex(tester);
    final refs = [for (final s in codexSections) for (final e in s.entries(context)) e.ref];
    for (final ref in refs) {
      await pumpAt(tester, _phone, CodexWindow(key: ValueKey('$ref'), initial: ref));
      expect(page(ref), findsOneWidget, reason: '$ref');
      expect(tester.takeException(), isNull, reason: '$ref');
    }
  });

  testWidgets('every start page has all its words', (tester) async {
    for (final id in startPages) {
      for (final size in [_phone, _desk]) {
        await pumpAt(tester, size,
            CodexWindow(key: ValueKey('$id $size'), initial: CodexRef(CodexTab.start, id)));
        // A missing text shows as its key.
        expect(find.textContaining('codexStart:'), findsNothing, reason: id);
        expect(find.textContaining('{{'), findsNothing, reason: id);
        expect(tester.takeException(), isNull, reason: id);
      }
    }
  });

  testWidgets('a start card leads to what it speaks of, and the next button to the next page', (tester) async {
    const first = CodexRef(CodexTab.start, 'firstRounds');
    await open(tester, _phone, target: first);
    await tapKey(tester, 'codexStartNext');
    expect(page(const CodexRef(CodexTab.start, 'economy')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await open(tester, _phone, target: first);
    await tapKey(tester, 'codex-step-farmer');
    expect(page(CodexRef.unit(UnitType.farmer)), findsOneWidget);
  });

  testWidgets('the window speaks the language of the device', (tester) async {
    final source = File(AppTexts.asset).readAsStringSync();
    addTearDown(() => AppTexts.use(source));
    AppTexts.use(jsonEncode({
      ...jsonDecode(source) as Map<String, dynamic>,
      'de': {
        'codexUnits': {'tab': 'Einheiten'},
        'unit': {
          'settler': {'name': 'Siedler'}
        },
      }
    }));
    tester.platformDispatcher.localesTestValue = [const Locale('de', 'DE')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    tester.view.physicalSize = _phone;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        localizationsDelegates: AppTexts.delegates,
        supportedLocales: AppTexts.locales,
        home: CodexWindow(state: state, tab: CodexTab.units)));
    await tester.pumpAndSettle();
    expect(find.text('Einheiten'), findsOneWidget);
    expect(find.text('Siedler'), findsOneWidget);
    expect(find.text('Buildings'), findsOneWidget, reason: 'English where German has nothing');
  });

  testWidgets('the page blocks fit a phone', (tester) async {
    await pumpAt(
        tester,
        _phone,
        Scaffold(
          body: ListView(padding: const EdgeInsets.all(14), children: [
            const CodexBlock('Values', child: CodexStatGrid(columns: 4, stats: [
              (Icons.favorite_border, '100', 'Health'),
              (Icons.shield_outlined, '12', 'Defence'),
              (Icons.directions_walk, '2', 'Moves'),
              (Icons.visibility_outlined, '3', 'Sight'),
              (Icons.gps_fixed, '4', 'Range'),
            ])),
            const CodexBlock('Cost', child: CodexCost({ResourceType.wood: 1200, ResourceType.iron: 80}, note: 'Barracks')),
            CodexBlock('See also',
                child: CodexLink(art: const Icon(Icons.star), kicker: 'Upgrades to', title: 'Knight', onTap: () {})),
          ]),
        ));
    expect(find.text('Barracks'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
