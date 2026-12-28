import 'dart:convert';
import 'dart:io';

// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/screens/about/about_window.dart';
import 'package:flutter_city_frontend/services/app_info.dart';
import 'package:flutter_city_frontend/services/problem_report.dart';
import 'package:flutter_city_frontend/ui3d/hud/report_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => debugBuildNumber = null);

  Future<List<String>> pumpPage(WidgetTester tester, {int? round, String? mission, bool mailApp = true}) async {
    final sent = <String>[];
    final real = launchMail;
    addTearDown(() => launchMail = real);
    launchMail = (uri) async {
      sent.add(uri.toString());
      return mailApp;
    };
    await tester.pumpWidget(ProviderScope(
        child: MaterialApp(home: Scaffold(body: ReportProblemPage(round: round, mission: mission)))));
    return sent;
  }

  String details(WidgetTester tester) =>
      tester.widget<SelectableText>(find.byKey(const ValueKey('reportDetails'))).data!;

  testWidgets('the details name version and build, and the game only while one runs', (tester) async {
    debugBuildNumber = '512';
    await pumpPage(tester, round: 12);
    expect(details(tester), startsWith('Version $appVersion (Build 512)\nPlatform: Android'));
    expect(details(tester), contains('\nRound 12'));
    expect(details(tester), isNot(contains('Mission')));
  });

  testWidgets('a build without a number shows no empty brackets, and no game no round', (tester) async {
    await pumpPage(tester);
    expect(details(tester).split('\n').first, 'Version $appVersion');
    expect(details(tester), isNot(contains('Round')));
  });

  testWidgets('"Write email" fills in the mail, with %20 for spaces, and sends nothing before', (tester) async {
    debugBuildNumber = '512';
    final sent = await pumpPage(tester, round: 3, mission: 'alesia');
    expect(sent, isEmpty);
    await tester.tap(find.byKey(const ValueKey('reportWrite')));
    await tester.pump();
    expect(sent.single, startsWith('mailto:$supportAddress?subject=Rivalburg%3A%20problem%20(build%20512)&body='));
    expect(sent.single, isNot(contains('+')));
    final body = Uri.decodeComponent(sent.single.split('&body=').last);
    expect(body, startsWith('What happened?\r\n\r\n\r\n\r\nVersion'));
    expect(body, contains('Mission: alesia'));
    expect(find.byKey(const ValueKey('reportStatus')), findsNothing);
  });

  testWidgets('without a mail app the window says so; "Copy" copies address and details', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    await pumpPage(tester, mailApp: false);
    await tester.tap(find.byKey(const ValueKey('reportWrite')));
    await tester.pump();
    expect(find.textContaining('No email app found'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('reportCopy')));
    await tester.pump();
    expect(find.textContaining('Copied.'), findsOneWidget);
    expect(copied, 'To: $supportAddress\n\n${details(tester)}');
  });

  for (final size in const [Size(844, 390), Size(800, 330)]) {
    testWidgets('in a low window ${size.width.toInt()}x${size.height.toInt()} both buttons and the status are seen without scrolling',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: AboutWindow())));
      await tester.tap(find.byKey(const ValueKey('about-report')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('reportCopy')));
      await tester.pumpAndSettle();
      final window = tester.getRect(find.byKey(const ValueKey('reportPage')));
      for (final key in ['reportCopy', 'reportWrite', 'reportStatus']) {
        expect(tester.getRect(find.byKey(ValueKey(key))).bottom, lessThanOrEqualTo(window.bottom), reason: key);
      }
    });
  }

  testWidgets('"About" leads to it and back', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: AboutWindow())));
    await tester.tap(find.byKey(const ValueKey('about-report')));
    await tester.pump();
    expect(find.byKey(const ValueKey('reportPage')), findsOneWidget);
  });

  test('umlauts and line breaks arrive as they were written', () {
    final mail = problemMail(subject: 'Rivalburg: Problem', body: 'Was ist passiert?\nStraße & Überfall + 100 %');
    final body = Uri.decodeComponent(mail.toString().split('&body=').last);
    expect(body, 'Was ist passiert?\r\nStraße & Überfall + 100 %');
  });

  test('the address is the one of the legal notice and the privacy policy', () {
    final texts = jsonDecode(File('assets/i18n/translations.json').readAsStringSync()) as Map<String, dynamic>;
    final english = texts['en'] as Map<String, dynamic>;
    for (final page in ['imprint', 'privacy']) {
      for (final language in ['de', 'en']) {
        expect(jsonEncode((english[page] as Map)[language]), contains(supportAddress), reason: '$language $page');
      }
    }
  });
}
