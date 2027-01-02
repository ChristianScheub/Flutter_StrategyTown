// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_city_frontend/services/auto_harvest/march_service.dart';
import 'package:flutter_city_frontend/ui3d/army/army_overview.dart';
import 'package:flutter_city_frontend/ui3d/army/upgrade_losses.dart';
import 'package:flutter_city_frontend/ui3d/army/army_sheet.dart';
import 'package:flutter_city_frontend/ui3d/army/march_cards.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

void main() {
  List<Unit> squad(UnitType type, int n, int x, int y, String prefix, {String owner = 'player'}) =>
      [for (var i = 0; i < n; i++) unitAt(type, x, y, owner: owner, id: '$prefix$i')];

  final city = Building.create(BuildingType.cityCenter, const Position(x: 4, y: 4), ownerID: 'player');

  group('the army overview', () {
    test('in peace, soldiers without a task need nobody: they are garrison or ready', () {
      final s = world(testMap(), [
        ...squad(UnitType.rider, 5, 5, 5, 'g'), // next to the city
        ...squad(UnitType.musketeer, 7, 15, 15, 'f'), // in the field
      ], buildings: [city]);
      final o = ArmyOverview.of(s,
          known: {for (final u in s.units) u.id}, reminders: const ArmyReminders(idleWorkers: false));
      expect(o.atWar, isFalse);
      expect(o.needs, isEmpty);
      expect(o.garrison, hasLength(5));
      expect(o.readyCount, 7 + 1, reason: 'the musketeers and the far settler');
      expect(o.ready.first.label, 'Near (15, 15)');
    });

    test('aircraft on a base are listed with it, never as garrison; two bases of one name are numbered', () {
      final bases = [const Position(x: 14, y: 14), const Position(x: 17, y: 14)];
      final s = world(testMap(), [
        for (final (i, at) in bases.indexed) ...[
          unitAt(UnitType.carrier, at.x, at.y, id: 'c$i'),
          unitAt(UnitType.fighter, at.x, at.y, id: 'f$i'),
        ],
      ], buildings: [city]);
      final o = ArmyOverview.of(s,
          known: {for (final u in s.units) u.id}, reminders: const ArmyReminders(idleWorkers: false, readyField: false));
      expect([for (final p in o.airBases) p.label], ['Aircraft carrier 1', 'Aircraft carrier 2']);
      expect([for (final p in o.airBases) p.center], bases);
      expect((o.airCount, o.airReady, o.airIsNeed), (2, 2, false));
      expect(o.needs, isEmpty);
      expect([...o.garrison, for (final p in o.ready) ...p.units].where((u) => u.isAir), isEmpty);
    });

    test('with the reminder on, aircraft that can still fly are one need; flown and patrolling ones are not', () {
      const at = Position(x: 14, y: 14);
      final carrier = unitAt(UnitType.carrier, at.x, at.y, id: 'c');
      final fighter = unitAt(UnitType.fighter, at.x, at.y, id: 'f');
      final s = world(testMap(), [carrier, fighter], buildings: [city]);
      const reminders = ArmyReminders(idleWorkers: false, readyField: true);
      final need = ArmyOverview.of(s, reminders: reminders).needs.singleWhere((n) => n.kind == ArmyNeedKind.readyAir);
      expect((need.title, need.focus), ('1 aircraft ready', at));
      expect(need.unitIds, ['f']);
      for (final spent in [
        s.copyWith(units: [carrier, fighter.copyWith(actionsLeft: 0)]),
        s.copyWith(patrols: [const Patrol(unitId: 'f', ownerId: 'player', centre: at)]),
      ]) {
        final o = ArmyOverview.of(spent, reminders: reminders);
        expect((o.airCount, o.airReady, o.airIsNeed), (1, 0, false));
      }
    });

    test('an aircraft an enemy can reach is told above and still listed with its base', () {
      const at = Position(x: 10, y: 10);
      final s = world(testMap(), [
        unitAt(UnitType.carrier, at.x, at.y, id: 'c'),
        unitAt(UnitType.fighter, at.x, at.y, id: 'f'),
        unitAt(UnitType.fighter, at.x, at.y, id: 'g').copyWith(actionsLeft: 0),
        unitAt(UnitType.musketeer, 11, 10, owner: 'ai_player', id: 'e'),
      ], buildings: [city], war: true);
      final o = ArmyOverview.of(s, reminders: const ArmyReminders(idleWorkers: false, readyField: true));
      expect(o.needs.where((n) => n.kind == ArmyNeedKind.front).single.unitIds, contains('f'));
      expect((o.airCount, o.airReady, o.airTold, o.airIsNeed), (2, 1, 1, false));
    });

    test('idle workers are told only while that reminder is on', () {
      final s = world(testMap(), [...squad(UnitType.farmer, 2, 5, 5, 'w')], buildings: [city]);
      final on = ArmyOverview.of(s);
      expect(on.needs.map((n) => n.title), ['3 workers idle'], reason: 'two farmers and the settler');
      final off = ArmyOverview.of(s, reminders: const ArmyReminders(idleWorkers: false));
      expect(off.needs, isEmpty);
    });

    test('units an enemy can hit next turn are one front; those in a city are safe', () {
      final s = world(testMap(), [
        ...squad(UnitType.rider, 3, 10, 10, 'a'),
        ...squad(UnitType.archer, 2, 11, 10, 'b'),
        ...squad(UnitType.rider, 4, 4, 4, 'c'), // in the city
        unitAt(UnitType.musketeer, 12, 11, owner: 'ai_player', id: 'e1'),
        unitAt(UnitType.musketeer, 6, 4, owner: 'ai_player', id: 'e2'),
      ], buildings: [city], war: true);
      final o = ArmyOverview.of(s, reminders: const ArmyReminders(idleWorkers: false));
      expect(o.atWar, isTrue);
      final fronts = o.needs.where((n) => n.kind == ArmyNeedKind.front).toList();
      expect(fronts, hasLength(1));
      expect(fronts.single.title, 'Front near (10, 10): 5 units in danger');
      expect(fronts.single.detail, '3 Riders + 2 Archers · 1 enemy stack can hit them next turn');
      expect(fronts.single.focusType, UnitType.rider);
    });

    test('enemies the player cannot see put nobody in danger', () {
      final s = world(testMap(), [
        ...squad(UnitType.rider, 3, 10, 10, 'a'),
        unitAt(UnitType.musketeer, 12, 11, owner: 'ai_player', id: 'e1'),
      ], war: true);
      final o = ArmyOverview.of(s, reminders: const ArmyReminders(idleWorkers: false), visible: (p) => p.x < 12);
      expect(o.needs, isEmpty);
    });

    test('units with orders are busy, by kind of order', () {
      final s = world(testMap(), [
        ...squad(UnitType.farmer, 2, 5, 5, 'h'),
        ...squad(UnitType.rider, 3, 9, 9, 'm'),
        unitAt(UnitType.architect, 6, 6, id: 'w'),
      ], buildings: [city]);
      final o = ArmyOverview.of(s, orders: {
        'h0': const AutoOrder(ResourceType.food),
        'h1': const AutoOrder(ResourceType.food),
        for (var i = 0; i < 3; i++) 'm$i': const AutoOrder.travel(Position(x: 20, y: 20), group: 'march-1-0'),
      }, builders: {
        'w'
      });
      expect((o.harvesting, o.marching, o.building), (2, 3, 1));
      expect(o.needs.map((n) => n.kind), [ArmyNeedKind.idleWorkers], reason: 'only the settler');
    });

    test('a stopped march needs the player; new troops only when asked for', () {
      final s = world(testMap(), [...squad(UnitType.rider, 3, 9, 9, 'm'), ...squad(UnitType.archer, 2, 5, 5, 'n')],
          buildings: [city]);
      final orders = {for (var i = 0; i < 3; i++) 'm$i': const AutoOrder.travel(Position(x: 20, y: 20), group: 'g')};
      const stop = MarchStop({'e'}, Position(x: 12, y: 9), 'March stopped: …', '2 Musketeers came in reach at (12, 9)');
      final known = {'m0', 'm1', 'm2', 'player-settler'};
      final quiet = ArmyOverview.of(s,
          orders: orders,
          marches: {
            'g': ['m0', 'm1', 'm2']
          },
          stops: {'g': stop},
          known: known);
      expect(quiet.needs.map((n) => n.title), ['March stopped: 3 Riders', '1 Settler idle']);
      expect(quiet.needs.first.group, 'g');
      expect(quiet.garrisonNew, 2);
      final told = ArmyOverview.of(s, known: known, reminders: const ArmyReminders(idleWorkers: false, newTroops: true));
      expect(told.needs.map((n) => n.title), ['2 new this round']);
    });

    /// [units] beside a barracks of a player who knows gunpowder and holds [food] food and [iron] iron.
    GameState drill(List<Unit> units, {int food = 1000, int iron = 1000}) => world(testMap(), units, buildings: [
          city,
          Barracks(id: 'base', position: const Position(x: 5, y: 5), ownerID: 'player'),
        ]).copyWith(research: {
          'player': const PlayerResearch(completed: {'gunpowder'}),
        }).updatePlayerResources('player', ResourcesCollection.empty().add(ResourceType.food, food).add(ResourceType.iron, iron));

    test('an upgrade names how many, the whole price and all that follows, and stands last', () {
      final s = drill([...squad(UnitType.archer, 3, 5, 5, 'a'), ...squad(UnitType.soldierTroop, 2, 5, 5, 's')]);
      final o = ArmyOverview.of(s);
      expect(o.needs.map((n) => n.kind), [ArmyNeedKind.idleWorkers, ArmyNeedKind.upgradeable, ArmyNeedKind.upgradeable]);
      final archers = o.needs[1];
      final price = UnitUpgradeRules.price(UnitType.archer, UnitType.musketeer);
      expect(archers.title, '3 Archers → Musketeers');
      expect(archers.detail, contains('${3 * price[ResourceType.food]!} food'));
      expect(archers.detail, contains('then done for this round'));
      expect(archers.detail, endsWith('then done for this round · Actions 4 → 2'), reason: 'a musketeer walks less far and is worse at nothing else');
      expect(archers.all, isTrue);
      // All upgrades together are one of the things the buttons of the map count.
      expect(o.alerts, 2);
    });

    test('an upgrade names every value that falls, and only those', () {
      final all = {for (final t in TechTree.standard.technologies) if (t.era <= 5) t.id};
      final s = drill([...squad(UnitType.machineGunTeam, 2, 5, 5, 'm'), ...squad(UnitType.archer, 2, 5, 5, 'a')])
          .copyWith(research: {'player': PlayerResearch(completed: all)});
      final rows = [for (final n in ArmyOverview.of(s).needs) if (n.kind == ArmyNeedKind.upgradeable) n];
      expect(rows.singleWhere((n) => n.unitIds.contains('m0')).detail, endsWith('Range 4 → 1 · Attack 18 → 15'));
      expect(rows.singleWhere((n) => n.unitIds.contains('a0')).detail, endsWith('round · Actions 4 → 2'));
      // Nothing falls: nothing is said.
      final soldiers = ArmyOverview.of(drill(squad(UnitType.soldierTroop, 2, 5, 5, 's'))).needs;
      expect(soldiers.singleWhere((n) => n.kind == ArmyNeedKind.upgradeable).detail, isNot(contains('→')));
    });

    test('a unit of an older game keeps its values, and the losses are counted from those', () {
      final old = unitAt(UnitType.machineGunTeam, 5, 5, id: 'm');
      final saved = old.copyWith(combatCapability: old.combatCapability!.copyWith(attackValue: 13));
      List<String> lost(List<Unit> units) => [for (final (key, _) in UpgradeLosses.of(GameState.empty(), units, UnitType.mechanizedInfantry)) key];
      expect(lost([saved]), ['actionCards:upgradeRange']);
      expect(lost([saved, old]), ['actionCards:upgradeRange', 'actionCards:upgradeAttack']);
    });

    test('health from research counts on both sides', () {
      final era4 = {for (final t in TechTree.standard.technologies) if (t.era <= 4) t.id};
      final s = drill(const []).copyWith(research: {'player': PlayerResearch(completed: era4)});
      List<(String, Map<String, Object>)> lost(UnitType from) => UpgradeLosses.of(s,
          [ResearchRules.shapeNewUnit(s, 'player', unitAt(from, 5, 5, id: 'u'))], UnitSpecs.of(from).successor!);
      // 99 before and after.
      expect(lost(UnitType.musketeer), isEmpty);
      // The armoured car has no bonus yet.
      final (key, numbers) = lost(UnitType.dragoon).single;
      expect(key, 'actionCards:upgradeHealth');
      expect(numbers, {'from': 99, 'to': 90});
    });

    test('with too little for all, the row is about those it pays for, the most experienced first', () {
      final price = UnitUpgradeRules.price(UnitType.archer, UnitType.musketeer);
      final archers = squad(UnitType.archer, 3, 5, 5, 'a');
      archers[2] = archers[2].copyWith(combatCapability: archers[2].combatCapability!.copyWith(xp: VeteranRules.eliteXp));
      final food = price[ResourceType.food]!;
      final need = ArmyOverview.of(drill(archers, food: 2 * food)).needs.singleWhere((n) => n.kind == ArmyNeedKind.upgradeable);
      expect(need.unitIds, ['a2', 'a0']);
      expect(need.all, isFalse);
      expect(need.title, '2 Archers → Musketeers');
      expect(need.detail, contains('${2 * food} food'));
      // For none of them: nothing to tell.
      expect(ArmyOverview.of(drill(archers, food: food - 1)).needs.map((n) => n.kind), isNot(contains(ArmyNeedKind.upgradeable)));
    });

    test('a unit with an order, and the switch turned off, offer no upgrade', () {
      final s = drill(squad(UnitType.archer, 1, 5, 5, 'a'));
      bool offered(ArmyOverview o) => o.needs.any((n) => n.kind == ArmyNeedKind.upgradeable);
      expect(offered(ArmyOverview.of(s)), isTrue);
      expect(offered(ArmyOverview.of(s, orders: {'a0': const AutoOrder.travel(Position(x: 20, y: 20))})), isFalse);
      expect(offered(ArmyOverview.of(s, reminders: const ArmyReminders(upgradeable: false))), isFalse);
      // A choice of their own stays.
      expect(ArmyReminders.decode('{"upgradeable":false}').upgradeable, isFalse);
      expect(ArmyReminders.decode('{"newTroops":true}').upgradeable, isTrue);
    });

    test('the reminders are kept as text and read back', () {
      const r = ArmyReminders(idleWorkers: false, newTroops: true, readyField: true);
      expect(ArmyReminders.decode(r.encode()), r);
      expect(ArmyReminders.decode('nonsense'), const ArmyReminders());
      expect(ArmyReminders.decode(null), const ArmyReminders());
    });
  });

  group('panels', () {
    Widget host(Widget child) => MaterialApp(
          theme: HudStyle.theme(ThemeData.dark()),
          home: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: SingleChildScrollView(child: child))),
        );

    ArmyOverviewSheet sheet(ArmyOverview o,
            {List<MarchRow> marches = const [],
            void Function(int)? onNeed,
            void Function(String)? onCancel,
            VoidCallback? onAll,
            int Function(ArmyNeed)? onUpgrade,
            VoidCallback? onEndTurn}) =>
        ArmyOverviewSheet(
          overview: o,
          round: 12,
          marches: marches,
          harvest: const {ResourceType.food: 4},
          walls: const [],
          sentToBuild: 0,
          reminders: const ArmyReminders(),
          onReminders: (_) {},
          onNeed: onNeed ?? (_) {},
          onPlace: (_) {},
          onSendPlace: (_) {},
          onMarch: (_) {},
          onCancelMarch: onCancel ?? (_) {},
          onCancelAllMarches: onAll ?? () {},
          onStopHarvest: (_) {},
          onStopWall: (_) {},
          onClose: () {},
          onEndTurn: onEndTurn,
          onUpgrade: onUpgrade,
        );

    testWidgets('in peace the overview says nothing needs the player', (tester) async {
      tester.view.physicalSize = const Size(900, 1800);
      addTearDown(tester.view.reset);
      final s = world(testMap(), squad(UnitType.rider, 4, 15, 15, 'f'), buildings: [city]);
      await tester.pumpWidget(host(sheet(ArmyOverview.of(s, reminders: const ArmyReminders(idleWorkers: false)))));
      expect(find.byKey(const Key('nothingNeedsYou')), findsOneWidget);
      expect(find.text('Round 12 · 5 units · peace'), findsOneWidget);
      expect(find.byKey(const Key('goToFirstNeed')), findsNothing);
      // The ready units by place, each with "Send to…".
      await tester.ensureVisible(find.byKey(const ValueKey('ready')));
      await tester.tap(find.byKey(const ValueKey('ready')));
      await tester.pumpAndSettle();
      expect(find.text('Near (15, 15)'), findsOneWidget);
      expect(find.text('Send to…'), findsWidgets);
    });

    for (final (size, scale, below) in const [
      (Size(390, 844), 1.0, true),
      (Size(360, 640), 2.0, true),
      (Size(844, 390), 1.0, false),
      (Size(800, 330), 1.3, true),
    ]) {
      testWidgets('the upgrade has its own button at ${size.width}, font $scale', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final s = world(testMap(), squad(UnitType.archer, 3, 5, 5, 'a'), buildings: [
          city,
          Barracks(id: 'base', position: const Position(x: 5, y: 5), ownerID: 'player'),
        ]).copyWith(research: {'player': const PlayerResearch(completed: {'gunpowder'})});
        final o = ArmyOverview.of(s, reminders: const ArmyReminders(idleWorkers: false));
        final upgraded = <ArmyNeed>[], looked = <int>[];
        await tester.pumpWidget(host(sheet(o,
            onUpgrade: (n) {
              upgraded.add(n);
              return n.unitIds.length;
            },
            onNeed: looked.add)));
        final button = find.byKey(const ValueKey('upgrade-0')), row = find.byKey(const ValueKey('need-0'));
        // (near the lower edge of the list: the row may be taller than what shows of it)
        await Scrollable.ensureVisible(tester.element(button), alignment: 0.5);
        await tester.pumpAndSettle();
        final box = tester.getRect(button);
        expect(box.height, greaterThanOrEqualTo(HudStyle.touch));
        final text = tester.getRect(find.descendant(of: row, matching: find.text(o.needs.single.title)));
        expect(box.top >= text.bottom, below);
        if (below) expect(box.width, greaterThan(tester.getSize(row).width * 0.8));
        await tester.tap(button);
        expect(upgraded.single.unitIds, hasLength(3));
        expect(looked, isEmpty);
        // The second tap of a double tap would hit what moved up there.
        await tester.pump(const Duration(milliseconds: 150));
        await tester.tap(button, warnIfMissed: false);
        expect(upgraded, hasLength(1));
        expect(find.text('3 units upgraded.', skipOffstage: false), findsOneWidget);
        await tester.pump(const Duration(seconds: 1));
        await Scrollable.ensureVisible(tester.element(button), alignment: 0.5);
        await tester.pumpAndSettle();
        await tester.tap(button);
        expect(upgraded, hasLength(2));
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('with something waiting, the round can be ended all the same', (tester) async {
      tester.view.physicalSize = const Size(900, 1800);
      addTearDown(tester.view.reset);
      final s = world(testMap(), squad(UnitType.farmer, 2, 5, 5, 'w'), buildings: [city]);
      var ended = false;
      await tester.pumpWidget(host(sheet(ArmyOverview.of(s), onEndTurn: () => ended = true)));
      await tester.tap(find.byKey(const ValueKey('armyEndTurn')));
      expect(ended, isTrue);
    });

    testWidgets('a need is one tap away; marches can be stopped one by one or all after a question',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1800);
      addTearDown(tester.view.reset);
      final s = world(testMap(), squad(UnitType.farmer, 2, 5, 5, 'w'), buildings: [city]);
      int? looked;
      String? cancelled;
      var all = false;
      await tester.pumpWidget(host(sheet(
        ArmyOverview.of(s),
        marches: const [
          MarchRow('g1', '33 Knights', Position(x: 3, y: 9), turnsLeft: 2),
          MarchRow('g2', '44 Archers', Position(x: 1, y: 1), stopped: 'enemy in reach'),
        ],
        onNeed: (i) => looked = i,
        onCancel: (g) => cancelled = g,
        onAll: () => all = true,
      )));
      await tester.tap(find.byKey(const Key('goToFirstNeed')));
      expect(looked, 0);
      await tester.ensureVisible(find.byKey(const ValueKey('busy')));
      await tester.tap(find.byKey(const ValueKey('busy')));
      await tester.pumpAndSettle();
      expect(find.text('To (3, 9) · 2 turns left'), findsOneWidget);
      expect(find.text('Stopped: enemy in reach · waits for you'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('cancel-g1')));
      await tester.tap(find.byKey(const ValueKey('cancel-g1')));
      expect(cancelled, 'g1');
      await tester.ensureVisible(find.byKey(const Key('stopAllMarches')));
      await tester.tap(find.byKey(const Key('stopAllMarches')));
      await tester.pumpAndSettle();
      expect(all, isFalse, reason: 'asks first');
      await tester.tap(find.byKey(const Key('confirmStopAll')));
      await tester.pumpAndSettle();
      expect(all, isTrue);
    });

    testWidgets('the march card says where, how long and who goes along', (tester) async {
      var together = true;
      var marched = false;
      await tester.pumpWidget(host(StatefulBuilder(
        builder: (context, setState) => MarchCard(
          name: '33 Knights + 2 Archers',
          type: UnitType.rider,
          units: 35,
          goal: const Position(x: -3, y: -19),
          staging: false,
          turns: 3,
          arrives: 134,
          others: '2 Archers',
          together: together,
          onTogether: (v) => setState(() => together = v),
          onMarch: () => marched = true,
          onCancel: () {},
        ),
      )));
      expect(find.text('March 33 Knights + 2 Archers'), findsOneWidget);
      expect(find.textContaining('arrives in round 134'), findsOneWidget);
      expect(find.text('March (35)'), findsOneWidget);
      await tester.tap(find.byKey(const Key('marchTogether')));
      await tester.pump();
      expect(together, isFalse);
      await tester.tap(find.byKey(const Key('marchGo')));
      expect(marched, isTrue);
    });

    testWidgets('a stopped march offers attack, go on and stay', (tester) async {
      var goOn = false, stay = false, attack = false;
      await tester.pumpWidget(host(MarchPanel(
        name: '33 Knights',
        type: UnitType.rider,
        goal: const Position(x: 1, y: 1),
        turnsLeft: 2,
        stopped: '12 Musketeers came in reach at (4, −15)',
        onStop: () => stay = true,
        onNewTarget: () {},
        onPlanAttack: () => attack = true,
        onGoOn: () => goOn = true,
        onClose: () {},
      )));
      expect(find.text('March stopped · 33 Knights'), findsOneWidget);
      await tester.tap(find.byKey(const Key('marchPlanAttack')));
      await tester.tap(find.byKey(const Key('marchGoOn')));
      await tester.tap(find.byKey(const Key('marchStay')));
      expect((attack, goOn, stay), (true, true, true));
    });
  });
}
