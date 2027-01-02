import 'dart:io';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';

// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_moment.dart';
import 'package:flutter_city_frontend/ui3d/hud/part_news.dart';
import 'package:flutter_city_frontend/ui3d/hud/part_stamp.dart';
import 'package:flutter_city_frontend/screens/about/about_window.dart';
import 'package:flutter_city_frontend/ui3d/hud/report_page.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_window.dart';
import 'package:flutter_city_frontend/widgets/music_window.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/editor/map_draft.dart';
import 'package:flutter_city_frontend/screens/editor/map_text_dialogs.dart';
import 'package:flutter_city_frontend/screens/editor/my_maps_screen.dart';
import 'package:flutter_city_frontend/screens/editor/shape_screen.dart';
import 'package:flutter_city_frontend/screens/editor/starts_screen.dart';
import 'package:flutter_city_frontend/services/map_library.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/screens/start/campaign_screen.dart';
import 'package:flutter_city_frontend/screens/start/mission_briefing_screen.dart';
import 'package:flutter_city_frontend/screens/start/mission_road_screen.dart';
import 'package:flutter_city_frontend/screens/start/game_options_panel.dart';
import 'package:flutter_city_frontend/screens/start/game_setup_screen.dart';
import 'package:flutter_city_frontend/screens/start/load_game_screen.dart';
import 'package:flutter_city_frontend/screens/start/scenario_menu_screen.dart';
import 'package:flutter_city_frontend/screens/start/start_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_save.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/screens/start/removed_mission_dialog.dart';
import 'package:flutter_city_frontend/ui3d/hud/battle_moments.dart';
import 'package:flutter_city_frontend/ui3d/hud/battle_view.dart';
import 'package:flutter_city_frontend/ui3d/hud/mission_panel.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_section.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_window.dart';
import 'package:flutter_city_frontend/ui3d/hud/autopilot_hub.dart';
import 'package:flutter_city_frontend/ui3d/hud/cyber_panel.dart';
import 'package:flutter_city_frontend/ui3d/hud/deal_builder.dart';
import 'package:flutter_city_frontend/ui3d/hud/diplomacy_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_gift.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_help.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_nav.dart';
import 'package:flutter_city_frontend/ui3d/hud/troop_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/keys_window.dart';
import 'package:flutter_city_frontend/ui3d/hud/mastery_panel.dart';
import 'package:flutter_city_frontend/ui3d/hud/save_load_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/stats_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/tech_tree_3d.dart';
import 'package:flutter_city_frontend/ui3d/army/army_overview.dart';
import 'package:flutter_city_frontend/ui3d/army/army_sheet.dart';
import 'package:flutter_city_frontend/widgets/architect_autopilot_sheet.dart';
import 'package:flutter_city_frontend/widgets/auto_upgrade_sheet.dart';
import 'package:flutter_city_frontend/widgets/combat_autopilot_sheet.dart';
import 'package:flutter_city_frontend/widgets/repair_autopilot_sheet.dart';
import 'package:flutter_city_frontend/services/air/air_draft.dart';
import 'package:flutter_city_frontend/widgets/research_autopilot_sheet.dart';
import 'package:flutter_city_frontend/widgets/rotation_autopilot_sheet.dart';
import 'package:flutter_city_frontend/widgets/settler_autopilot_sheet.dart';
import 'package:flutter_city_frontend/widgets/training_autopilot_sheet.dart';
import 'package:flutter_city_frontend/widgets/worker_autopilot_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:flutter_city_frontend/screens/store/full_version_window.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui3d/alesia_world.dart';
import '../ui3d/era_world.dart';
import '../ui3d/upgrade_world.dart';
import 'pseudo_language.dart';
import '../store/fake_shop.dart';

// The main screens and windows in a made-up language (pseudo_language.dart): each text of the translations file is
// marked «like this» and is about a third longer. What shows without marks did not come from the file; what overflows,
// is cut off or breaks a word has no room for a longer language. Each is shown on a phone, upright and held sideways,
// as it opens: other tabs, and what a game only offers later, are not looked at.
//
// A new screen or window belongs in one of the tables below.

const _sizes = {'portrait': Size(390, 844), 'landscape': Size(844, 390)};

