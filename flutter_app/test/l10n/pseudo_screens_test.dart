import 'dart:io';

// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/screens/start/campaign_screen.dart';
import 'package:flutter_city_frontend/screens/start/game_options_panel.dart';
import 'package:flutter_city_frontend/screens/start/game_setup_screen.dart';
import 'package:flutter_city_frontend/screens/start/load_game_screen.dart';
import 'package:flutter_city_frontend/screens/start/scenario_menu_screen.dart';
import 'package:flutter_city_frontend/screens/start/start_screen.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_window.dart';
import 'package:flutter_city_frontend/ui3d/hud/autopilot_hub.dart';
import 'package:flutter_city_frontend/ui3d/hud/cyber_panel.dart';
import 'package:flutter_city_frontend/ui3d/hud/deal_builder.dart';
import 'package:flutter_city_frontend/ui3d/hud/diplomacy_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_gift.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_help.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_nav.dart';
import 'package:flutter_city_frontend/ui3d/hud/keys_window.dart';
import 'package:flutter_city_frontend/ui3d/hud/mastery_panel.dart';
import 'package:flutter_city_frontend/ui3d/hud/save_load_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/stats_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/tech_tree_3d.dart';
import 'package:flutter_city_frontend/widgets/architect_autopilot_sheet.dart';
import 'package:flutter_city_frontend/widgets/auto_upgrade_sheet.dart';
import 'package:flutter_city_frontend/widgets/combat_autopilot_sheet.dart';
import 'package:flutter_city_frontend/widgets/repair_autopilot_sheet.dart';
import 'package:flutter_city_frontend/widgets/research_autopilot_sheet.dart';
import 'package:flutter_city_frontend/widgets/rotation_autopilot_sheet.dart';
import 'package:flutter_city_frontend/widgets/settler_autopilot_sheet.dart';
import 'package:flutter_city_frontend/widgets/training_autopilot_sheet.dart';
import 'package:flutter_city_frontend/widgets/worker_autopilot_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui3d/era_world.dart';
import 'pseudo_language.dart';

// Every screen in a made-up language (pseudo_language.dart): each text of the translations file is marked «like this»
// and is about a third longer. What shows without marks did not come from the file; what overflows or is cut off has no
// room for a longer language. Each screen is shown on a phone, upright and held sideways.
//
// A new screen belongs in one of the three tables below.

const _sizes = {'portrait': Size(390, 844), 'landscape': Size(844, 390)};

/// Screens that fill the window.
final _pages = <String, Widget Function()>{
  'start': () => const StartScreen(),
  'start with a save': () => const StartScreen(),
  'new game': () => const GameSetupScreen(initial: GameSetup()),
  'options of a new game': () => Scaffold(body: SingleChildScrollView(child: GameOptionsPanel(setup: const GameSetup(), onChanged: (_) {}))),
  'load game': () => const LoadGameScreen(),
  'load game with a save': () => const LoadGameScreen(),
  'campaign': () => const CampaignScreen(),
  'scenarios': () => const ScenarioMenuScreen(),
  'game': () => const GameScreen(),
  'game with a unit': () => const GameScreen(),
  'game with a city': () => const GameScreen(),
  'mastery': () => const Scaffold(body: MasteryPanel()),
};

/// Windows, dialogs and sheets, opened over an empty screen.
final _windows = <String, void Function(BuildContext)>{
  'encyclopedia': CodexWindow.open,
  'more': (context) => MoreWindow.show(context,
      onEras: () {},
      data: MoreMenuData(
          onAction: (_) {},
          canLeaveToMenu: true,
          defenseView: false,
          onDefenseView: () {},
          onWorldMap: () {},
          onJumpToFirstCity: () {},
          onJumpToSettler: () {},
          onJumpToEnemyHQ: () {},
          onReport: () {},
          reportCount: 2,
          onNeeds: () {},
          needs: 1)),
  'research': TechTree3D.show,
  'diplomacy': Diplomacy3D.show,
  'deal': (context) => DealBuilder.show(context, me: 'h', other: 'c', otherName: 'Rival 3'),
  'statistics': Stats3D.show,
  'cyber': CyberWindow.show,
  'save': (context) => SaveLoad3D.show(context, saving: true),
  'keys': KeysWindow.show,
  'era gift': EraGiftDialog.show,
  'era help': EraHelp.show,
  'buy mastery': (context) => MasteryBuyDialog.show(context, MasteryLine.ranged),
  'autopilot': AutopilotHub.show,
  'autopilot of workers': WorkerAutopilotSheet.show,
  'autopilot of architects': ArchitectAutopilotSheet.show,
  'autopilot of upgrades': AutoUpgradeSheet.show,
  'autopilot of combat': CombatAutopilotSheet.show,
  'autopilot of repairs': RepairAutopilotSheet.show,
  'autopilot of research': ResearchAutopilotSheet.show,
  'autopilot of rotation': RotationAutopilotSheet.show,
  'autopilot of settlers': SettlerAutopilotSheet.show,
  'autopilot of training': TrainingAutopilotSheet.show,
};

