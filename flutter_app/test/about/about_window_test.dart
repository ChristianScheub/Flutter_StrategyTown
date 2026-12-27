import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/developer_mode.dart';
import 'package:flutter_city_frontend/screens/about/about_window.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// "About & legal": the way through its pages, and the public page that says the same.
void main() {
  final en = (jsonDecode(File('assets/i18n/translations.json').readAsStringSync()) as Map<String, dynamic>)['en']
      as Map<String, dynamic>;

  Stream<LicenseEntry> licences() => Stream.fromIterable(const [
        LicenseEntryWithLineBreaks(['zebra'], 'Zebra licence text'),
        LicenseEntryWithLineBreaks(['alpha'], 'Alpha licence text'),
        LicenseEntryWithLineBreaks(['alpha'], 'A second text'),
      ]);

  Future<void> show(WidgetTester tester,
      {Size size = const Size(390, 844), double textScale = 1, Stream<LicenseEntry> Function()? from}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(MaterialApp(
        home: Builder(
      builder: (context) => TextButton(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AboutWindow(licences: from ?? licences))),
        child: const Text('open'),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('ten taps on "English" in the legal notice switch the developer mode, ten more switch it off', (tester) async {
    SharedPreferences.setMockInitialValues({});
    DeveloperMode.instance = DeveloperMode();
    addTearDown(() => DeveloperMode.instance = DeveloperMode());
    Future<void> english(int times) async {
      for (var i = 0; i < times; i++) {
        await tap(tester, 'about-language-en');
      }
    }

    await show(tester);
    // The privacy policy has the same choice, but does not count.
    await tap(tester, 'about-privacy');
    await english(12);
    expect(DeveloperMode.instance.value, isFalse);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tap(tester, 'about-imprint');
    // "Deutsch" and leaving the page begin the count again.
    await english(9);
    await tap(tester, 'about-language-de');
    await english(9);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tap(tester, 'about-imprint');
    await english(9);
    expect(DeveloperMode.instance.value, isFalse);
    expect(find.byType(SnackBar), findsNothing);

    await english(1);
    expect(DeveloperMode.instance.value, isTrue);
    expect(find.text('Developer settings enabled'), findsOneWidget);
    DeveloperMode.instance = DeveloperMode();
    await DeveloperMode.load();
    expect(DeveloperMode.instance.value, isTrue, reason: 'it is kept');

    await english(10);
    expect(DeveloperMode.instance.value, isFalse);
    await tester.pumpAndSettle();
    expect(find.text('Developer settings disabled'), findsOneWidget);
    await DeveloperMode.load();
    expect(DeveloperMode.instance.value, isFalse);
  });

  test('the version shown is the one of pubspec.yaml', () {
    final version = RegExp(r'^version: ([0-9.]+)', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())![1];
    expect(appVersion, version);
  });

  test('every part of privacy policy and legal notice has its title and text in both languages', () {
    for (final (section, parts) in [('privacy', privacyParts), ('imprint', imprintParts)]) {
      for (final language in ['de', 'en']) {
        final page = (en[section] as Map)[language] as Map;
        expect(page.keys, ['title', ...parts], reason: '$section $language');
      }
    }
  });

  test('web/privacy.html says what the app says', () {
    final page = File('web/privacy.html')
        .readAsStringSync()
        .replaceAll('<br>\n', '\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&#x27;', "'")
        .replaceAll('&quot;', '"')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&');
    for (final (section, parts) in [('privacy', privacyParts), ('imprint', imprintParts)]) {
      for (final language in ['de', 'en']) {
        for (final id in parts) {
          final from = section == 'privacy' && storePrivacyParts.contains(id) ? 'privacyStore' : section;
          final part = (en[from] as Map)[language][id] as Map;
          for (final text in [part['title'], ...(part['text'] as String).split('\n\n')]) {
            expect(page, contains(text), reason: '$section $language $id');
          }
        }
      }
    }
  });

  // One wording for every store: Apple refuses names of other mobile platforms in an app (guideline 2.3.10).
  test('no text of the app and no line of web/privacy.html names a platform or its store', () {
    final names = RegExp(r'android|play[\s-]*store|google[\s-]*(play|konto|account)', caseSensitive: false);
    for (final path in ['assets/i18n/translations.json', 'web/privacy.html']) {
      expect(names.allMatches(File(path).readAsStringSync()).map((m) => m[0]), isEmpty, reason: path);
    }
  });

  // What the privacy policy says about the internet; a change also changes web/privacy.html, the texts of "privacy"
  // and docs/store/.
  test('the Android app asks for no permission, and no code of the app opens a connection', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, isNot(contains('uses-permission')));
    final network = RegExp(r'\b(HttpClient|Socket|WebSocket|NetworkImage|NetworkAssetBundle)\b|Image\.network|package:(http|shelf)');
    final sources = [
      Directory('lib'),
      for (final package in Directory('../packages').listSync().whereType<Directory>()) Directory('${package.path}/lib'),
    ].expand((folder) => folder.listSync(recursive: true)).whereType<File>().where((f) => f.path.endsWith('.dart'));
    expect([for (final file in sources) if (network.hasMatch(file.readAsStringSync())) file.path], isEmpty);
  });

  testWidgets('the licences of the fonts are listed with those of the packages', (tester) async {
    final names = await tester.runAsync(() async => [await for (final e in appLicences()) ...e.packages]);
    expect(names, containsAll(['Material Icons', 'Roboto']));
  });

  testWidgets('licences that do not load say so', (tester) async {
    await show(tester, from: () => Stream<LicenseEntry>.error(StateError('no licences')));
    await tap(tester, 'about-licences');
    expect(find.text('The licences could not be loaded.'), findsOneWidget);
    await tap(tester, 'morePageBack');
    expect(find.byKey(const ValueKey('about-privacy')), findsOneWidget);
  });

  testWidgets('the list of packages keeps its place', (tester) async {
    await show(tester,
        from: () => Stream.fromIterable(
            [for (var i = 10; i < 70; i++) LicenseEntryWithLineBreaks(['package$i'], 'Text $i')]));
    await tap(tester, 'about-licences');
    await tester.scrollUntilVisible(find.text('package50'), 300, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('package50'));
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(find.text('package50')).dy;
    await tap(tester, 'about-package-package50');
    await tap(tester, 'morePageBack');
    expect(tester.getTopLeft(find.text('package50')).dy, before);
  });

  testWidgets('the language of the legal texts is kept from page to page, and back leads one level up', (tester) async {
    await show(tester);
    await tap(tester, 'about-privacy');
    expect(find.text('Privacy policy'), findsOneWidget);
    await tap(tester, 'about-language-de');
    expect(find.text('Datenschutzerklärung'), findsOneWidget);
    await tap(tester, 'morePageBack');
    await tap(tester, 'about-imprint');
    expect(find.text('Impressum'), findsOneWidget);

    // The back button of a phone: one level up, then the window closes.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('about-imprint')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AboutWindow), findsNothing);
  });

  testWidgets('the licences: packages in order, the text of one, back to the list; ✕ closes', (tester) async {
    await show(tester);
    await tap(tester, 'about-licences');
    expect(tester.getTopLeft(find.text('alpha')).dy, lessThan(tester.getTopLeft(find.text('zebra')).dy));
    expect(find.text('2 licences'), findsOneWidget);
    expect(find.text('1 licence'), findsOneWidget);
    await tap(tester, 'about-package-alpha');
    expect(find.text('Alpha licence text'), findsOneWidget);
    expect(find.text('A second text'), findsOneWidget);
    await tap(tester, 'morePageBack');
    expect(find.text('zebra'), findsOneWidget);
    await tap(tester, 'hudWindowClose');
    expect(find.byType(AboutWindow), findsNothing);
  });

  for (final size in const [Size(360, 640), Size(800, 330)]) {
    testWidgets('every page fits ${size.width.toInt()}x${size.height.toInt()} with large text', (tester) async {
      await show(tester, size: size, textScale: 1.6);
      for (final page in ['privacy', 'imprint', 'credits', 'licences']) {
        await tester.scrollUntilVisible(find.byKey(ValueKey('about-$page')), 40, scrollable: find.byType(Scrollable).first);
        await tester.ensureVisible(find.byKey(ValueKey('about-$page')));
        await tester.pumpAndSettle();
        await tap(tester, 'about-$page');
        expect(tester.takeException(), isNull, reason: page);
        for (final key in ['morePageBack', 'hudWindowClose']) {
          expect(tester.getSize(find.byKey(ValueKey(key))).shortestSide, greaterThanOrEqualTo(48));
        }
        await tap(tester, 'morePageBack');
      }
    });
  }
}