/// The map of the player that the screens of the map editor show (its name is a number: a name is not translated).
const _recipe = MapRecipe(shape: MapShape.island, seed: 7);
final _ownMap = SavedMap(key: 'map.1', map: MapShapes.generate(_recipe, name: '1'), recipe: _recipe, changed: DateTime(2026));

Widget _actPanel({int? turn}) => Scaffold(
    body: Align(
        alignment: Alignment.topLeft,
        child: Padding(
            padding: const EdgeInsets.only(left: 60, top: 60),
            child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 200), child: MissionPanel(state: alesiaStart().copyWith(turn: turn))))));

GameState _boats() {
  final s = ScenarioStart.build(Campaign.byId('varga_10')!.resolve(const GameSetup()), worldSeed: 1).state;
  return s.copyWith(scenario: s.scenario!.withObjectives(s.scenario!.objectives!.copyWith(stage: 'corridor')));
}

/// A great battle that counts a named group.
Widget _boatPanel() => Scaffold(
    body: Align(
        alignment: Alignment.topLeft,
        child: Padding(
            padding: const EdgeInsets.only(left: 60, top: 60),
            child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 200), child: MissionPanel(state: _boats(), onLookAt: (_) {})))));

/// Screens that fill the window.
final _pages = <String, Widget Function()>{
  'start': () => const StartScreen(),
  'start with a save': () => const StartScreen(),
  'new game': () => const GameSetupScreen(initial: GameSetup()),
  'options of a new game': () => Scaffold(body: SingleChildScrollView(child: GameOptionsPanel(setup: const GameSetup(), onChanged: (_) {}))),
  'new game on my map': () => GameSetupScreen(initial: const GameSetup(), initialMine: const GameSetup(), openOnMine: true, initialMap: _ownMap),
  'my maps': () => const MyMapsScreen(),
  'my maps with a map': () => const MyMapsScreen(),
  'map shape': () => ShapeScreen(draft: MapDraft.shaped(_recipe, name: '1')),
  'map starts': () => StartsScreen(draft: MapDraft.shaped(_recipe, name: '1')),
  // Starts on top of each other's ground: the list of problems.
  'map starts with problems': () => StartsScreen(draft: MapDraft(map: DrawnMap(name: '1', rows: _ownMap.map.rows, starts: const [(0, 0), (2, 0)]))),
  'load game': () => const LoadGameScreen(),
  'load game with a save': () => const LoadGameScreen(),
  'campaign': () => const CampaignScreen(),
  'campaign list': () => const CampaignScreen(),
  'campaign road': () => MissionRoadScreen(chapter: Campaign.chapters.last, stars: const {'caesar_01': 2}),
  'briefing': () => MissionBriefingScreen(mission: Campaign.byId('foundations_09')!),
  'briefing of a great battle': () => MissionBriefingScreen(mission: Campaign.byId('caesar_05')!),
  'briefing with its story': () => MissionBriefingScreen(mission: Campaign.byId('hannibal_07')!),
  'scenarios': () => const ScenarioMenuScreen(),
  'game': () => const GameScreen(),
  'game with a unit': () => const GameScreen(),
  'game with a city': () => const GameScreen(),
  'game with the defence view': () => const GameScreen(),
  'game with a hangar': () => const GameScreen(),
  'game with aircraft to relocate': () => const GameScreen(),
  'game with an air attack to confirm': () => const GameScreen(),
  'game with troops to airlift': () => const GameScreen(),
  // Units gathered from several tiles, and what an order to them asks.
  'game with a group': () => const GameScreen(),
  'game with a group to attack': () => const GameScreen(),
  'game with a group to move': () => const GameScreen(),
  'game with a group to march': () => const GameScreen(),
  // The act panel by itself, in a quarter of the height as on the map (the HUD around it is the one of 'game').
  'units on their way': () => Builder(
      builder: (context) => Center(
              child: NoticeBanner(
            leading: const Icon(Icons.groups, size: 32),
            title: context.t('campaign:arrive.title'),
            text: [
              for (final kind in ['enemy', 'own', 'ally']) context.t('campaign:arrive.$kind', count: 2, args: {'count': 2})
            ].join('\n'),
            stay: const Duration(days: 1),
            onClose: _nothing,
            showLabel: context.t('campaign:showOnMap'),
            onShow: _nothing,
          ))),
  'a part of a mission done': () => const PartStamp(
      news: PartNews(
          mission: 'genghis_01', done: 1, total: 2, finished: ['camp'], goals: ['cart'], newEnemies: true, place: Position(x: 4, y: 16)),
      onDone: _nothing,
      onShow: _nothing),
  'great battle': () => _actPanel(),
  'great battle with its goals': () => _actPanel(),
  'great battle near its round limit': () => _actPanel(turn: 88),
  'great battle near its round limit with its goals': () => _actPanel(turn: 88),
  'great battle with a count': _boatPanel,
  'great battle with a count and with its goals': _boatPanel,
  'mastery': () => const Scaffold(body: MasteryPanel()),
  // A store build that has not bought the full version: its locks.
  'free start': () => const StartScreen(),
  'free new game': () => const GameSetupScreen(initial: GameSetup()),
  'free campaign': () => const CampaignScreen(showChapter: 'modern'),
  'free campaign list': () => const CampaignScreen(),
};