/// What is selected on the game screen before it is looked at.
final _selections = <String, void Function(ProviderContainer)>{
  'game with a unit': (c) => c.read(gameControllerProvider).selectUnit(c.read(gameStateProvider).units.firstWhere((u) => u.ownerID == 'h').id),
  'game with a city': (c) => c.read(gameControllerProvider).selectBuilding(
      c.read(gameStateProvider).buildings.firstWhere((b) => b.ownerID == 'h' && b.type == BuildingType.cityCenter).id),
};

/// What is found on a screen today: "screen orientation" -> how many things overflow, how many texts are cut off, and
/// the words shown without marks. Nothing is added for new work: translate the text, or give it room. A spot that is
/// fixed leaves the list.
const _known = <String, ({int overflows, int cut, List<String> unmarked})>{
  // The buttons of the start screen reach below a phone held sideways. In English too.
  'start landscape': (overflows: 1, cut: 0, unmarked: []),
  'start with a save landscape': (overflows: 1, cut: 0, unmarked: []),
  // What was saved, on the button that continues it.
  'start with a save portrait': (overflows: 0, cut: 1, unmarked: []),
  // The name of a scenario and the row of a rival.
  'scenarios portrait': (overflows: 0, cut: 1, unmarked: []),
  'new game landscape': (overflows: 0, cut: 1, unmarked: []),
  // "Research" in the bar and the era next to it.
  'game portrait': (overflows: 0, cut: 2, unmarked: []),
  'game with a unit portrait': (overflows: 0, cut: 2, unmarked: []),
  'game with a city portrait': (overflows: 0, cut: 2, unmarked: []),
  'game landscape': (overflows: 0, cut: 1, unmarked: []),
  'game with a unit landscape': (overflows: 0, cut: 1, unmarked: []),
  'game with a city landscape': (overflows: 0, cut: 1, unmarked: []),
  // The tabs and the filters of the research tree.
  'research portrait': (overflows: 0, cut: 2, unmarked: []),
  'research landscape': (overflows: 0, cut: 4, unmarked: []),
  // The title of the gift of a new era.
  'era gift portrait': (overflows: 0, cut: 1, unmarked: []),
  // The name offered for a saved game is stored with it and stays English.
  'save portrait': (overflows: 0, cut: 0, unmarked: ['Save']),
  'save landscape': (overflows: 0, cut: 0, unmarked: ['Save']),
  // Esc is written on the key like that in every language.
  'keys portrait': (overflows: 0, cut: 0, unmarked: ['Esc']),
  'keys landscape': (overflows: 0, cut: 0, unmarked: ['Esc']),
};

const _nothing = (overflows: 0, cut: 0, unmarked: <String>[]);

final _openKey = UniqueKey();

/// Real letters: the test font draws each as a square, about twice as wide.
Future<void> _loadFonts() async {
  final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  // Georgia (the title of the start screen) is not there: Roboto stands in.
  for (final family in ['Roboto', 'Georgia']) {
    final loader = FontLoader(family);
    for (final file in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']) {
      loader.addFont(Future.value(ByteData.sublistView(File('$fonts/$file').readAsBytesSync())));
    }
    await loader.load();
  }
}

