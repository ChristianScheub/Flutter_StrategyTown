import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter_city_frontend/widgets/demolish_confirm.dart';
import 'package:flutter_city_frontend/widgets/unified_action_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

const at = Position(x: 1, y: 1);

GameState stateWith(List<Unit> units, List<Building> buildings) => GameState(
      map: TileMap(),
      units: units,
      buildings: buildings,
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 3,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    );

Unit architect() => UnitFactory.createUnit(UnitType.architect, at, ownerID: 'player');
Building building(BuildingType t, {Position p = at}) => Building.create(t, p, ownerID: 'player');

void main() {
  final calls = <String>[];
  setUp(calls.clear);

  ActionPanel3D panel3d(GameState s, Selection sel, {bool demolish = true}) => ActionPanel3D(
        gameState: s,
        selection: ResolvedSelection(sel, s),
        details: const Text('CLASSIC'),
        onFoundCity: () {},
        onHarvest: () {},
        onBuild: (_) {},
        onTrain: (_) {},
        onUpgrade: () {},
        onRepairWall: () {},
        onLayMine: () {},
        onClose: () {},
        onDemolish: demolish ? () => calls.add('demolish') : null,
      );

  List<PanelAction> actions3d(GameState s, Unit u, {bool demolish = true}) {
    final sel = Selection(unitId: u.id);
    return ActionPanel3D.actionsFor(s, ResolvedSelection(sel, s), panel3d(s, sel, demolish: demolish));
  }

  group('3D panel', () {
    test('an architect on an own building can tear it down', () {
      final a = architect();
      final s = stateWith([a], [building(BuildingType.mill)]);
      final d = actions3d(s, a).singleWhere((x) => x.id == 'demolish');
      expect(d.label, 'Tear down');
      expect(d.enabled, isTrue);
      d.onPressed();
      expect(calls, ['demolish']);
    });

    test('a city centre can go too, with a warning; tired architects wait; nothing to tear down, no button', () {
      final a = architect();
      final s = stateWith([a], [building(BuildingType.cityCenter)]);
      final city = actions3d(s, a).singleWhere((x) => x.id == 'demolish');
      expect(city.enabled, isTrue);
      final centre = s.buildings.single;
      expect(DemolishConfirm.warning(s, centre), contains('last city'));

      final tired = a.copyWith(actionsLeft: 0);
      final t = actions3d(stateWith([tired], [building(BuildingType.mill)]), tired).singleWhere((x) => x.id == 'demolish');
      expect(t.blocked, 'No actions left');

      expect(actions3d(stateWith([a], const []), a).where((x) => x.id == 'demolish'), isEmpty);
      expect(actions3d(stateWith([a], [building(BuildingType.mill)]), a, demolish: false).where((x) => x.id == 'demolish'),
          isEmpty);
      final farmer = UnitFactory.createUnit(UnitType.farmer, at, ownerID: 'player');
      expect(actions3d(stateWith([farmer], [building(BuildingType.mill)]), farmer).where((x) => x.id == 'demolish'),
          isEmpty);
    });
  });

  group('the question first', () {
    Future<void> open(WidgetTester tester, GameState s, String unitId) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => DemolishConfirm.run(context, s, unitId, () => calls.add('demolished')),
              child: const Text('GO'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('GO'));
      await tester.pumpAndSettle();
    }

    testWidgets('cancel keeps the building', (tester) async {
      final a = architect();
      await open(tester, stateWith([a], [building(BuildingType.mill)]), a.id);
      expect(find.byKey(const ValueKey('demolish-dialog')), findsOneWidget);
      expect(find.text('Tear down the Mill?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('demolish-cancel')));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      expect(find.byKey(const ValueKey('demolish-dialog')), findsNothing);
    });

    testWidgets('confirming tears it down', (tester) async {
      final a = architect();
      await open(tester, stateWith([a], [building(BuildingType.mill)]), a.id);
      expect(find.byKey(const ValueKey('demolish-warning')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('demolish-confirm')));
      await tester.pumpAndSettle();
      expect(calls, ['demolished']);
    });

    testWidgets('the last library warns that all research is lost, one of two does not', (tester) async {
      final a = architect();
      await open(tester, stateWith([a], [building(BuildingType.library)]), a.id);
      expect(find.byKey(const ValueKey('demolish-warning')), findsOneWidget);
      expect(find.textContaining('last library'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('demolish-cancel')));
      await tester.pumpAndSettle();

      final two = stateWith([a], [building(BuildingType.library), building(BuildingType.library, p: const Position(x: 3, y: 3))]);
      expect(DemolishConfirm.warning(two, two.buildings.first), isNull);
    });

    test('a mission keeps what was researched, so its last library goes without that warning', () {
      Campaign.install();
      final mission = ScenarioStart.build(Campaign.byId('foundations_05')!.resolve(const GameSetup()), worldSeed: 1).state;
      final own = building(BuildingType.library);
      final s = mission.copyWith(buildings: [own]);
      expect(DemolishConfirm.warning(s, own), isNull);
    });
  });

  testWidgets('2D panel: the button opens nothing by itself, it calls back', (tester) async {
    final a = architect();
    final s = stateWith([a], [building(BuildingType.mill)]);
    void none() {}
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ActionPanel(
            gameState: s,
            selection: ResolvedSelection(Selection(unitId: a.id), s),
            onFoundCity: none,
            onBuildingSelect: (_) {},
            onUnitSelect: (_) {},
            onBuild: (_) {},
            onTrain: (_) {},
            onHarvest: none,
            onClearSelection: none,
            onBuildFarm: none,
            onBuildLumberCamp: none,
            onBuildMine: none,
            onBuildBarracks: none,
            onBuildDefensiveTower: none,
            onBuildWall: none,
            onUpgradeBuilding: none,
            onRepairWall: none,
            onBuildSpecial: (_) {},
            onStartResearch: (_) {},
            onLayMine: none,
            onBuildOnWater: (_, _) {},
            onExchange: (_, _, _, _) {},
            onJumpToFirstSettler: none,
            onDemolish: () => calls.add('demolish'),
          ),
        ),
      ),
    ));
    final button = find.byKey(const ValueKey('demolish'));
    expect(button, findsOneWidget);
    expect(find.textContaining('Tear down Mill'), findsOneWidget);
    await tester.ensureVisible(button);
    await tester.tap(button);
    expect(calls, ['demolish']);
  });
}