/// Windows, dialogs and sheets, opened over an empty screen.
final _windows = <String, void Function(BuildContext)>{
  'new act': (context) => showDialog<void>(
      context: context, builder: (_) => ActStamp(battle: BattleView.of(alesiaRelief(alesiaStart()))!, onDone: () {})),
  'army overview': (context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ArmyOverviewSheet(
          overview: ArmyOverview.of(upgradeWorld()),
          round: 3,
          marches: const [],
          harvest: const {},
          walls: const [],
          sentToBuild: 0,
          reminders: const ArmyReminders(),
          onReminders: (_) {},
          onNeed: (_) {},
          onPlace: (_) {},
          onSendPlace: (_) {},
          onMarch: (_) {},
          onCancelMarch: (_) {},
          onCancelAllMarches: () {},
          onStopHarvest: (_) {},
          onStopWall: (_) {},
          onUpgrade: (_) => 0,
          onEndTurn: () {},
          onClose: () {})),
  'army flees': (context) => showDialog<void>(context: context, builder: (_) => Center(child: FleeMessage(generalFell: true, onClose: () {}))),
  'army flees, too few': (context) =>
      showDialog<void>(context: context, builder: (_) => Center(child: FleeMessage(generalFell: false, onClose: () {}))),
  'save of a rebuilt mission': RemovedMissionDialog.ask,
  'encyclopedia': CodexWindow.open,
  'counter types': (context) => CodexWindow.open(context, target: CodexRef.counterTypes(CombatRole.footman)),
  'type of a unit': (context) => CodexWindow.open(context, target: CodexRef.unit(UnitType.antiTankGun)),
  'about': AboutWindow.open,
  'report a problem': (context) => HudWindow.show(context,
      HudWindow(title: context.t('report:title'), child: const ReportProblemPage(round: 12, mission: 'alesia'))),
  'music': MusicWindow.show,
  'more': (context) => MoreWindow.show(context,
      onEras: () {},
      data: MoreMenuData(
          onAction: (_) {},
          canLeaveToMenu: true,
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
  'map export': (context) => showDialog<void>(context: context, builder: (_) => const MapExportDialog(name: '1', text: 'STMAP1:1')),
  'map import': (context) => showDialog<void>(context: context, builder: (_) => const MapImportDialog(fallbackName: '1')),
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
  'free full version': FullVersionWindow.show,
  'free full version of a save': (context) => FullVersionWindow.show(context, savedGame: true),
  'free full version waiting': FullVersionWindow.show,
  'free full version without a store': FullVersionWindow.show,
};

void _firstUnit(ProviderContainer c) =>
    c.read(gameControllerProvider).selectUnit(c.read(gameStateProvider).units.firstWhere((u) => u.ownerID == 'h').id);

/// Where the group of the pseudo screens is sent (its units stand at x 0 to 2, y 90): at the enemy beside them, a step
/// away, far away.
const _groupOrders = {
  'game with a group to attack': Position(x: 3, y: 90),
  'game with a group to move': Position(x: 1, y: 91),
  'game with a group to march': Position(x: 1, y: 78),
};

/// What is selected on the game screen before it is looked at.
final _selections = <String, void Function(ProviderContainer)>{
  'game with a unit': _firstUnit,
  'game with a group': _firstUnit,
  'game with a group to attack': _firstUnit,
  'game with a group to move': _firstUnit,
  'game with a group to march': _firstUnit,
  'game with a city': (c) => c.read(gameControllerProvider).selectBuilding(
      c.read(gameStateProvider).buildings.firstWhere((b) => b.ownerID == 'h' && b.type == BuildingType.cityCenter).id),
};

/// What does not fit a longer language on one screen: how many things overflow, the texts that are cut off, those with
/// a word broken in the middle, and the words shown without marks.
class _Found {
  const _Found({this.overflows = 0, this.cut = const [], this.broken = const [], this.unmarked = const []});

  final int overflows;
  final List<String> cut, broken, unmarked;

  Map<String, Object> get map => {
        'overflows': overflows,
        'cut off': [...cut]..sort(),
        'broken words': [...broken]..sort(),
        'unmarked': [...unmarked]..sort(),
      };
}

/// What is found today: "screen orientation" -> findings. Nothing is added for new work: translate the text, or give it
/// room. A spot that is fixed leaves the list; a listed text that is reworded gets its entry replaced.
const _known = <String, _Found>{
  // The name of a scenario.
  'scenarios portrait': _Found(cut: ['«Sccennarrio Gaame»']),
  // The tabs and the filters of the research tree.
  'research portrait': _Found(cut: ['«Reeseearrch»', '«Alll brrannchhes»']),
  'research landscape': _Found(cut: ['«Reeseearrch»', '«Maasttery»', '«Alll brrannchhes»', 'III «Guunppowwder Agge»']),
  // A column of the deal window and one of the dialog that buys mastery.
  'deal portrait': _Found(broken: ['«Paaymment»']),
  'deal landscape': _Found(broken: ['«Paaymment»']),
  'buy mastery portrait': _Found(broken: ['«Duuraatiion»']),
  'buy mastery landscape': _Found(broken: ['«Duuraatiion»']),
  // The title of the gift of a new era.
  'era gift portrait': _Found(cut: ['«Chhooose: «Innfaanttry» → leeveel 1»']),
  // The name offered for a saved game is stored with it and stays English.
  'save portrait': _Found(unmarked: ['Save']),
  'save landscape': _Found(unmarked: ['Save']),
  // Esc is written on the key like that in every language.
  'keys portrait': _Found(unmarked: ['Esc']),
  'keys landscape': _Found(unmarked: ['Esc']),
};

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
    rest = rest.replaceAll(RegExp('(?<![A-Za-z])${RegExp.escape(name)}(?![A-Za-z])'), ' ');
  }
  // Roman numerals (the eras).
  rest = rest.replaceAll(RegExp(r'\b[IVX]+\b'), ' ');
  return RegExp(r'[A-Za-z]{2,}').allMatches(rest).map((m) => m[0]!);
}

