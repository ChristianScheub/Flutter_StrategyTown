import 'package:flutter_city_frontend/utils/amounts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/fire_stats.dart';
import 'package:flutter_city_frontend/ui3d/hud/foreign_card_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/troops/troop.dart' show troopName;
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

const at = Position(x: 2, y: 2);

TileMap grass() {
  var m = TileMap();
  for (var x = 0; x < 4; x++) {
    for (var y = 0; y < 4; y++) {
      m = m.withTile(Tile(position: Position(x: x, y: y), type: TileType.grass));
    }
  }
  return m;
}

GameState stateWith({List<Unit> units = const [], List<Building> buildings = const []}) => GameState(
      map: grass(),
      units: units,
      buildings: buildings,
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 3,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    ).withEveryoneAtWar();

void main() {
  final calls = <String>[];
  setUp(calls.clear);

  Widget panel(GameState s) => MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ActionPanel3D(
              gameState: s,
              selection: ResolvedSelection(const Selection(tile: at), s),
              details: const Text('CLASSIC'),
              onFoundCity: () {},
              onHarvest: () {},
              onBuild: (_) {},
              onTrain: (_) {},
              onUpgrade: () {},
              onRepairWall: () {},
              onLayMine: () {},
              onClose: () => calls.add('close'),
              aiLevelOf: (id) => id == 'ai_player' ? AiDifficulty.values.first : null,
            ),
          ),
        ),
      );

  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('someone else\'s building: owner, relation, AI level, name, level, what it does', (tester) async {
    await phone(tester);
    final mill = Building.create(BuildingType.mill, at, ownerID: 'ai_player').upgrade();
    final s = stateWith(buildings: [mill]);
    await tester.pumpWidget(panel(s));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('foreignCard')), findsOneWidget);
    expect(find.byKey(const ValueKey('tileCard')), findsNothing);
    expect(find.text(s.playerManager.getPlayer('ai_player')!.name), findsOneWidget);
    expect(find.text('At war'), findsOneWidget);
    expect(find.byIcon(Icons.local_fire_department_rounded), findsOneWidget);
    expect(find.text('AI: ${AiDifficulty.values.first.label}'), findsOneWidget);
    expect(find.text('Mill'), findsOneWidget);
    expect(find.text('Lv 2'), findsOneWidget);
    expect(find.text(ForeignCard3D.buildingRole(mill)), findsOneWidget);
    await tester.tap(find.byTooltip(RegExp(r'^Close')));
    expect(calls, ['close']);
  });

  testWidgets('with fog of war a building out of sight shows as last seen, without its health', (tester) async {
    await phone(tester);
    final city = Building.create(BuildingType.cityCenter, at, ownerID: 'ai_player');
    final s = stateWith(buildings: [city]).copyWith(fogOfWar: true, fogMemory: {
      'player': FogMemory({city.id: RememberedBuilding(city, 1)}),
    });
    // Nobody of the player stands near: the city is only remembered.
    await tester.pumpWidget(panel(Perception.of(s, 'player')));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('foreignCard')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('lastSeen'))).data, contains('Last seen in round 1'));
    expect(find.text('Remembered'), findsOneWidget);
    expect(find.byKey(const ValueKey('foreignHealth')), findsNothing);
  });

  testWidgets('units of another player show strength and health; a building comes first', (tester) async {
    await phone(tester);
    final soldier = UnitFactory.createUnit(UnitType.soldierTroop, at, ownerID: 'ai_player');
    final farmer = UnitFactory.createUnit(UnitType.farmer, at, ownerID: 'ai_player');
    final city = Building.create(BuildingType.cityCenter, at, ownerID: 'ai_player');
    final s = stateWith(units: [soldier, farmer], buildings: [city]);
    await tester.pumpWidget(panel(s));
    expect(tester.takeException(), isNull);
    final rows = ForeignCard3D.objectsAt(s, at)['ai_player']!;
    expect(rows.first, isA<Building>());
    expect(find.text(soldier.spec.name), findsOneWidget);
    expect(find.text(' ${soldier.attackValue}'), findsWidgets);
    expect(find.text('${soldier.currentHealth}/${soldier.maxHealth}'), findsOneWidget);
    expect(find.text('Civilian'), findsOneWidget);
    expect(find.text('Fighter'), findsOneWidget);
    expect(find.text(ForeignCard3D.unitRole(farmer)), findsOneWidget);
    expect(find.text('City Center'), findsOneWidget);
  });

  testWidgets('a large army of one kind is one row with its number, not a row each', (tester) async {
    await phone(tester);
    final knights = [for (var i = 0; i < 40; i++) UnitFactory.createUnit(UnitType.knight, at, ownerID: 'ai_player')];
    final rams = [for (var i = 0; i < 2; i++) UnitFactory.createUnit(UnitType.ram, at, ownerID: 'ai_player')];
    final s = stateWith(units: [...knights, ...rams]);
    await tester.pumpWidget(panel(s));
    expect(tester.takeException(), isNull);
    expect(find.text('40 Knights'), findsOneWidget);
    expect(find.text('2 ${troopName(UnitType.ram, 2)}'), findsOneWidget);
    expect(find.textContaining('· 100 %'), findsNWidgets(2));
    expect(find.textContaining('more here'), findsNothing);
    // The army's figures are all 40 knights together, not one knight's.
    final k = knights.first;
    String text(Finder f) => (tester.widget<Text>(find.descendant(of: f, matching: find.byType(Text)).last)).data!.trim();
    final attack = find.byKey(const ValueKey('stat-attack')).first;
    final defence = find.byKey(const ValueKey('stat-defence')).first;
    expect(text(attack), shortAmount(40 * k.attackValue));
    expect(text(defence), shortAmount(40 * k.defenseValue));
    expect(find.textContaining('${40 * k.maxHealth}/${40 * k.maxHealth}'), findsOneWidget);
  });

  test('big totals stay short', () {
    expect(shortAmount(2496), '2496');
    expect(shortAmount(24960), '24k');
    expect(shortAmount(249600), '249k');
  });

  test('relations read as the diplomacy says', () {
    final s = stateWith();
    expect(ForeignCard3D.relation(s, 'ai_player').$1, 'At war');
    final calm = GameState(
      map: grass(),
      units: const [],
      buildings: const [],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 3,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    );
    expect(ForeignCard3D.relation(calm, 'ai_player').$1, 'At peace');
  });

  testWidgets('every building type fits on a phone', (tester) async {
    await phone(tester);
    for (final t in BuildingType.values) {
      final s = stateWith(buildings: [Building.create(t, at, ownerID: 'ai_player')]);
      await tester.pumpWidget(panel(s));
      expect(tester.takeException(), isNull, reason: '$t');
    }
  });

  group('range and shots', () {
    test('a tower: damage, range with research, shots per round and the level of the next shot', () {
      var tower = Building.create(BuildingType.defensiveTower, at, ownerID: 'ai_player') as DefensiveTower;
      final s = stateWith(buildings: [tower]);
      var f = TowerFire.of(s, tower)!;
      expect(f.range, tower.attackRange + ResearchRules.towerRangeBonus(s, 'ai_player'));
      expect(f.shots, 1);
      expect(f.nextShotAt, 8);
      expect(f.damage, tower.attackValue);
      for (var i = 1; i < 8; i++) {
        tower = tower.upgrade();
      }
      f = TowerFire.of(s, tower)!;
      expect(f.shots, 2);
      expect(f.nextShotAt, 15);
    });

    test('a fortress fires like a tower of its level, without drawing ids; flak hits aircraft only', () {
      final fort = Building.create(BuildingType.fortress, at, ownerID: 'ai_player');
      final s = stateWith(buildings: [fort]);
      final before = GameRng.idCalls;
      final f = TowerFire.of(s, fort)!;
      expect(GameRng.idCalls, before);
      expect(f.shots, 1);
      expect(f.airOnly, isFalse);
      final flak = Building.create(BuildingType.flakTower, at, ownerID: 'ai_player');
      expect(TowerFire.of(s, flak)!.airOnly, isTrue);
      expect(TowerFire.of(s, flak)!.range, FlakTower.baseRange + ResearchRules.towerRangeBonus(s, 'ai_player'));
      expect(TowerFire.of(s, Building.create(BuildingType.farm, at, ownerID: 'ai_player')), isNull);
    });

    testWidgets('the card shows range and shots of an enemy tower and the range of an enemy archer', (tester) async {
      await phone(tester);
      final tower = Building.create(BuildingType.defensiveTower, at, ownerID: 'ai_player');
      final archer = UnitFactory.createUnit(UnitType.archer, at, ownerID: 'ai_player');
      final s = stateWith(buildings: [tower], units: [archer]);
      await tester.pumpWidget(panel(s));
      expect(tester.takeException(), isNull);
      final f = TowerFire.of(s, tower)!;
      expect(find.text(' ${f.range}'), findsOneWidget);
      expect(find.text(' 1/round'), findsOneWidget);
      expect(find.text(f.targets), findsOneWidget);
      expect(find.text(' ${archer.combatCapability!.attackRange}'), findsOneWidget);
    });

    testWidgets('my own tower shows them too', (tester) async {
      await phone(tester);
      final tower = Building.create(BuildingType.defensiveTower, at, ownerID: 'player');
      final s = stateWith(buildings: [tower]);
      await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ActionPanel3D(
              gameState: s,
              selection: ResolvedSelection(Selection(buildingId: tower.id), s),
              details: const Text('CLASSIC'),
              onFoundCity: () {},
              onHarvest: () {},
              onBuild: (_) {},
              onTrain: (_) {},
              onUpgrade: () {},
              onRepairWall: () {},
              onLayMine: () {},
              onClose: () {},
            ),
          ),
        ),
      ));
      expect(tester.takeException(), isNull);
      // (my own selection says them under "Info")
      final info = find.byKey(const ValueKey('info'));
      if (info.evaluate().isNotEmpty) {
        await tester.tap(info);
        await tester.pump();
      }
      expect(find.byKey(const ValueKey('stat-range')), findsOneWidget);
      expect(find.byKey(const ValueKey('stat-shots')), findsOneWidget);
      expect(find.text(' 1/round'), findsOneWidget);
    });
  });
}
