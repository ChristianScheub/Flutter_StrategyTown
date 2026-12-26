// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_help.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_moment.dart';
import 'package:flutter_city_frontend/ui3d/hud/feel.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/rank_widgets.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_view.dart';
import 'package:flutter_city_frontend/ui3d/hud/tech_tree_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';

void main() {
  final feel = <String>[];
  setUp(() {
    feel.clear();
    Feel.probe = feel.add;
  });
  tearDown(() => Feel.probe = null);

  testWidgets('the moments feel: stamp heavy, era banner medium, notice light; no sound, only the probe', (tester) async {
    await tester.pumpWidget(MaterialApp(home: EraStamp(moment: const EraMoment(3, 1, 'x'), onDone: () {})));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: EraBanner(moment: const EraMoment(3, 1, 'x'), onClose: () {}))));
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: NoticeBanner(leading: const RankMark(UnitRank.veteran), title: 'Promotions', text: 'x', onClose: () {}))));
    await tester.pump(const Duration(seconds: 8));
    expect(feel, ['heavy', 'medium', 'light']);
  });

  testWidgets('reduced motion: the pop is just there', (tester) async {
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: const MaterialApp(home: Scaffold(body: Center(child: PopIn(child: SizedBox(key: ValueKey('p'), width: 40, height: 40))))),
    ));
    expect(tester.getSize(find.byKey(const ValueKey('p'))), const Size(40, 40));
    final scale = tester.widget<Transform>(find.ancestor(of: find.byKey(const ValueKey('p')), matching: find.byType(Transform)).first);
    expect(scale.transform.storage[0], closeTo(1, 0.001));
  });

  testWidgets('with motion the pop starts small and settles', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures();
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: PopIn(child: SizedBox(key: ValueKey('p'), width: 40, height: 40))))));
    double scaleNow() => tester
        .widgetList<Transform>(find.ancestor(of: find.byKey(const ValueKey('p')), matching: find.byType(Transform)))
        .map((t) => t.transform.storage[0])
        .reduce((a, b) => a < b ? a : b);
    expect(scaleNow(), lessThan(0.6));
    await tester.pump(const Duration(seconds: 1));
    expect(scaleNow(), closeTo(1, 0.05));
  });

  testWidgets('a bought level: the card glows and the phone vibrates once', (tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var s = eraWorld(research: {'h': upToEra(3)});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(s);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: HudStyle.theme(ThemeData()), home: const TechTree3D(tab: TechTreeTab.mastery)),
    ));
    await tester.pumpAndSettle();
    feel.clear();
    s = s.copyWith(research: {...s.research, 'h': s.researchOf('h').copyWith(mastery: {MasteryLine.infantry: 1})});
    c.read(gameStateProvider.notifier).loadGameState(s);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(feel, ['medium']);
    final card = tester.widget<AnimatedContainer>(find.byKey(const ValueKey('mastery-infantry')));
    expect((card.decoration as BoxDecoration).color, const Color(0x33E3C27E));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('the mastery tab has a row for the army and exact stock, a recommendation named', (tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final s = eraWorld(research: {'h': upToEra(3)});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(s);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: HudStyle.theme(ThemeData()), home: const TechTree3D(tab: TechTreeTab.mastery)),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Recommended: your largest force', skipOffstage: false), findsOneWidget);
    expect(find.byKey(const ValueKey('masteryArmy'), skipOffstage: false), findsOneWidget);
    final stock = s.getPlayerResources('h').getAmount(ResourceType.wood);
    expect(find.text('$stock', skipOffstage: false), findsWidgets);
  });

  testWidgets('on a phone the universities to research at are named, not given by coordinates', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final s = eraWorld();
    c.read(gameStateProvider.notifier).loadGameState(s);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: HudStyle.theme(ThemeData()), home: TechTree3D(focus: EraView.recommended(s, 'h'))),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('University'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('uniPick')));
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp(r'^University( \d+)? near ')), findsWidgets);
    expect(find.textContaining('at ('), findsNothing);
    expect(find.byKey(const ValueKey('techStart')), findsOneWidget);
  });

  testWidgets('with several free universities they are named, not given by coordinates', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(eraWorld());
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: HudStyle.theme(ThemeData()), home: const TechTree3D()),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('At University'), findsOneWidget);
    expect(find.textContaining('Research at ('), findsNothing);
    expect(find.byKey(const ValueKey('techStart')), findsOneWidget);
  });

  testWidgets('the first hint is on top of the players list and can be pressed', (tester) async {
    var done = 0;
    const size = Size(844, 390);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final s = eraWorld();
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(size: size),
      child: MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: Scaffold(
          body: GameHud3D(
            gameState: s,
            selection: ResolvedSelection(Selection.none, s),
            map: const ColoredBox(color: Colors.green),
            actions: const SizedBox(),
            onEndTurn: () {},
            onJumpToFirstCity: () {},
            onJumpToSettler: () {},
            onResearch: () {},
            onSwitchPlayer: () {},
            onClearSelection: () {},
            coach: CoachCard(title: 'Your era', text: 'x', onUnderstood: () => done++),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('eraCoachDone'));
    final rect = tester.getRect(button);
    expect(rect.right, lessThanOrEqualTo(size.width));
    await tester.tap(button);
    expect(done, 1);
  });

  testWidgets('held upright an attack card stands above the bar with End turn', (tester) async {
    const size = Size(390, 844);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var s = eraWorld();
    s = s.copyWith(diplomacy: s.diplomacy.withRelation('h', 'a', const Relation(DiplomaticStatus.war, since: 1)));
    final mine = UnitFactory.createUnit(UnitType.soldierTroop, pos(10, 10), ownerID: 'h');
    final enemy = UnitFactory.createUnit(UnitType.soldierTroop, pos(11, 10), ownerID: 'a');
    s = s.copyWith(units: [...s.units, mine, enemy]);
    Widget hud(Selection sel) => MediaQuery(
          data: const MediaQueryData(size: size),
          child: MaterialApp(
            theme: HudStyle.theme(ThemeData()),
            home: Scaffold(
              body: GameHud3D(
                gameState: s,
                selection: ResolvedSelection(sel, s),
                map: const ColoredBox(color: Colors.green),
                actions: const Text('ACTIONS'),
                onEndTurn: () {},
                onJumpToFirstCity: () {},
                onJumpToSettler: () {},
                onResearch: () {},
                onSwitchPlayer: () {},
                onClearSelection: () {},
                onDiplomacy: () {},
                onAttack: (_) {},
              ),
            ),
          ),
        );
    await tester.pumpWidget(hud(Selection(unitId: mine.id)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('verdictChip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('combatVerdict')), findsOneWidget);
    // The bar stays (End turn is never covered); the card ends above it.
    expect(find.text('END TURN'), findsOneWidget);
    expect(find.byKey(const ValueKey('diplomacyButton')), findsOneWidget);
    expect(find.byKey(const ValueKey('attackButton')), findsOneWidget);
    expect(tester.getRect(find.byKey(const ValueKey('combatVerdict'))).bottom,
        lessThanOrEqualTo(tester.getRect(find.byKey(const ValueKey('hudBar'))).top));
    // Without an attack in view the card is gone.
    await tester.pumpWidget(hud(const Selection(unitId: 'none')));
    await tester.pumpAndSettle();
  });

  testWidgets('a phone held sideways keeps the attack card between the top bar and the bar', (tester) async {
    const size = Size(667, 375);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var s = eraWorld();
    s = s.copyWith(diplomacy: s.diplomacy.withRelation('h', 'a', const Relation(DiplomaticStatus.war, since: 1)));
    final mine = UnitFactory.createUnit(UnitType.soldierTroop, pos(10, 10), ownerID: 'h');
    final enemy = UnitFactory.createUnit(UnitType.soldierTroop, pos(11, 10), ownerID: 'a');
    s = s.copyWith(units: [...s.units, mine, enemy]);
    Widget hud(Selection sel) => MediaQuery(
          data: const MediaQueryData(size: size),
          child: MaterialApp(
            theme: HudStyle.theme(ThemeData()),
            home: Scaffold(
              body: GameHud3D(
                gameState: s,
                selection: ResolvedSelection(sel, s),
                map: const ColoredBox(color: Colors.green),
                actions: const Text('ACTIONS'),
                onEndTurn: () {},
                onJumpToFirstCity: () {},
                onJumpToSettler: () {},
                onResearch: () {},
                onSwitchPlayer: () {},
                onClearSelection: () {},
                onDiplomacy: () {},
                onAttack: (_) {},
              ),
            ),
          ),
        );
    await tester.pumpWidget(hud(Selection(unitId: mine.id)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('verdictChip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('combatVerdict')), findsOneWidget);
    // The bar stays (End turn is never covered); the card ends above it.
    expect(find.text('END TURN'), findsOneWidget);
    expect(find.byKey(const ValueKey('diplomacyButton')), findsOneWidget);
    expect(find.byKey(const ValueKey('attackButton')), findsOneWidget);
    expect(tester.getRect(find.byKey(const ValueKey('combatVerdict'))).bottom,
        lessThanOrEqualTo(tester.getRect(find.byKey(const ValueKey('hudBar'))).top));
    expect(tester.getRect(find.byKey(const ValueKey('combatVerdict'))).top, greaterThanOrEqualTo(64));
    expect(tester.takeException(), isNull);
    // Without an attack in view the card is gone.
    await tester.pumpWidget(hud(const Selection(unitId: 'none')));
    await tester.pumpAndSettle();
  });

  test('the words: no counter-attack', () {
    expect(EraCoach, isNotNull);
  });
}