void _nothing() {}

late String _hangarId;

/// [state] with two airfields of one's own, fighters on the first: its card shows the hangar.
GameState _based(GameState state) {
  final me = state.currentPlayerId;
  final mine = state.units.firstWhere((u) => u.ownerID == me).position;
  final first = Position(x: mine.x + 1, y: mine.y + 1);
  final field = Building.create(BuildingType.airfield, first, ownerID: me);
  _hangarId = field.id;
  return state.copyWith(buildings: [
    ...state.buildings,
    field,
    Building.create(BuildingType.airfield, Position(x: first.x + 4, y: first.y), ownerID: me),
  ], units: [
    ...state.units,
    for (var i = 0; i < 2; i++) UnitFactory.createUnit(UnitType.fighter, first, ownerID: me),
  ]);
}

/// [state] with the airfields of [_based], a helicopter on the first, a troop of one's own beside it and an enemy in
/// reach, at war: the state of the act panels of an attack and of an airlift.
GameState _sortie(GameState state) {
  final based = _based(state);
  final me = state.currentPlayerId;
  final other = state.playerManager.players.keys.firstWhere((id) => id != me);
  final first = based.buildings.firstWhere((b) => b.id == _hangarId).position;
  return based.copyWith(units: [
    ...based.units,
    UnitFactory.createUnit(UnitType.transportHelicopter, first, ownerID: me),
    UnitFactory.createUnit(UnitType.archer, Position(x: first.x, y: first.y + 2), ownerID: me),
    UnitFactory.createUnit(UnitType.archer, Position(x: first.x, y: first.y + 2), ownerID: me),
    UnitFactory.createUnit(UnitType.archer, Position(x: first.x + 2, y: first.y + 2), ownerID: other),
  ]).withEveryoneAtWar();
}

