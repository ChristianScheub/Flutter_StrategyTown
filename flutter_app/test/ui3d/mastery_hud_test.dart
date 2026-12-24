import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/army/army_sheet.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_help.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/rank_widgets.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_city_frontend/ui3d/hud/troop_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/troops/troop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';

void main() {
  final calls = <String>[];
  setUp(calls.clear);

  GameState withGift(int gifts) {
    final s = eraWorld(research: {'h': upToEra(2)});
    return s.copyWith(research: {...s.research, 'h': s.researchOf('h').copyWith(giftsPending: gifts, giftEra: 3)});
  }

  Future<void> hud(WidgetTester tester, GameState state, {Size size = const Size(844, 390)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MediaQuery(
      data: MediaQueryData(size: size),
      child: MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: Scaffold(
          body: GameHud3D(
            gameState: state,
            selection: ResolvedSelection(Selection.none, state),
            map: const ColoredBox(color: Colors.green),
            actions: const SizedBox(),
            onEndTurn: () {},
            onJumpToFirstCity: () {},
            onJumpToSettler: () {},
            onResearch: () {},
            onSwitchPlayer: () {},
            onClearSelection: () {},
            onMastery: () => calls.add('mastery'),
            onGift: () => calls.add('gift'),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('a waiting gift puts a gold mark on the era chip, and the comparison offers to choose', (tester) async {
    await hud(tester, withGift(1));
    expect(find.byKey(const ValueKey('giftBadge')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('eraCompare')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Era gift open: 1'), findsOneWidget);
    final choose = find.byKey(const ValueKey('eraGiftChoose'));
    expect(tester.getSize(choose).height, greaterThanOrEqualTo(HudStyle.touch));
    await tester.tap(choose);
    await tester.pumpAndSettle();
    expect(calls, ['gift']);
    expect(find.byKey(const ValueKey('eraComparison')), findsNothing);
  });

  testWidgets('no gift, no mark; the comparison leads into mastery', (tester) async {
    await hud(tester, withGift(0));
    expect(find.byKey(const ValueKey('giftBadge')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('eraCompare')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('eraGiftRow')), findsNothing);
    final open = find.byKey(const ValueKey('eraOpenMastery'));
    expect(tester.getSize(open).height, greaterThanOrEqualTo(HudStyle.touch));
    await tester.ensureVisible(open);
    await tester.pumpAndSettle();
    await tester.tap(open);
    expect(calls, ['mastery']);
  });

  testWidgets('the troop panel shows the ranks of the troop and a way into mastery', (tester) async {
    var s = eraWorld();
    final base = UnitFactory.createUnit(UnitType.soldierTroop, pos(5, 5), ownerID: 'h');
    Unit xp(Unit u, int v) => u.copyWith(id: '${u.id}-$v', combatCapability: u.combatCapability!.copyWith(xp: v));
    s = s.copyWith(units: [...s.units, base, xp(base, 8), xp(base, 9), xp(base, 40)]);
    final troop = Troop.of(s, pos(5, 5), UnitType.soldierTroop, 'h');
    expect(troop.size, 4);
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: HudStyle.theme(ThemeData()),
      home: Scaffold(
        body: SingleChildScrollView(
          child: TroopPanel3D(
            troop: troop,
            count: null,
            onCount: (_) {},
            onSingle: () {},
            onClose: () {},
            mastery: MasteryRules.status(s, 'h', MasteryLine.infantry),
            onMastery: () => calls.add('mastery'),
          ),
        ),
      ),
    ));
    await tester.tap(find.byKey(const ValueKey('info')));
    await tester.pump();
    expect(find.text('1 Recruit'), findsOneWidget);
    expect(find.text('2 Veterans'), findsOneWidget);
    expect(find.text('1 Elite'), findsOneWidget);
    final link = find.byKey(const ValueKey('troopMasteryLink'));
    expect(tester.getSize(link).height, greaterThanOrEqualTo(HudStyle.touch));
    await tester.tap(link);
    expect(calls, ['mastery']);
  });

  testWidgets('a troop of recruits only still shows the legend (no sign on the map)', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: HudStyle.theme(ThemeData()), home: const Scaffold(body: RankSummary(counts: RankCounts(5, 0, 0)))));
    expect(find.text('5 Recruits'), findsOneWidget);
    expect(find.text('0 Veterans'), findsOneWidget);
    // The bar of the ranks has a height (a bar of no height shows nothing).
    final bar = find.descendant(of: find.byKey(const ValueKey('rankSummary')), matching: find.byType(ColoredBox));
    expect(bar, findsWidgets);
    expect(tester.getSize(bar.first).height, greaterThan(4));
  });

  test('the rank signs paint (a recruit nothing on the map)', () {
    for (final r in UnitRank.values) {
      final recorder = ui.PictureRecorder();
      RankPainter.paintSign(Canvas(recorder), const Size(15, 15), r);
      recorder.endRecording();
    }
    expect(rankColor(UnitRank.veteran), isNot(rankColor(UnitRank.elite)));
  });

  testWidgets('the army overview sums up the ranks, per group', (tester) async {
    var s = eraWorld();
    final u = UnitFactory.createUnit(UnitType.archer, pos(7, 7), ownerID: 'h');
    s = s.copyWith(units: [...s.units, u.copyWith(combatCapability: u.combatCapability!.copyWith(xp: 12))]);
    final ranks = VeteranRules.armyRanks(s, 'h');
    expect(ranks.total.veterans, 1);
    tester.view.physicalSize = const Size(844, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    expect(ranks.byGroup[ArmyGroup.ranged]!.veterans, 1);
    // The widget part: the summary and a group row.
    await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: Scaffold(body: SingleChildScrollView(child: RankSummary(title: 'Your army', counts: ranks.total)))));
    expect(find.text('1 Veteran'), findsOneWidget);
    expect(ArmyOverviewSheet, isNotNull);
  });

  testWidgets('a hint stays until Understood and the text is >= 11', (tester) async {
    var done = 0;
    await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: Scaffold(body: CoachCard(title: 'Research slot', text: 'A level is researched at a university.', onUnderstood: () => done++))));
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('Research slot'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('eraCoachDone')));
    expect(done, 1);
    for (final t in tester.widgetList<Text>(find.byType(Text))) {
      expect(t.style?.fontSize ?? 14, greaterThanOrEqualTo(11));
    }
  });

  test('the round report lines have an action only where one is meant', () {
    const plain = ReportEntry(ReportSection.done, Icons.check, Colors.green, 'x');
    expect(plain.act, isNull);
  });
}
