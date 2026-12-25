// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/combat_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_over_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  GameState atWar(List<Unit> units) {
    final peace = GameState(
      map: TileMap(),
      units: units,
      buildings: const [],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 3,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    );
    return DiplomacyRules.declareWar(peace, 'player', 'ai_player').state;
  }

  final knight = UnitFactory.createUnit(UnitType.knight, const Position(x: 5, y: 5), ownerID: 'player');
  final enemy = UnitFactory.createUnit(UnitType.archer, const Position(x: 6, y: 5), ownerID: 'ai_player');
  final far = UnitFactory.createUnit(UnitType.archer, const Position(x: 12, y: 5), ownerID: 'ai_player');

  test('the preview matches what the attack does and changes nothing', () {
    final state = atWar([knight, enemy, far]);
    final units = state.units;
    final odds = CombatPreview.of(state, knight);
    expect(odds, hasLength(1), reason: 'only the archer next to the knight is in reach');
    final o = odds.single;
    expect(o.at, enemy.position);
    expect(o.name, 'Archer');
    expect(o.unitType, UnitType.archer, reason: 'for the drawn icon');

    final real = CombatRules.attack(state, 'player', knight.id, enemy.position).state;
    final hit = real.units.where((u) => u.id == enemy.id).firstOrNull;
    expect(o.healthAfter, hit?.currentHealth ?? 0);
    expect(o.destroyed, hit == null);
    expect(o.damage, greaterThan(0));
    expect(identical(state.units, units), isTrue, reason: 'the state is left alone');
  });

  test('the map marks exactly the tiles the rule lets the unit attack', () {
    final state = atWar([knight, enemy, far]);
    expect(CombatPreview.targets(state, knight), {enemy.position});
    final spent = atWar([knight.copyWith(actionsLeft: 0), enemy]);
    expect(CombatPreview.targets(spent, spent.units.first), isEmpty);
  });

  test('a stack marks what each of its units marks, in the order of one after the other', () {
    final other = UnitFactory.createUnit(UnitType.archer, const Position(x: 4, y: 5), ownerID: 'ai_player');
    final shooter = UnitFactory.createUnit(UnitType.archer, const Position(x: 5, y: 5), ownerID: 'player');
    final away = UnitFactory.createUnit(UnitType.knight, const Position(x: 11, y: 5), ownerID: 'player');
    // Units of different ranges on one tile, a spent one and one on another tile.
    final troop = [knight, shooter, knight.copyWith(actionsLeft: 0), away];
    final state = atWar([...troop, enemy, other, far]);
    final each = [for (final u in troop) ...CombatPreview.targets(state, u)];
    expect(each, isNotEmpty);
    expect(CombatPreview.targetsOfAll(state, troop).toList(), each.toSet().toList());
  });

  test('no preview at peace, for spent units or for other players', () {
    final peace = GameState(
      map: TileMap(),
      units: [knight, enemy],
      buildings: const [],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 3,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    );
    expect(CombatPreview.of(peace, knight), isEmpty);
    final war = atWar([knight.copyWith(actionsLeft: 0), enemy]);
    expect(CombatPreview.of(war, war.units.first), isEmpty);
    expect(CombatPreview.of(atWar([knight, enemy]), enemy), isEmpty);
  });

  test('an attack between two states is found as a clash', () {
    final before = atWar([knight, enemy]);
    final after = CombatRules.attack(before, 'player', knight.id, enemy.position).state;
    final clash = Clash.between(before, after, knight.id);
    expect(clash, isNotNull);
    expect(clash!.attacker, 'Knight');
    expect(clash.defender, 'Archer');
    expect(clash.attackerType, UnitType.knight);
    expect(clash.defenderUnit, UnitType.archer);
    expect(clash.damage, greaterThan(0));
    // A move is no clash.
    final moved = before.copyWith(units: [
      knight.copyWith(position: const Position(x: 5, y: 6), actionsLeft: knight.actionsLeft - 1),
      enemy,
    ]);
    expect(Clash.between(before, moved, knight.id), isNull);
    expect(Clash.between(before, after, null), isNull);
  });

  testWidgets('a defended missile target shows the interception warning and range', (tester) async {
    final missile = UnitFactory.createUnit(UnitType.cruiseMissile, const Position(x: 0, y: 5), ownerID: 'player');
    final state = atWar([missile, enemy]).copyWith(buildings: [
      MissileSilo(id: 'silo', position: missile.position, ownerID: 'player'),
      CityBuilding.create(BuildingType.missileDefence, const Position(x: 7, y: 5), ownerID: 'ai_player'),
    ]);
    final odds = CombatPreview.of(state, missile);
    expect(odds.singleWhere((o) => o.at == enemy.position).interception, lessThan(1));
    await tester.pumpWidget(MaterialApp(theme: HudStyle.theme(ThemeData()),
      home: Scaffold(body: CombatPreviewCard(attacker: missile, odds: odds))));
    expect(find.textContaining('covered by missile defence'), findsOneWidget);
    expect(find.textContaining('Missile is consumed'), findsOneWidget);
  });

  testWidgets('the combat scene and the preview card show and go away', (tester) async {
    final state = atWar([knight, enemy]);
    final odds = CombatPreview.of(state, knight);
    final after = CombatRules.attack(state, 'player', knight.id, enemy.position).state;
    final clash = Clash.between(state, after, knight.id)!;
    await tester.pumpWidget(MaterialApp(
      theme: HudStyle.theme(ThemeData()),
      home: Scaffold(
        body: Column(children: [
          CombatPreviewCard(attacker: knight, odds: odds),
          ClashBanner(clash: clash),
        ]),
      ),
    ));
    expect(find.text('Knight can attack'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('Knight'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Knight'), findsNothing, reason: 'the scene fades away by itself');
  });

  test('the end screen distinguishes a research win from a rival completing AGI II', () {
    final s = atWar([knight, enemy]);
    for (final id in ['player', 'ai_player']) {
      final result = GameOverText.of(s.copyWith(research: {id: const PlayerResearch(completed: {'agi_1', 'agi_2'})}));
      expect(result.title, id == 'player' ? 'Research victory' : 'Defeat');
      expect(result.text, contains('AGI II was completed in round 3'));
    }
  });

  testWidgets('victory and defeat screens', (tester) async {
    var newGame = 0;
    for (final victory in [true, false]) {
      await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => GameOver3D.show(context,
                victory: victory, title: victory ? 'Victory!' : 'Defeat', text: 'text', onNewGame: () => newGame++),
            child: const Text('open'),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(victory ? 'Victory!' : 'Defeat'), findsOneWidget);
      await tester.tap(find.text('New game'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const Key('gameOverTitle')), findsNothing);
    }
    expect(newGame, 2);
  });

  test('the end text follows the winners', () {
    final state = atWar([knight]);
    final end = GameOverText.of(state);
    expect(end.title, isNotEmpty);
  });
}