/// An order of [_sortie] as far as before its confirm button, or in the middle of the choice of troops.
AirDraft _draft(GameState state, {required bool lift}) {
  final base = state.buildings.firstWhere((b) => b.id == _hangarId).position;
  final type = lift ? UnitType.transportHelicopter : UnitType.fighter;
  final flyer = state.units.firstWhere((u) => u.type == type && u.position == base);
  final draft = AirDraft(
      playerId: state.currentPlayerId,
      order: lift ? AirOrder.airlift : AirOrder.attack,
      unitIds: [flyer.id],
      base: base);
  if (!lift) return draft.aimedAt(Position(x: base.x + 2, y: base.y + 2));
  final troops = Position(x: base.x, y: base.y + 2);
  return draft.lookingAt(troops).withPassengers([state.units.firstWhere((u) => u.position == troops).id]);
}

/// [state] with a tower of one's own and an enemy's, at war and under fog: the legend of the defence view then has
/// both columns and its line about what is not known.
GameState _defended(GameState state) {
  final me = state.currentPlayerId;
  final mine = state.units.firstWhere((u) => u.ownerID == me).position;
  final other = state.playerManager.players.keys.firstWhere((id) => id != me);
  return state.copyWith(buildings: [
    ...state.buildings,
    Building.create(BuildingType.flakTower, Position(x: mine.x + 1, y: mine.y), ownerID: me),
    Building.create(BuildingType.defensiveTower, Position(x: mine.x + 2, y: mine.y), ownerID: other),
  ], fogOfWar: true).withEveryoneAtWar();
}

