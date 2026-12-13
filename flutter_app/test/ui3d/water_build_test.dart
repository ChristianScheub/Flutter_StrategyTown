import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/widgets/unified_action_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  const at = Position(x: 1, y: 1);

  /// Grass around [at], with water on the tiles of [water].
  GameState stateWith(Unit unit, {List<Position> water = const [], Set<String> research = const {'hydraulics'}}) {
    var map = TileMap();
    for (var x = 0; x < 3; x++) {
      for (var y = 0; y < 3; y++) {
        final p = Position(x: x, y: y);
        map = map.withTile(Tile(position: p, type: water.contains(p) ? TileType.water : TileType.grass));
      }
    }
    return GameState(
      map: map,
      units: [unit],
      buildings: const [],
      resources: ResourcesCollection.initial(),
      cameraPosition: at,
      turn: 3,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    ).copyWith(research: {'player': PlayerResearch(completed: research)});
  }

  final built = <(BuildingType, Position)>[];
  List<PanelAction> waterCards(GameState s, Unit unit) => ActionPanel3D.actionsFor(
        s,
        ResolvedSelection(Selection(unitId: unit.id), s),
        ActionPanel3D(
          gameState: s,
          selection: ResolvedSelection(Selection(unitId: unit.id), s),
          details: const SizedBox(),
          onFoundCity: () {},
          onHarvest: () {},
          onBuild: (_) {},
          onTrain: (_) {},
          onUpgrade: () {},
          onRepairWall: () {},
          onLayMine: () {},
          onClose: () {},
          onBuildOnWater: (type, target) => built.add((type, target)),
        ),
      ).where((a) => a.id.startsWith('water:')).toList();

  setUp(built.clear);

  test('an architect beside water has a Dam button for that side', () {
    final architect = UnitFactory.createUnit(UnitType.architect, at, ownerID: 'player');
    final cards = waterCards(stateWith(architect, water: const [Position(x: 2, y: 1)]), architect);
    expect(cards.map((c) => c.label), ['Dam ➡']);
    expect(cards.single.enabled, isTrue);
    cards.single.onPressed();
    expect(built, [(BuildingType.dam, const Position(x: 2, y: 1))]);
  });

  test('away from water the Dam button says why it is grey', () {
    final architect = UnitFactory.createUnit(UnitType.architect, at, ownerID: 'player');
    final cards = waterCards(stateWith(architect), architect);
    expect(cards.single.label, 'Dam');
    expect(cards.single.blocked, 'No free water beside you');
  });

  test('without the research there is no Dam button', () {
    final architect = UnitFactory.createUnit(UnitType.architect, at, ownerID: 'player');
    expect(waterCards(stateWith(architect, water: const [Position(x: 2, y: 1)], research: const {}), architect), isEmpty);
  });

  testWidgets('under the cards the classic panel has no build buttons', (tester) async {
    final architect = UnitFactory.createUnit(UnitType.architect, at, ownerID: 'player');
    final s = stateWith(architect, water: const [Position(x: 2, y: 1)]);
    Future<void> show({required bool embedded}) => tester.pumpWidget(MaterialApp(
            home: Scaffold(
                body: SingleChildScrollView(
          child: ActionPanel(
            gameState: s,
            selection: ResolvedSelection(Selection(unitId: architect.id), s),
            embedded: embedded,
            onFoundCity: () {},
            onBuildingSelect: (_) {},
            onUnitSelect: (_) {},
            onBuild: (_) {},
            onTrain: (_) {},
            onHarvest: () {},
            onClearSelection: () {},
            onBuildFarm: () {},
            onBuildLumberCamp: () {},
            onBuildMine: () {},
            onBuildBarracks: () {},
            onBuildDefensiveTower: () {},
            onBuildWall: () {},
            onUpgradeBuilding: () {},
            onBuildSpecial: (_) {},
            onLayMine: () {},
            onDemolish: () {},
            onBuildOnWater: (_, __) {},
            onExchange: (_, __, ___, ____) {},
            onStartResearch: (_) {},
            onRepairWall: () {},
            onJumpToFirstSettler: () {},
          ),
        ))));

    await show(embedded: true);
    expect(find.textContaining('Build '), findsNothing);
    expect(find.textContaining('Dam'), findsNothing);
    // The flat map has no cards: there the buttons stay.
    await show(embedded: false);
    expect(find.textContaining('Build '), findsWidgets);
    expect(find.textContaining('Dam'), findsOneWidget);
  });
}