Future<void> _settle(WidgetTester tester) async {
  // Not pumpAndSettle: the game screen never comes to rest.
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// The words of [text] that did not come from the translations file. Names are part of the game, not of a language.
Iterable<String> _unmarkedWords(String text, GameState state) {
  var rest = untranslatedPart(text);
  final names = [
    for (final player in state.playerManager.players.values) player.name,
    for (final b in state.buildings)
      if (b.type == BuildingType.cityCenter) CityArea.of(state).nameOf(b.id),
  ];
  for (final name in names) {
    rest = rest.replaceAll(name, ' ');
  }
  // Roman numerals (the eras).
  rest = rest.replaceAll(RegExp(r'\b[IVX]+\b'), ' ');
  return RegExp(r'[A-Za-z]{2,}').allMatches(rest).map((m) => m[0]!);
}

void main() {
  setUpAll(() async {
    AppTexts.use(pseudoTranslations(File(AppTexts.asset).readAsStringSync()));
    await _loadFonts();
    Campaign.install();
  });

  test('the made-up language marks and lengthens each text and keeps its placeholders', () {
    final made = pseudoText('Attack {{count}} cities');
    expect(made, startsWith(open));
    expect(made, endsWith(close));
    expect(made, contains('{{count}}'));
    expect(made.length, greaterThan('Attack {{count}} cities'.length + 4));
    expect(untranslatedPart('${pseudoText('Buy ${pseudoText('Knights')}')}: 3 Wood'), matches(r'^\s*: 3 Wood$'));
    expect(untranslatedPart('${open}cut by the co'), matches(r'^\s*$'));
  });

  test('the list of what is known names screens that exist', () {
    final screens = {for (final name in [..._pages.keys, ..._windows.keys]) for (final o in _sizes.keys) '$name $o'};
    expect(_known.keys.toSet().difference(screens), isEmpty);
  });

  for (final MapEntry(key: orientation, value: size) in _sizes.entries) {
    for (final name in [..._pages.keys, ..._windows.keys]) {
      final id = '$name $orientation';
      testWidgets(id, (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final container = ProviderContainer();
        addTearDown(container.dispose);
        final state = eraWorld();
        container.read(gameStateProvider.notifier).loadGameState(state);
        if (name.endsWith('with a save')) await tester.runAsync(() => SaveGameService.autoSave(state));

        final errors = <String>[];
        final onError = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details.exceptionAsString().split('\n').first);
        final unmarked = <String>[];
        final cut = <String>{};
        try {
          final home = _pages[name]?.call() ??
              Builder(
                  builder: (context) => Scaffold(
                      body: Center(child: TextButton(key: _openKey, onPressed: () => _windows[name]!(context), child: const SizedBox.square(dimension: 48)))));
          await tester.pumpWidget(UncontrolledProviderScope(
              container: container,
              child: MaterialApp(theme: AppTheme.lightTheme, localizationsDelegates: AppTexts.delegates, supportedLocales: AppTexts.locales, home: home)));
          await _settle(tester);
          if (_windows.containsKey(name)) await tester.tap(find.byKey(_openKey));
          _selections[name]?.call(container);
          await _settle(tester);
          final shown = container.read(gameStateProvider);
          for (final paragraph in tester.allRenderObjects.whereType<RenderParagraph>()) {
            final text = paragraph.text.toPlainText(includeSemanticsLabels: false);
            unmarked.addAll(_unmarkedWords(text, shown));
            if (paragraph.didExceedMaxLines && text.contains(open)) cut.add(text);
          }
        } finally {
          FlutterError.onError = onError;
        }
        // Lets what the screen started run out, so that no timer is left over.
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));

        expect(errors.where((e) => !e.contains('overflowed')), isEmpty);
        final known = _known[id] ?? _nothing;
        expect(
            {'overflows': errors.length, 'cut off': cut.length, 'unmarked': unmarked.toSet().toList()..sort()},
            {'overflows': known.overflows, 'cut off': known.cut, 'unmarked': known.unmarked},
            reason: '$id, with every text a third longer and marked $open$close.\n'
                'Overflows: ${errors.join(' | ')}\nCut off: ${cut.join(' | ')}\n'
                'Unmarked words did not come from translations.json (docs/i18n.md). If it got better, update _known.');
      });
    }
  }
}