/// [state] with grass all around where the group of the pseudo screens stands and is sent.
GameState _grass(GameState state) {
  var map = state.map;
  for (var x = -2; x <= 6; x++) {
    for (var y = 74; y <= 94; y++) {
      map = map.withTile(Tile(position: Position(x: x, y: y), type: TileType.grass));
    }
  }
  return state.copyWith(map: map);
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
        if (name.startsWith('free ')) {
          final shop = FakeShop()..reachable = !name.endsWith('without a store');
          await tester.runAsync(() => lockFullVersion(given: shop));
          addTearDown(unlockFullVersion);
          if (name.endsWith('waiting')) shop.later = PurchaseStatus.pending;
        }
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final container = ProviderContainer();
        addTearDown(container.dispose);
        var state = eraWorld();
        if (name.endsWith('with the defence view')) state = _defended(state);
        if (name.endsWith('a hangar') || name.endsWith('to relocate')) state = _based(state);
        final sortie = name.endsWith('to confirm') || name.endsWith('to airlift');
        if (sortie) state = _sortie(state);
        if (name.contains('a group')) state = _grass(state);
        if (name == 'game with a group to attack') {
          state = state.copyWith(units: [
            ...state.units,
            UnitFactory.createUnit(UnitType.soldierTroop, _groupOrders[name]!, ownerID: 'a'),
          ]).withEveryoneAtWar();
        }
        container.read(gameStateProvider.notifier).loadGameState(state);
        // What the game screens of earlier tests asked to have saved with a game reads their containers, which are gone.
        AutoHarvestSave.areaToSave.clear();
        SaveGameService.exploredToSave = null;
        if (name.endsWith('with a map')) {
          expect((await tester.runAsync(() => MapLibrary.save(_ownMap.map, recipe: _recipe)))!.problem, isNull);
        }
        if (name.endsWith('with a save')) {
          expect(await tester.runAsync(() => SaveGameService.autoSave(state)), isTrue);
        }

        final errors = <String>[];
        final onError = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details.exceptionAsString().split('\n').first);
        final unmarked = <String>[];
        final cut = <String>{};
        final broken = <String>{};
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
          if (name.endsWith('full version waiting')) {
            await _settle(tester);
            await tester.tap(find.byKey(const ValueKey('full-version-buy')));
          }
          _selections[name]?.call(container);
          await _settle(tester);
          if (name.endsWith('with the defence view')) {
            // Switched as the button does it: in an upright phone a hint lies over the button at the start.
            tester.widget<GameHud3D>(find.byType(GameHud3D)).onDefenseView!();
            await _settle(tester);
            expect(find.byKey(const ValueKey('reachLegend')), findsOneWidget);
          }
          if (name.endsWith('a hangar') || name.endsWith('to relocate')) {
            container.read(gameControllerProvider).selectBuilding(_hangarId);
            await _settle(tester);
            expect(find.byKey(const ValueKey('hangar')), findsOneWidget);
            // The hints (the first aircraft, the era) lie over the card until each is closed.
            final hint = find.byKey(const ValueKey('eraCoach'));
            while (name.endsWith('to relocate') && hint.evaluate().isNotEmpty) {
              await tester.tap(find.descendant(of: hint, matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)).last);
              await _settle(tester);
            }
          }
          if (sortie) {
            container.read(airDraftProvider.notifier).state = _draft(state, lift: name.endsWith('to airlift'));
            await _settle(tester);
            expect(find.byKey(ValueKey(name.endsWith('to airlift') ? 'airLift' : 'airPreview')), findsOneWidget);
          }
          if (name.endsWith('to relocate')) {
            await tester.ensureVisible(find.byKey(const ValueKey('air-relocate')));
            await tester.tap(find.byKey(const ValueKey('air-relocate')));
            await _settle(tester);
            expect(find.byKey(const ValueKey('mapPickBar')), findsOneWidget);
          }
          if (name.contains('a group')) {
            await tester.tap(find.byKey(const ValueKey('addAll')));
            await _settle(tester);
            expect(find.byKey(const ValueKey('gatherBar')), findsOneWidget);
            if (_groupOrders[name] case final to?) {
              tester.widget<GameMap3D>(find.byType(GameMap3D)).onTileTap(to);
              await _settle(tester);
              expect(
                  switch (name) {
                    'game with a group to attack' => find.byType(TroopAttackCard),
                    'game with a group to move' => find.byType(TroopMoveCard),
                    _ => find.byKey(const Key('marchCard')),
                  },
                  findsOneWidget);
            }
          }
          if (name.endsWith('with its goals')) {
            await tester.tap(find.byKey(const ValueKey('mission-goals-open')));
            await _settle(tester);
          }
          if (name == 'campaign list') {
            await tester.tap(find.byKey(const ValueKey('chapter-counter')));
            await _settle(tester);
          }
          final shown = container.read(gameStateProvider);
          for (final paragraph in tester.allRenderObjects.whereType<RenderParagraph>()) {
            final text = paragraph.text.toPlainText(includeSemanticsLabels: false);
            unmarked.addAll(_unmarkedWords(text, shown));
            if (!text.contains(open)) continue;
            if (paragraph.didExceedMaxLines) {
              cut.add(text);
            } else if (paragraph.getMinIntrinsicWidth(double.infinity) > paragraph.size.width + 0.5) {
              // Narrower than its longest word, which is then broken in the middle.
              broken.add(text);
            }
          }
        } finally {
          FlutterError.onError = onError;
        }
        // Lets what the screen started run out, so that no timer is left over.
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));

        expect(errors.where((e) => !e.contains('overflowed')), isEmpty);
        expect(
            _Found(overflows: errors.length, cut: [...cut], broken: [...broken], unmarked: [...unmarked.toSet()]).map,
            (_known[id] ?? const _Found()).map,
            reason: '$id, with every text a third longer and marked $open$close.'
                '${errors.isEmpty ? '' : '\nOverflows: ${errors.join(' | ')}'}\n'
                'Unmarked words did not come from translations.json (docs/i18n.md); what is cut off, broken or overflows '
                'needs more room. If it got better, update _known.');
      });
    }
  }
}
