import 'dart:convert';
import 'dart:io';

// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/start/playstyles.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_city_frontend/services/auto_harvest/worker_autopilot.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/repair_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/research_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/training_settings.dart';
import 'package:flutter_city_frontend/services/first_steps/first_steps.dart';
import 'package:flutter_city_frontend/ui_scene/map_style.dart';
import 'package:flutter_city_frontend/screens/start/start_screen.dart';
import 'package:flutter_city_frontend/ui3d/hud/keys_window.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The translations file: everything the app asks for is in it, and the language follows the device.
void main() {
  final source = File(AppTexts.asset).readAsStringSync();
  final file = jsonDecode(source) as Map<String, dynamic>;

  /// "section:path.to.key" -> text, for one language of the file.
  Map<String, String> leaves(String language) {
    final out = <String, String>{};
    void walk(String prefix, Map<String, dynamic> map) {
      for (final e in map.entries) {
        final key = prefix.isEmpty ? '${e.key}:' : (prefix.endsWith(':') ? '$prefix${e.key}' : '$prefix.${e.key}');
        final value = e.value;
        if (value is Map<String, dynamic>) {
          walk(key, value);
        } else {
          out[key] = value as String;
        }
      }
    }

    walk('', file[language] as Map<String, dynamic>);
    return out;
  }

  final english = leaves('en');

  test('every key the code asks for is in the English block', () {
    final key = RegExp(r"'([a-z][A-Za-z]*:[a-z][A-Za-z0-9_.]*)'");
    // The names of widgets (ValueKey('sendBuild:none')) look like keys of texts and are none.
    final widgetName = RegExp(r"Key(<\w+>)?\('[^']*'\)");
    final asked = <String>{};
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final text = f.readAsStringSync();
      if (!text.contains("l10n/app_texts.dart';") && !text.contains("l10n/engine_texts.dart';")) continue;
      asked.addAll(key.allMatches(text.replaceAll(widgetName, '')).map((m) => m[1]!).where((k) => !k.startsWith('dart:') && !k.startsWith('package:')));
    }
    expect(asked.length, greaterThan(100), reason: 'the scan finds the keys');
    expect(asked.difference(english.keys.toSet()), isEmpty);
  });

  test('tr follows the language the app has loaded', () async {
    addTearDown(() => AppTexts.use(source));
    AppTexts.use('{"en":{"x":{"hi":"Hello {{name}}"}},"de":{"x":{"hi":"Hallo {{name}}"}}}');
    final delegate = AppTexts.delegates.first;
    await delegate.load(const Locale('de'));
    expect(tr('x:hi', args: {'name': 'Ada'}), 'Hallo Ada');
    await delegate.load(const Locale('en'));
    expect(tr('x:hi', args: {'name': 'Ada'}), 'Hello Ada');
  });

  test('the choices that are named after their enum value have their texts', () {
    final keys = <String>{
      for (final m in ExploreMode.values) ...['exploreMode:${m.name}.title', 'exploreMode:${m.name}.help'],
      for (final m in WorkerMode.values) ...['workerMode:${m.name}.title', 'workerMode:${m.name}.help', 'workerMode:${m.name}.inSentence'],
      for (final m in ControlMode.values) ...['controlMode:${m.name}.title', 'controlMode:${m.name}.help'],
      for (final a in AutopilotArea.values) 'autopilotArea:${a.name}.title',
      for (final g in ResearchGoal.values) ...['researchGoal:${g.name}.title', 'researchGoal:${g.name}.help'],
      for (final p in ResearchPreference.values) 'researchPreference:${p.name}.title',
      for (final s in RepairScope.values) ...['repairScope:${s.name}.title', 'repairScope:${s.name}.help', 'repairScope:${s.name}.inSentence'],
      for (final w in TrainWhen.values) 'trainWhen:${w.name}.title',
      for (final f in FirstStep.values) ...['firstSteps:${f.name}.title', 'firstSteps:${f.name}.hint'],
      for (final s in MapStyle.values) 'mapStyle:${s.name}',
    };
    expect(keys.difference(english.keys.toSet()), isEmpty);
  });

  test('keys the code puts together have their texts', () {
    for (final group in KeysWindow.groups.entries) {
      expect(english, contains('keysWindow:${group.key}'));
      for (final line in group.value) {
        expect(english, contains('keysWindow:${line.$2}'));
      }
    }
    // Sentences about deals and incidents are asked for by their name alone (t_('termSight'), s('incidentCyber')).
    final details = File('lib/ui3d/hud/diplomacy_details.dart').readAsStringSync();
    final names = RegExp(r"\b(?:t_|s)\('(\w+)'").allMatches(details).map((m) => 'diplomacyDetails:${m[1]}').toSet();
    expect(names.length, greaterThan(20), reason: 'the scan finds the names');
    expect(names.difference(english.keys.toSet()), isEmpty);
  });

  test('what the engine names has a text, the same as its English name', () {
    for (final d in AiDifficulty.values) {
      expect(english['difficulty:${d.name}.name'], d.label, reason: d.name);
    }
    for (final v in CitySpacing.values) {
      expect(english['citySpacing:${v.name}'], v.label);
    }
    for (final v in StartDistance.values) {
      expect(english['startDistance:${v.name}'], v.label);
    }
    for (final v in WorldStyle.values) {
      expect(english['worldStyle:${v.name}'], v.label);
    }
    for (final v in EventFrequency.values) {
      expect(english['eventFrequency:${v.name}.name'], v.label);
      expect(english['eventFrequency:${v.name}.description'], v.description);
    }
    for (final info in LevelInfo.ladder) {
      expect(english['difficulty:${info.level.name}.blurb'], isNotEmpty, reason: info.level.name);
    }
    for (final s in PlayStyle.all) {
      expect(english['playStyle:${s.doctrine ?? 'strategist'}.name'], isNotEmpty, reason: '${s.doctrine}');
      expect(english['playStyle:${s.doctrine ?? 'strategist'}.line'], isNotEmpty, reason: '${s.doctrine}');
    }
  });

  test('every scenario of the catalog has its texts, and every faction its name', () async {
    for (final s in ScenarioCatalog.all) {
      expect(english['scenario:${s.id}.title'], s.title);
      expect(english['scenario:${s.id}.blurb'], s.blurb);
      expect(english['scenario:${s.id}.group'], s.group);
      expect(english['noun:${s.factionNoun}'], s.factionNoun);
      expect(english['noun:${s.factionNoun}_plural'], s.factionNounPlural);
      final start = s.start as SiteStart;
      await Maps.ensureLoaded(start.mapId, layerId: start.regions, loader: (path) async => File(path).readAsBytesSync());
      for (final f in start.factionsOn(Maps.layerOf(start.regions))) {
        expect(english['faction:${s.id}.${f.id}'], f.name, reason: '${s.id} ${f.id}');
      }
    }
  });

  test('another language has no key and no placeholder that English lacks', () {
    Set<String> placeholders(String text) => RegExp(r'\{\{(\w+)\}\}').allMatches(text).map((m) => m[1]!).toSet();
    for (final language in file.keys.where((l) => l != 'en')) {
      for (final e in leaves(language).entries) {
        // "name_plural", "name_country": a form or variant of "name".
        final base = english.containsKey(e.key) ? e.key : e.key.replaceFirst(RegExp(r'_[A-Za-z0-9]+$'), '');
        expect(english, contains(base), reason: '$language ${e.key}');
        expect(placeholders(e.value).difference(placeholders(english[base]!)), isEmpty, reason: '$language ${e.key}');
      }
    }
  });

  group('the language of the device', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      // A German block with a single text, as the start of a translation would be.
      AppTexts.use(jsonEncode({
        ...file,
        'de': {
          'start': {'newFreeGame': 'Neues freies Spiel'}
        }
      }));
    });
    tearDown(() => AppTexts.use(source));

    Future<void> open(WidgetTester tester, Locale device) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.localesTestValue = [device];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      await tester.pumpWidget(ProviderScope(
          child: MaterialApp(localizationsDelegates: AppTexts.delegates, supportedLocales: AppTexts.locales, home: const StartScreen())));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    testWidgets('a German device shows the German texts, and English for what German lacks', (tester) async {
      await open(tester, const Locale('de', 'DE'));
      expect(find.text('Neues freies Spiel'), findsOneWidget);
      expect(find.text('Scenario Game'), findsOneWidget);
    });

    testWidgets('a device in a language the file lacks shows English', (tester) async {
      await open(tester, const Locale('fr', 'FR'));
      expect(find.text('New free game'), findsOneWidget);
      expect(find.text('Neues freies Spiel'), findsNothing);
    });
  });

  testWidgets('the file is in the app bundle', (tester) async {
    await tester.runAsync(() => AppTexts.load());
    expect(AppTexts.locales.first, const Locale('en'));
    expect(AppTexts.forLocale(const Locale('en')).t('start:continue'), 'Continue');
  });
}
