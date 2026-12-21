// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/combat_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/combat_verdict.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_gift.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/mastery_panel.dart';
import 'package:flutter_city_frontend/ui3d/hud/rank_widgets.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_city_frontend/ui3d/hud/tech_tree_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';

void main() {
  const landscape = Size(844, 390);
  const portrait = Size(390, 844);

  /// 'h' stands in era IV (all of III, with its key): max level 8.
  GameState world({Map<MasteryLine, int> mastery = const {}, int gifts = 0, bool poor = false}) {
    var s = eraWorld(research: {'h': upToEra(3), 'a': upToEra(2), 'b': upToEra(1), 'c': upToEra(2)});
    s = s.copyWith(research: {
      ...s.research,
      'h': s.researchOf('h').copyWith(mastery: mastery, giftsPending: gifts, giftEra: gifts > 0 ? 1 : 0),
    });
    // Soldiers and archers of the player.
    s = s.copyWith(units: [
      ...s.units,
      for (var i = 0; i < 4; i++) UnitFactory.createUnit(UnitType.soldierTroop, pos(i, 80), ownerID: 'h'),
      UnitFactory.createUnit(UnitType.archer, pos(9, 80), ownerID: 'h'),
    ]);
    if (poor) s = s.updatePlayerResources('h', ResourcesCollection.empty().add(ResourceType.wood, 10));
    return s;
  }

  Future<ProviderContainer> open(WidgetTester tester, GameState state,
      {Size size = landscape, double scale = 1.0, TechTreeTab tab = TechTreeTab.mastery}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(state);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        builder: (context, child) =>
            MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
        home: TechTree3D(tab: tab),
      ),
    ));
    await tester.pumpAndSettle();
    return c;
  }

  testWidgets('the mastery tab shows all eight lines, no locked row, the max level and the slot', (tester) async {
    await open(tester, world());
    for (final l in ['infantry', 'ranged', 'cavalry', 'siege', 'fortification', 'armour', 'navy', 'air']) {
      expect(find.byKey(ValueKey('mastery-$l'), skipOffstage: false), findsOneWidget, reason: l);
    }
    expect(find.byKey(const ValueKey('masteryLocked'), skipOffstage: false), findsNothing);
    expect(find.textContaining('arrives with era', skipOffstage: false), findsNothing);
    expect(find.text('Max level ${MasteryRules.eraCap(4)}'), findsOneWidget);
    expect(find.text('Research slot: 2 free'), findsOneWidget);
    expect(find.byKey(const ValueKey('tab-research')), findsOneWidget);
  });

  test('unarmed boats and planes are no units of navy and air: star, gift and effect text do not count them', () {
    var s = world();
    s = s.copyWith(units: [
      ...s.units,
      for (var i = 0; i < 3; i++) UnitFactory.createUnit(UnitType.fishingBoat, pos(i, 81), ownerID: 'h'),
      UnitFactory.createUnit(UnitType.transportPlane, pos(5, 81), ownerID: 'h'),
    ]);
    expect(MasteryView.unitsInLine(s, 'h', MasteryLine.navy), 0);
    expect(MasteryView.unitsInLine(s, 'h', MasteryLine.air), 0);
    // The three soldiers of the era world and the four of world().
    expect(MasteryView.unitsInLine(s, 'h', MasteryLine.infantry), 7);
    // Three fishing boats do not make the navy the better advice than the four soldiers.
    expect(MasteryView.recommended(s, 'h'), isNot(MasteryLine.navy));
    expect(EraGiftDialog.recommended(s.copyWith(research: {
      ...s.research,
      'h': s.researchOf('h').copyWith(giftsPending: 1, giftEra: 1),
    }), 'h'), MasteryLine.infantry);
    expect(MasteryBuyDialog.armyEffect(s, 'h', MasteryRules.status(s, 'h', MasteryLine.navy)), startsWith('You have no navy units yet'));
  });

  testWidgets('a level shows its pips only up to the max level; from level 10 the late phase', (tester) async {
    await open(tester, world(mastery: {MasteryLine.infantry: 2}));
    expect(find.text('level 2/8', skipOffstage: false), findsOneWidget);
    expect(find.byKey(const ValueKey('late-infantry'), skipOffstage: false), findsNothing);
    expect(find.text('+16 % attack · +16 % health', skipOffstage: false), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await open(tester, world(mastery: {MasteryLine.infantry: 11}));
    expect(find.text('Late phase · level 11/30', skipOffstage: false), findsOneWidget);
  });

  testWidgets('buying: cost, duration, slot and effect in a dialog with a fixed footer; confirm starts the level', (tester) async {
    final s = world();
    final c = await open(tester, s);
    final buy = find.byKey(const ValueKey('buy-infantry'));
    final soldiers = s.units.where((u) => u.ownerID == 'h' && MasteryRules.unitsOf(MasteryLine.infantry).contains(u.type)).length;
    expect(tester.getSize(buy).height, greaterThanOrEqualTo(HudStyle.touch));
    expect(find.descendant(of: buy, matching: find.text('+ Level 1')), findsOneWidget);
    await tester.tap(buy);
    await tester.pumpAndSettle();
    expect(find.text('Infantry: buy level 1?'), findsOneWidget);
    final status = MasteryRules.status(s, 'h', MasteryLine.infantry);
    expect(find.textContaining('${status.nextTurns} rounds'), findsOneWidget);
    expect(find.textContaining('A university is free'), findsOneWidget);
    expect(find.byKey(const ValueKey('masteryAfter')), findsOneWidget);
    expect(find.textContaining('$soldiers units: health'), findsWidgets, reason: 'the soldiers of the army');
    final confirm = find.byKey(const ValueKey('masteryConfirm'));
    expect(tester.getSize(confirm).height, greaterThanOrEqualTo(HudStyle.touch));
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    final r = c.read(gameStateProvider).researchOf('h');
    expect(r.masteryActive.values.single.line, MasteryLine.infantry);
    // The card now says it runs and has no buy button.
    expect(find.byKey(const ValueKey('running-infantry')), findsOneWidget);
    expect(find.byKey(const ValueKey('buy-infantry')), findsNothing);
    expect(find.text('Research slot: 1 free'), findsOneWidget);
  });

  testWidgets('why a level cannot be bought: resources, era cap, slot', (tester) async {
    // Not enough: only 10 wood.
    await open(tester, world(poor: true));
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('buy-infantry'))).onPressed, isNull);
    expect(find.descendant(of: find.byKey(const ValueKey('buy-infantry')), matching: find.textContaining('missing')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    // At the era cap (level 8 in era IV): needs era V.
    await open(tester, world(mastery: {MasteryLine.infantry: MasteryRules.eraCap(4)}));
    expect(find.descendant(of: find.byKey(const ValueKey('buy-infantry')), matching: find.text('Needs era V')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    // Every university busy: the wait is told.
    var s = world();
    final unis = s.buildings.where((b) => b.type == BuildingType.university).toList();
    s = s.copyWith(research: {
      ...s.research,
      'h': s.researchOf('h').copyWith(masteryActive: {
        unis[0].id: const ActiveMastery(MasteryLine.ranged, 1, 3),
        unis[1].id: const ActiveMastery(MasteryLine.cavalry, 1, 5),
      }),
    });
    await open(tester, s);
    expect(find.text('Research slot: busy'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('buy-infantry')), matching: find.text('Slot free in 3 R')), findsOneWidget);
    expect(find.byKey(const ValueKey('running-ranged')), findsOneWidget);
  });

  testWidgets('fortification shows a benefit only where there are towers or walls', (tester) async {
    final s = world();
    await open(tester, s);
    await tester.ensureVisible(find.byKey(const ValueKey('buy-fortification')));
    await tester.tap(find.byKey(const ValueKey('buy-fortification')));
    await tester.pumpAndSettle();
    expect(find.textContaining('no towers or walls yet'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('masteryCancel')));
    await tester.pumpAndSettle();
    expect(MasteryBuyDialog.armyEffect(
        s.copyWith(buildings: [
          ...s.buildings,
          Building.create(BuildingType.defensiveTower, pos(5, 100), ownerID: 'h'),
          Building.create(BuildingType.wall, pos(6, 100), ownerID: 'h'),
        ]),
        'h',
        MasteryRules.status(s, 'h', MasteryLine.fortification)),
        contains('1 tower and 1 wall piece'));
  });

  testWidgets('text scale 1.3: the panel scrolls and the dialog keeps its buttons', (tester) async {
    await open(tester, world(), scale: 1.3);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('buy-infantry')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.byKey(const ValueKey('masteryConfirm'))).bottom, lessThanOrEqualTo(landscape.height));
  });

  testWidgets('portrait: one column, nothing overflows', (tester) async {
    await open(tester, world(), size: portrait, scale: 1.3);
    expect(tester.takeException(), isNull);
  });

  group('the era gift', () {
    testWidgets('chooses a line (the one with most units is recommended); the level is free and instant', (tester) async {
      final s = world(gifts: 1);
      expect(EraGiftDialog.recommended(s, 'h'), MasteryLine.infantry);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(gameStateProvider.notifier).loadGameState(s);
      tester.view.physicalSize = landscape;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: HudStyle.theme(ThemeData()),
          home: Scaffold(body: Builder(builder: (context) => TextButton(onPressed: () => EraGiftDialog.show(context), child: const Text('open')))),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Recommended'), findsOneWidget);
      expect(find.text('Choose: Infantry → level 1'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('gift-ranged')));
      await tester.tap(find.byKey(const ValueKey('gift-ranged')));
      await tester.pumpAndSettle();
      expect(find.text('Choose: Ranged → level 1'), findsOneWidget);
      expect(tester.getSize(find.byKey(const ValueKey('giftLater'))).height, greaterThanOrEqualTo(HudStyle.touch));
      await tester.tap(find.byKey(const ValueKey('giftConfirm')));
      await tester.pumpAndSettle();
      final r = c.read(gameStateProvider).researchOf('h');
      expect(r.levelOf(MasteryLine.ranged), 1);
      expect(r.giftsPending, 0);
      expect(r.masteryActive, isEmpty, reason: 'no research slot');
    });

    testWidgets('"Later" leaves the gift waiting', (tester) async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(gameStateProvider.notifier).loadGameState(world(gifts: 1));
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: HudStyle.theme(ThemeData()),
          home: Scaffold(body: Builder(builder: (context) => TextButton(onPressed: () => EraGiftDialog.show(context), child: const Text('open')))),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('giftLater')));
      await tester.pumpAndSettle();
      expect(c.read(gameStateProvider).researchOf('h').giftsPending, 1);
    });

    test('a waiting gift is an entry of the round report that needs the player', () {
      final before = world();
      final after = world(gifts: 1).copyWith(turn: before.turn + 1);
      final e = RoundReport.rankNews(before, after, 'h').single;
      expect(e.section, ReportSection.needsYou);
      expect(e.needs, isTrue);
      expect(e.act, 'gift');
      expect(e.text, contains('Era gift waiting'));
    });
  });

  group('ranks', () {
    test('the summary counts and averages the attack bonus', () {
      const counts = RankCounts(2, 3, 1);
      final bar = RankSummary(counts: counts);
      expect(bar.averageAttack, closeTo((3 * 0.08 + 0.15) * 100 / 6, 0.001));
    });

    testWidgets('legend, bar and a note that recruits have no sign', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: const Scaffold(body: RankSummary(counts: RankCounts(2, 3, 1), title: 'Ranks of the troop')),
      ));
      expect(find.text('2 Recruits'), findsOneWidget);
      expect(find.text('3 Veterans'), findsOneWidget);
      expect(find.text('1 Elite'), findsOneWidget);
      expect(find.textContaining('Recruits have no sign'), findsOneWidget);
    });

    testWidgets('the XP bar tells the rank and what is missing, with the marks 8 and 32', (tester) async {
      await tester.pumpWidget(MaterialApp(theme: HudStyle.theme(ThemeData()), home: const Scaffold(body: XpBar(14))));
      expect(find.text('Veteran'), findsOneWidget);
      expect(find.text('XP 14 · Elite at ${VeteranRules.eliteXp}'), findsOneWidget);
      expect(VeteranRules.eliteXp, 32);
    });

    test('promotions of the round become one entry with the place', () {
      final before = world();
      final soldier = before.units.firstWhere((u) => u.ownerID == 'h' && u.type == UnitType.soldierTroop);
      var after = before.copyWith(turn: before.turn + 1);
      after = after.copyWith(
          events: after.events.withPromotions([
        Promotion(round: before.turn, unitId: soldier.id, unitType: soldier.type, owner: 'h', rank: UnitRank.veteran, x: 3, y: 4),
        Promotion(round: before.turn, unitId: 'x', unitType: UnitType.soldierTroop, owner: 'h', rank: UnitRank.elite, x: 1, y: 1),
        Promotion(round: before.turn, unitId: 'y', unitType: UnitType.soldierTroop, owner: 'a', rank: UnitRank.elite, x: 1, y: 1),
      ]));
      final e = RoundReport.rankNews(before, after, 'h').single;
      expect(e.text, 'Promotions: 1 to Veteran, 1 to Elite');
      expect(e.at, pos(3, 4));
    });
  });

  group('the fight verdict', () {
    // 'h' (a soldier or an archer) next to a unit of 'a', at war.
    GameState fight(UnitType mine, UnitType theirs, {int? myHealth, int? theirHealth, int theirXp = 0}) {
      var s = eraWorld();
      s = s.copyWith(diplomacy: s.diplomacy.withRelation('h', 'a', const Relation(DiplomaticStatus.war, since: 1)));
      Unit raise(Unit u, int? health, int xp) {
        final cap = u.combatCapability!;
        return u.copyWith(combatCapability: cap.copyWith(currentHealth: health ?? cap.currentHealth, xp: xp));
      }

      final a = raise(UnitFactory.createUnit(mine, pos(10, 10), ownerID: 'h'), myHealth, 0);
      final t = raise(UnitFactory.createUnit(theirs, pos(11, 10), ownerID: 'a'), theirHealth, theirXp);
      return s.copyWith(units: [...s.units, a, t]);
    }

    (CombatVerdict, Unit) verdict(GameState s) {
      final attacker = s.units.firstWhere((u) => u.ownerID == 'h' && u.position == pos(10, 10));
      final odds = CombatPreview.of(s, attacker);
      expect(odds, isNotEmpty);
      return (CombatVerdict.of(s, attacker, odds.first), attacker);
    }

    test('sure win: the target falls with room to spare, no risk', () {
      final (v, _) = verdict(fight(UnitType.soldierTroop, UnitType.soldierTroop, theirHealth: 1));
      expect(v.level, VerdictLevel.sure);
      expect(v.headline, 'Sure win');
      expect(v.risk, 'Risk: none');
      expect(v.result, startsWith('Target falls'));
    });

    test('risky: the target survives and strikes back, but cannot kill', () {
      final (v, _) = verdict(fight(UnitType.soldierTroop, UnitType.soldierTroop, theirHealth: 400));
      expect(v.level, VerdictLevel.risky);
      expect(v.result, contains('survives'));
      expect(v.risk, startsWith('Risk: the target hits you for'));
    });

    test('loss threatens: the target survives and its strike would kill the attacker', () {
      final (v, attacker) = verdict(fight(UnitType.soldierTroop, UnitType.soldierTroop, myHealth: 1, theirHealth: 400));
      expect(v.level, VerdictLevel.loss);
      expect(v.headline, 'Loss threatens');
      expect(v.risk, contains('could fall'));
      expect(attacker.currentHealth, 1);
    });

    test('the influences come from the breakdown: rank is an arrow up, a defender\'s rank down', () {
      var s = fight(UnitType.soldierTroop, UnitType.soldierTroop, theirHealth: 400, theirXp: 40);
      final (v, _) = verdict(s);
      expect(v.influences.any((i) => !i.good && i.label.contains('defender')), isTrue, reason: '${v.influences.map((i) => i.label)}');
      expect(v.breakdown!.defenderRank, UnitRank.elite);
    });

    testWidgets('the card: verdict in words, Why? opens the calculation, Attack is always there and sends the attack', (tester) async {
      final s = fight(UnitType.soldierTroop, UnitType.soldierTroop, theirHealth: 1);
      final attacker = s.units.firstWhere((u) => u.ownerID == 'h' && u.position == pos(10, 10));
      Position? hit;
      tester.view.physicalSize = portrait;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: Scaffold(
            body: CombatVerdictCard(state: s, attacker: attacker, odds: CombatPreview.of(s, attacker), onAttack: (p) => hit = p)),
      ));
      expect(find.byKey(const ValueKey('verdictHeadline')), findsOneWidget);
      expect(find.text('Sure win'), findsOneWidget);
      expect(find.byKey(const ValueKey('calculation')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('whyButton')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('calculation')), findsOneWidget);
      expect(find.text('Damage'), findsOneWidget);
      final attack = find.byKey(const ValueKey('attackButton'));
      expect(tester.getSize(attack).height, greaterThanOrEqualTo(HudStyle.touch));
      expect(tester.getSize(find.byKey(const ValueKey('whyButton'))).height, greaterThanOrEqualTo(HudStyle.touch));
      await tester.tap(attack);
      expect(hit, pos(11, 10));
    });

    testWidgets('a phone held sideways: a slim bar, the calculation in its own dialog with Attack in it', (tester) async {
      final s = fight(UnitType.soldierTroop, UnitType.soldierTroop, theirHealth: 1);
      final attacker = s.units.firstWhere((u) => u.ownerID == 'h' && u.position == pos(10, 10));
      Position? hit;
      tester.view.physicalSize = landscape;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: Scaffold(
            body: Align(alignment: Alignment.bottomCenter, child: CombatVerdictCard(state: s, attacker: attacker, odds: CombatPreview.of(s, attacker), onAttack: (p) => hit = p))),
      ));
      // The bar is low: the map above it stays free.
      expect(tester.getSize(find.byKey(const ValueKey('combatVerdict'))).height, lessThan(landscape.height * 0.4 + 20));
      await tester.tap(find.byKey(const ValueKey('whyButton')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('whyDialog')), findsOneWidget);
      expect(find.text('Damage'), findsOneWidget);
      await tester.tap(find.descendant(of: find.byKey(const ValueKey('whyDialog')), matching: find.text('Attack')));
      await tester.pumpAndSettle();
      expect(hit, pos(11, 10));
    });

    testWidgets('text scale 1.3: the card scrolls and keeps the Attack button on the screen', (tester) async {
      final s = fight(UnitType.soldierTroop, UnitType.soldierTroop, theirHealth: 400);
      final attacker = s.units.firstWhere((u) => u.ownerID == 'h' && u.position == pos(10, 10));
      tester.view.physicalSize = landscape;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)), child: child!),
        home: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: CombatVerdictCard(state: s, attacker: attacker, odds: CombatPreview.of(s, attacker), onAttack: (_) {}))),
      ));
      await tester.tap(find.byKey(const ValueKey('whyButton')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byKey(const ValueKey('attackButton'))).bottom, lessThanOrEqualTo(landscape.height));
    });
  });
}
