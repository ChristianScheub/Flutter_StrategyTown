// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/troop_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/render/scene.dart';
import 'package:flutter_city_frontend/ui3d/troops/troop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
// The capability types only appear in Unit.copyWith's signature.
// ignore: implementation_imports
import 'package:game_core/src/models/units/capabilities/combat_capability.dart';

import 'fake_map.dart';

void main() {
  TileMap grass() {
    var m = TileMap();
    for (var x = 0; x < 14; x++) {
      for (var y = 0; y < 14; y++) {
        m = m.withTile(Tile(position: Position(x: x, y: y), type: TileType.grass));
      }
    }
    return m;
  }

  final land = grass();

  GameState atWar(List<Unit> units) {
    final peace = GameState(
      map: land,
      units: units,
      // A city each, or the game would be over and refuse every order.
      buildings: [
        Building.create(BuildingType.cityCenter, const Position(x: 0, y: 0), ownerID: 'player'),
        Building.create(BuildingType.cityCenter, const Position(x: 13, y: 13), ownerID: 'ai_player'),
      ],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 3,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    );
    return DiplomacyRules.declareWar(peace, 'player', 'ai_player').state;
  }

  Unit make(UnitType type, int x, int y, String owner) =>
      UnitFactory.createUnit(type, Position(x: x, y: y), ownerID: owner);

  const here = Position(x: 5, y: 5);
  const there = Position(x: 6, y: 5);

  group('a troop', () {
    test('is my units of one kind on one tile, those that can act first', () {
      final knights = [for (var i = 0; i < 5; i++) make(UnitType.knight, 5, 5, 'player')];
      final spent = knights[0].copyWith(actionsLeft: 0);
      final state = atWar([
        spent,
        ...knights.skip(1),
        make(UnitType.archer, 5, 5, 'player'),
        make(UnitType.knight, 6, 5, 'player'),
        make(UnitType.knight, 5, 5, 'ai_player'),
      ]);
      final troop = Troop.of(state, here, UnitType.knight, 'player');
      expect(troop.size, 5);
      expect(troop.ready, hasLength(4));
      expect(troop.lead!.canAct, isTrue);
      expect(troop.units.last.id, spent.id, reason: 'a unit that cannot act comes last');
      expect(troop.chosen(2), hasLength(2));
      expect(troop.chosen(null), hasLength(4));
      expect(Troop.allAt(state, here, 'player').map((t) => t.type), [UnitType.knight, UnitType.archer]);
    });

    test('its attack preview is exactly what the single attacks do, and changes nothing', () {
      final knights = [for (var i = 0; i < 6; i++) make(UnitType.knight, 5, 5, 'player')];
      final enemies = [for (var i = 0; i < 8; i++) make(UnitType.musketeer, 6, 5, 'ai_player')];
      final state = atWar([...knights, ...enemies]);
      final units = state.units;
      final troop = Troop.of(state, here, UnitType.knight, 'player');
      final plan = TroopAttack.plan(state, troop.chosen(null), there);
      expect(identical(state.units, units), isTrue, reason: 'the state is left alone');
      expect(plan.attackers, hasLength(6));
      expect(plan.unitsBefore, 8);
      expect(plan.healthAfter, lessThan(plan.healthBefore));

      // Given as the game's own commands, one after the other.
      var s = state;
      final given = <GameCommand>[];
      final done = plan.execute((command) {
        given.add(command);
        final r = executeCommand(s, command);
        if (r.ok) s = r.state;
        return r;
      });
      expect(done, 6);
      expect(given.every((c) => c is Attack && c.target == there && c.playerId == 'player'), isTrue);
      final left = s.units.where((u) => u.position == there).toList();
      expect(left.length, plan.unitsAfter);
      expect(left.fold<int>(0, (sum, u) => sum + u.currentHealth), plan.healthAfter);
    });

    test('a plan worked out again on the same state has the same outcome', () {
      final state = atWar([
        for (var i = 0; i < 6; i++) make(UnitType.knight, 5, 5, 'player'),
        for (var i = 0; i < 8; i++) make(UnitType.musketeer, 6, 5, 'ai_player'),
      ]);
      final chosen = Troop.of(state, here, UnitType.knight, 'player').chosen(null);
      final a = TroopAttack.plan(state, chosen, there), b = TroopAttack.plan(state, chosen, there);
      expect(a.sameOutcome(b), isTrue);
      expect(a.sameOutcome(TroopAttack.plan(state, chosen.take(2).toList(), there)), isFalse);
      expect(a.summary, startsWith('6 Knights attacked 8 Musketeers: '));
    });

    test('units that are not needed once the tile is empty stay ready', () {
      final knights = [for (var i = 0; i < 10; i++) make(UnitType.knight, 5, 5, 'player')];
      final archer = make(UnitType.archer, 6, 5, 'ai_player');
      final CombatCapability combat = archer.combatCapability!;
      final weak = archer.copyWith(combatCapability: combat.copyWith(currentHealth: 1));
      final state = atWar([...knights, weak]);
      final plan = TroopAttack.plan(state, Troop.of(state, here, UnitType.knight, 'player').chosen(null), there);
      expect(plan.attackers, hasLength(1));
      expect(plan.killed, 1);
      expect(plan.asked, 10);
      expect(plan.losses, {UnitType.archer: 1});
    });

    test('there is nothing to attack at peace or out of reach', () {
      final knight = make(UnitType.knight, 5, 5, 'player');
      final far = make(UnitType.archer, 12, 5, 'ai_player');
      final state = atWar([knight, far]);
      expect(TroopAttack.plan(state, [knight], far.position).possible, isFalse);
    });

    test('moves together with the game\'s own move command', () {
      final settlers = [for (var i = 0; i < 4; i++) make(UnitType.soldierTroop, 5, 5, 'player')];
      final state = atWar(settlers);
      final troop = Troop.of(state, here, UnitType.soldierTroop, 'player');
      final to = troop.lead!.position.copyWith(x: 6);
      var s = state;
      final moved = TroopMove.execute(state, troop.chosen(3), to, (command) {
        expect(command, isA<MoveUnit>());
        final r = executeCommand(s, command);
        if (r.ok) s = r.state;
        return r;
      });
      expect(moved, 3);
      expect(s.units.where((u) => u.position == to), hasLength(3));
      expect(s.units.where((u) => u.position == here), hasLength(1), reason: 'the one not chosen stays');
    });

    test('"Move N" counts exactly the units that move: one with only half a point left stays', () {
      // On my own land, where half a point would pay for the step.
      const from = Position(x: 1, y: 0), to = Position(x: 2, y: 0);
      final three = [for (var i = 0; i < 3; i++) make(UnitType.soldierTroop, 1, 0, 'player')];
      final half = three[2].copyWith(actionsLeft: 0, halfPoint: true);
      final state = atWar([...three.take(2), half]);
      expect(Territory.of(state).ownerAt(to), 'player');
      expect(MovementRules.isValidMove(state, half, to), isTrue);
      final troop = Troop.of(state, from, UnitType.soldierTroop, 'player');
      var s = state;
      final movers = TroopMove.movers(state, troop.chosen(null), to);
      final moved = TroopMove.execute(state, movers, to, (command) {
        final r = executeCommand(s, command);
        if (r.ok) s = r.state;
        return r;
      });
      expect(troop.units, hasLength(3));
      expect(movers, hasLength(2));
      expect(moved, movers.length);
      expect(GameState.unitById(s.units, half.id)!.position, from);
    });

    test('a troop with only half points left moves as one, not only its lead', () {
      const from = Position(x: 1, y: 0), to = Position(x: 2, y: 0);
      final three = [
        for (var i = 0; i < 3; i++) make(UnitType.soldierTroop, 1, 0, 'player').copyWith(actionsLeft: 0, halfPoint: true)
      ];
      final state = atWar(three);
      final troop = Troop.of(state, from, UnitType.soldierTroop, 'player');
      expect(troop.chosen(null), isEmpty);
      expect(TroopMove.movers(state, troop.walkers(null), to), hasLength(3));
      expect(troop.walkers(2), hasLength(2));
    });
  });

  group('on the map', () {
    final field = FakeMap().field;
    TestUnit unit(String id, int x, int y, {String owner = 'me', UnitType type = UnitType.settler}) =>
        TestUnit(id: id, position: Position(x: x, y: y), ownerID: owner, type: type);

    test('a large troop is a few figures in its tile, the front one with the count', () {
      final many = [for (var i = 0; i < 30; i++) unit('u$i', 3, 3)];
      final scene = SceneLayout.build(field: field, units: many, buildings: const []);
      expect(scene, hasLength(SceneLayout.troopFigures));
      expect(scene.where((o) => o.stackCount > 1).single.stackCount, 30);
      final centre = IsoProjection.toBase(3.5, 3.5, field.standHeight(3, 3));
      for (final o in scene) {
        expect((o.ground - centre).distance, lessThan(IsoProjection.halfW * 2 / 3), reason: 'inside its tile');
      }
    });

    test('the selected unit is always drawn', () {
      final many = [for (var i = 0; i < 30; i++) unit('u$i', 3, 3)];
      final scene = SceneLayout.build(field: field, units: many, buildings: const [], selectedUnitId: 'u29');
      expect(scene.map((o) => o.id), contains('u29'));
    });

    test('each owner on a tile gets one count over all its kinds', () {
      final scene = SceneLayout.build(field: field, units: [
        for (var i = 0; i < 4; i++) unit('a$i', 3, 3),
        for (var i = 0; i < 5; i++) unit('k$i', 3, 3, type: UnitType.knight),
      ], buildings: const [], enemyUnits: [
        for (var i = 0; i < 7; i++) unit('e$i', 3, 3, owner: 'them'),
      ]);
      final counts = {for (final o in scene.where((o) => o.stackCount > 1)) o.own: o.stackCount};
      expect(counts, {true: 9, false: 7});
      expect(scene.where((o) => o.own), hasLength(6), reason: 'three figures for each kind');
    });

    test('aircraft of one kind are a troop too, above the ground', () {
      final planes = [for (var i = 0; i < 9; i++) unit('p$i', 3, 3, type: UnitType.fighter)];
      final scene = SceneLayout.build(field: field, units: planes, buildings: const []);
      expect(scene, hasLength(SceneLayout.troopFigures));
      expect(scene.every((o) => o.lift > 0), isTrue);
      expect(scene.where((o) => o.stackCount > 1).single.stackCount, 9);
    });

    test('units on board a ship are carried by it: not drawn, not counted', () {
      final ship = unit('ship', 3, 3, type: UnitType.galleon);
      final aboard = [for (var i = 0; i < 6; i++) unit('k$i', 3, 3, type: UnitType.knight)];
      final scene = SceneLayout.build(
          field: field, units: [ship, ...aboard], buildings: const [], passengers: {for (final u in aboard) u.id});
      expect(scene.map((o) => o.id), ['ship']);
      expect(scene.single.stackCount, 1);
    });

    test('a lone troop on a building stands off to the side, clear of the model', () {
      final city = Building.create(BuildingType.cityCenter, const Position(x: 3, y: 3), ownerID: 'me');
      final scene = SceneLayout.build(field: field, units: [unit('u', 3, 3)], buildings: [city]);
      final u = scene.firstWhere((o) => o.kind == SceneKind.unit);
      expect(u.ground,
          IsoProjection.toBase(3.5, 3.5, field.standHeight(3, 3)) + const Offset(SceneLayout.buildingSideX, SceneLayout.buildingSideY));
    });

    test('a lone unit stands in the middle of its tile', () {
      final scene = SceneLayout.build(field: field, units: [unit('u', 3, 3)], buildings: const []);
      expect(scene.single.ground, IsoProjection.toBase(3.5, 3.5, field.standHeight(3, 3)));
      expect(scene.single.stackCount, 1);
    });
  });

  group('panels', () {
    Widget host(Widget child) => MaterialApp(
          theme: HudStyle.theme(ThemeData.dark()),
          home: MediaQuery(
            data: const MediaQueryData(size: Size(390, 844)),
            child: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: child)),
          ),
        );

    testWidgets('the troop panel says how many there are and sets how many go', (tester) async {
      final state = atWar([for (var i = 0; i < 12; i++) make(UnitType.knight, 5, 5, 'player')]);
      final troop = Troop.of(state, here, UnitType.knight, 'player');
      int? count = 0;
      await tester.pumpWidget(host(TroopPanel3D(
        troop: troop,
        count: null,
        onCount: (c) => count = c,
        onSingle: () {},
        onClose: () {},
      )));
      expect(find.text('12 Knights'), findsOneWidget);
      expect(find.text('12 / 12'), findsOneWidget);
      // One less with the button; many at once with the slider under "Info".
      await tester.tap(find.byKey(const ValueKey('troopLess')));
      expect(count, 11);
      expect(tester.getSize(find.byKey(const ValueKey('troopLess'))).width, greaterThanOrEqualTo(44));
      expect(tester.getSize(find.byKey(const ValueKey('troopMore'))).height, greaterThanOrEqualTo(44));
      await tester.tap(find.byKey(const ValueKey('info')));
      await tester.pump();
      await tester.drag(find.byType(Slider), const Offset(-400, 0));
      expect(count, 1);
    });

    testWidgets('the attack card shows the exact outcome and gives the order', (tester) async {
      final state = atWar([
        for (var i = 0; i < 6; i++) make(UnitType.knight, 5, 5, 'player'),
        for (var i = 0; i < 8; i++) make(UnitType.musketeer, 6, 5, 'ai_player'),
      ]);
      final plan = TroopAttack.plan(state, Troop.of(state, here, UnitType.knight, 'player').chosen(null), there);
      var confirmed = false;
      await tester.pumpWidget(host(TroopAttackCard(
        attack: plan,
        type: UnitType.knight,
        defenderName: 'AI',
        defenderColor: Colors.red,
        onConfirm: () => confirmed = true,
        onCancel: () {},
      )));
      expect(find.text('Attack with 6 Knights'), findsOneWidget);
      expect(find.textContaining('${plan.healthBefore} → ${plan.healthAfter}'), findsOneWidget);
      await tester.tap(find.text('Attack · 6 units'));
      expect(confirmed, isTrue);
    });
  });
}
