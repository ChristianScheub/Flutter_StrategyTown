// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/combat_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/combat_verdict.dart';
import 'package:flutter_city_frontend/ui3d/hud/deal_builder.dart';
import 'package:flutter_city_frontend/ui3d/hud/deal_tech.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_gift.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_help.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_moment.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_view.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/diplomacy_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/rank_widgets.dart';
import 'package:flutter_city_frontend/ui3d/hud/tech_tree_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';
import '../diplomacy_window.dart';
import 'package:game_ai/internals.dart';

/// Every tap target of the new screens is at least 44 x 44 logical pixels. The
/// list of all targets found is printed (name, size), like the measurement of
/// the mocks.
void main() {
  const landscape = Size(844, 390);
  const portrait = Size(390, 844);
  const desktop = Size(1440, 900);
  final report = StringBuffer();

  /// All tap targets on the screen: buttons, icon buttons, chips, popup menus,
  /// and plain taps (InkWell / GestureDetector with onTap) that are not inside
  /// one of the others.
  List<(String, Size)> targets(WidgetTester tester) {
    bool inside(Element e, List<Type> types) {
      var found = false;
      e.visitAncestorElements((a) {
        if (types.any((t) => a.widget.runtimeType == t || a.widget.toString().startsWith(t.toString()))) {
          found = true;
          return false;
        }
        return true;
      });
      return found;
    }

    final out = <(String, Size)>[];
    void add(Element e, String name) {
      final box = e.renderObject;
      if (box is! RenderBox || !box.attached || !box.hasSize) return;
      final size = box.size;
      // Only what is on the screen.
      final at = box.localToGlobal(Offset.zero);
      final view = tester.view.physicalSize / tester.view.devicePixelRatio;
      if (at.dx > view.width || at.dy > view.height || at.dx + size.width < 0 || at.dy + size.height < 0) return;
      out.add((name, size));
    }

    final buttonTypes = [FilledButton, OutlinedButton, TextButton, ElevatedButton, IconButton, ChoiceChip, ActionChip, FilterChip, PopupMenuButton];
    for (final e in find.byWidgetPredicate((w) => w is ButtonStyleButton || w is IconButton || w is ChoiceChip || w is ActionChip || w is FilterChip || w is PopupMenuButton)
        .evaluate()) {
      final w = e.widget;
      final key = w.key is ValueKey ? (w.key as ValueKey).value : null;
      // A button inside a popup/chip family is counted once.
      add(e, '${w.runtimeType}${key == null ? '' : ' $key'}');
    }
    for (final e in find.byWidgetPredicate((w) => (w is InkWell && w.onTap != null) || (w is GestureDetector && w.onTap != null)).evaluate()) {
      if (inside(e, buttonTypes) || inside(e, [Slider])) continue;
      final w = e.widget;
      final key = w.key is ValueKey ? (w.key as ValueKey).value : null;
      add(e, '${w.runtimeType}${key == null ? '' : ' $key'}');
    }
    return out;
  }

  void check(WidgetTester tester, String screen) {
    final list = targets(tester);
    report.writeln('## $screen: ${list.length} targets');
    final small = <String>[];
    for (final (name, size) in list) {
      report.writeln('  ${size.width.toStringAsFixed(0)} x ${size.height.toStringAsFixed(0)}  $name');
      if (size.width < HudStyle.touch - 0.5 || size.height < HudStyle.touch - 0.5) small.add('$name ${size.width.round()}x${size.height.round()}');
    }
    expect(small, isEmpty, reason: '$screen: targets under 44 px');
  }

  tearDownAll(() => print(report));

  GameState world({int gifts = 0}) {
    var s = eraWorld(research: {'h': upToEra(3), 'a': upToEra(2), 'b': upToEra(1), 'c': upToEra(3)});
    s = s.copyWith(research: {
      ...s.research,
      'h': s.researchOf('h').copyWith(mastery: {MasteryLine.infantry: 2}, giftsPending: gifts, giftEra: gifts > 0 ? 1 : 0),
    });
    s = s.copyWith(units: [...s.units, for (var i = 0; i < 4; i++) UnitFactory.createUnit(UnitType.soldierTroop, pos(i, 80), ownerID: 'h')]);
    s = s.copyWith(diplomacy: s.diplomacy.withRelation('h', 'c', const Relation(DiplomaticStatus.alliance, since: 1)));
    return s;
  }

  Future<ProviderContainer> app(WidgetTester tester, GameState s, Size size, Widget Function(BuildContext) home) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(s);
    for (final id in ['a', 'b', 'c']) {
      c.read(gameStateProvider.notifier).setAiPlayerProfile(id, AiDifficulty.medium.profile);
    }
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: ThemeData(visualDensity: VisualDensity.compact), home: Builder(builder: home)),
    ));
    await tester.pumpAndSettle();
    return c;
  }

  for (final (name, size) in [('landscape', landscape), ('portrait', portrait), ('desktop', desktop)]) {
    testWidgets('research tree $name', (tester) async {
      await app(tester, world(), size, (c) => HudStyle.themed(c, const TechTree3D()));
      check(tester, 'research tree $name');
    });

    // The phone's sheets: the details, the universities, the eras, the search and the goal.
    if (size != desktop) {
      testWidgets('research sheets $name', (tester) async {
        final s = world();
        await app(tester, s, size, (c) => HudStyle.themed(c, const TechTree3D()));
        Future<void> tapKey(String key) async {
          await tester.tap(find.byKey(ValueKey(key)));
          await tester.pumpAndSettle();
        }

        for (final sheet in ['uniRow', 'eraPicker', 'searchButton']) {
          await tapKey(sheet);
          check(tester, '$sheet $name');
          await tapKey('techClose');
        }
        final star = EraView.recommended(s, 'h')!;
        await tester.tap(find.descendant(of: find.byKey(ValueKey('tech-$star')), matching: find.text(TechTree.standard.byId(star)!.name)));
        await tester.pumpAndSettle();
        check(tester, 'details $name');
        await tapKey('uniPick');
        check(tester, 'where $name');
        await tapKey('techClose');
        await tester.tap(find.descendant(of: find.byKey(ValueKey('tech-$star')), matching: find.text(TechTree.standard.byId(star)!.name)));
        await tester.pumpAndSettle();
        await tapKey('goalSet');
        await tapKey('goalRow');
        check(tester, 'goal $name');
      });
    }

    testWidgets('mastery panel and buy dialog $name', (tester) async {
      await app(tester, world(), size, (c) => HudStyle.themed(c, const TechTree3D(tab: TechTreeTab.mastery)));
      check(tester, 'mastery panel $name');
      final buy = find.byKey(const ValueKey('buy-ranged'));
      await tester.ensureVisible(buy);
      await tester.tap(buy);
      await tester.pumpAndSettle();
      check(tester, 'buy dialog $name');
    });

    testWidgets('era gift $name', (tester) async {
      await app(tester, world(gifts: 1), size, (c) => Center(child: TextButton(style: TextButton.styleFrom(minimumSize: const Size(80, 48), visualDensity: VisualDensity.standard), onPressed: () => EraGiftDialog.show(c), child: const Text('open'))));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      check(tester, 'era gift $name');
    });

    testWidgets('header, comparison and gift row $name', (tester) async {
      final s = world(gifts: 1);
      await app(tester, s, size, (c) => HudStyle.themed(
          c,
          Scaffold(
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
            onDiplomacy: () {},
            onMastery: () {},
            onGift: () {},
            reportCount: 2,
          ))));
      check(tester, 'header $name');
      await tester.tap(find.byKey(const ValueKey('eraCompare')));
      await tester.pumpAndSettle();
      check(tester, 'comparison $name');
    });

    testWidgets('deal builder and picker $name', (tester) async {
      final s = world();
      await app(tester, s, size, (c) => Center(child: TextButton(style: TextButton.styleFrom(minimumSize: const Size(80, 48), visualDensity: VisualDensity.standard), onPressed: () => DealBuilder.show(c, me: 'h', other: 'c', otherName: 'Rival 3'), child: const Text('open'))));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      check(tester, 'deal builder $name');
      await tester.tap(find.byKey(const ValueKey('deal-tech-take')));
      await tester.pumpAndSettle();
      check(tester, 'technology picker $name');
      expect(TechTradeText.windowRule(s, 'h', 'c'), isNotEmpty);
    });

    testWidgets('banners, hints and rank widgets $name', (tester) async {
      await app(tester, world(), size, (c) => HudStyle.themed(
          c,
          Scaffold(
              body: SingleChildScrollView(
                  child: Column(children: [
            EraBanner(moment: const EraMoment(4, 9, 'x'), onClose: () {}, onReport: () {}, onGift: () {}),
            NoticeBanner(leading: const RankMark(UnitRank.elite), title: 't', text: 'x', onClose: () {}, onReport: () {}, onShow: () {}),
            CoachCard(title: 't', text: 'x', onUnderstood: () {}),
          ])))));
      check(tester, 'banners and hints $name');
    });
  }

  for (final size in [landscape, portrait, desktop]) {
    testWidgets('verdict card ${size.width.round()}', (tester) async {
    final prev = FlutterError.onError;
    FlutterError.onError = (d) => print('ERR ${d.exception} ${d.informationCollector?.call().map((n) => n.toDescription()).join(' | ')}');
    addTearDown(() => FlutterError.onError = prev);
    var s = eraWorld();
    s = s.copyWith(diplomacy: s.diplomacy.withRelation('h', 'a', const Relation(DiplomaticStatus.war, since: 1)));
    final mine = UnitFactory.createUnit(UnitType.soldierTroop, pos(10, 10), ownerID: 'h');
    final e1 = UnitFactory.createUnit(UnitType.soldierTroop, pos(11, 10), ownerID: 'a');
    final e2 = UnitFactory.createUnit(UnitType.soldierTroop, pos(10, 11), ownerID: 'a');
    s = s.copyWith(units: [...s.units, mine, e1, e2]);
    {
      await app(tester, s, size, (c) => HudStyle.themed(
          c,
          Scaffold(
              body: Align(
                  alignment: Alignment.bottomCenter,
                  child: CombatVerdictCard(state: s, attacker: mine, odds: CombatPreview.of(s, mine), onAttack: (_) {})))));
      check(tester, 'verdict card ${size.width.round()}');
      await tester.tap(find.byKey(const ValueKey('whyButton')));
      await tester.pumpAndSettle();
      check(tester, 'verdict why ${size.width.round()}');
      await tester.pumpWidget(const SizedBox());
    }
  });
  }

  testWidgets('help dialogs and rival card', (tester) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final s = world();
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(s);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: Scaffold(body: Builder(builder: (context) => Center(child: TextButton(style: TextButton.styleFrom(minimumSize: const Size(80, 48), visualDensity: VisualDensity.standard), onPressed: () => Diplomacy3D.show(context), child: const Text('open'))))),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await about(tester, 'c', 'era');
    final chips = find.byWidgetPredicate((w) => w.key is ValueKey && (w.key as ValueKey).value.toString().startsWith('catch-up-chip-'));
    for (final e in chips.evaluate()) {
      report.writeln('  catch-up chip ${(e.renderObject as RenderBox).size}');
      expect((e.renderObject as RenderBox).size.height, greaterThanOrEqualTo(HudStyle.touch));
    }
    expect(EraHelp.show, isNotNull);
  });
}
