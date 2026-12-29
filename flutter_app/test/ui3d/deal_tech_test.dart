// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/deal_builder.dart';
import 'package:flutter_city_frontend/ui3d/hud/deal_tech.dart';
import 'package:flutter_city_frontend/ui3d/hud/diplomacy_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/rival_era.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';
import '../diplomacy_window.dart';
import 'package:game_ai/internals.dart';

void main() {
  // The player ('h', era III) and Rival 3 ('c', era IV with more technologies, an ally);
  // Rival 1 ('a') stands in era II.
  GameState world({List<TechTransfer> transfers = const [], bool aLibrary = true}) {
    var s = eraWorld(research: {
      'h': upToEra(2),
      'a': upToEra(1),
      'c': {...upToEra(2), ...eraIds(3)},
    }, transfers: transfers);
    s = s.copyWith(diplomacy: s.diplomacy.withRelation('h', 'c', const Relation(DiplomaticStatus.alliance, since: 1)));
    if (!aLibrary) {
      s = s.copyWith(buildings: [for (final b in s.buildings) if (!(b.ownerID == 'a' && b.type == BuildingType.library)) b]);
    }
    return s;
  }

  Future<ProviderContainer> open(WidgetTester tester, GameState state,
      {Size size = const Size(844, 390), double scale = 1.0, DealTerms initial = const DealTerms(), String other = 'c'}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final notifier = c.read(gameStateProvider.notifier);
    notifier.loadGameState(state);
    // Easy computer players do not trade technologies (a hard no that can still be sent).
    for (final id in ['a', 'b', 'c']) {
      // (No doctrine: no AI has played a round here, so none has a plan to forecast from.)
      notifier.setAiPlayerProfile(id, AiDifficulty.easy.profile.copyWith(style: StyleMode.neutral));
    }
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        builder: (context, child) =>
            MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => DealBuilder.show(context,
                    me: 'h', other: other, otherName: state.playerManager.getPlayer(other)!.name, initial: initial),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return c;
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final f = find.byKey(ValueKey(key));
    await tester.ensureVisible(f);
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  testWidgets('the builder has a row for the technology you take and one for the one you give', (tester) async {
    await open(tester, world());
    expect(find.byKey(const ValueKey('deal-tech-take')), findsOneWidget);
    expect(find.byKey(const ValueKey('deal-tech-give')), findsOneWidget);
    expect(find.text('YOU GIVE'), findsOneWidget);
    expect(find.text('YOU TAKE'), findsOneWidget);
    // Every row is at least 48 high, the steppers are 44 x 44.
    expect(tester.getSize(find.byKey(const ValueKey('deal-tech-take'))).height, greaterThanOrEqualTo(48));
    for (final k in ['give-plus', 'give-minus', 'get-plus', 'get-minus']) {
      final size = tester.getSize(find.byKey(ValueKey(k)));
      expect(size.width, greaterThanOrEqualTo(HudStyle.touch), reason: k);
      expect(size.height, greaterThanOrEqualTo(HudStyle.touch), reason: k);
    }
    // Quick picks are fingers high too.
    for (final k in ['deal-quick-100', 'deal-quick-500', 'deal-quick-max', 'deal-quick-sight']) {
      expect(tester.getSize(find.byKey(ValueKey(k))).height, greaterThanOrEqualTo(HudStyle.touch), reason: k);
    }
  });

  testWidgets('choosing a technology to take fills the row and the terms; one technology per deal', (tester) async {
    final s = world();
    final c = await open(tester, s);
    await tap(tester, 'deal-tech-take');
    expect(find.byKey(const ValueKey('tech-picker')), findsOneWidget);
    // What Rival 3 knows and you lack, nothing else.
    final wanted = RivalEraBlock.missing(s, 'h', 'c');
    expect(wanted, isNotEmpty);
    final listed = TechPicker.candidates(s, 'h', 'c', false, (id) => id).map((e) => e.$1.id).toSet();
    expect(listed, wanted.map((t) => t.id).toSet());
    final known = s.researchOf('h').completed.first;
    expect(listed, isNot(contains(known)), reason: 'known already');
    // The first row (the dearest that may go) is on screen.
    final pick = TechPicker.candidates(s, 'h', 'c', false, (id) => id).firstWhere((e) => e.$2 == null).$1;
    await tap(tester, 'tech-pick-${pick.id}');
    await tap(tester, 'tech-picker-apply');
    expect(find.text(pick.name), findsWidgets);
    // Giving one as well empties the first: a deal carries one technology.
    await tap(tester, 'deal-tech-give');
    final mine = s.researchOf('h').completed.where((id) => !s.researchOf('c').completed.contains(id));
    expect(mine, isEmpty, reason: 'Rival 3 knows everything I know: nothing to give');
    expect(find.byKey(const ValueKey('tech-picker-empty')), findsOneWidget);
    await tap(tester, 'tech-picker-close');
    expect(c.read(gameStateProvider), isNotNull);
  });

  testWidgets('a technology offered as taken is sent as the terms of the proposal', (tester) async {
    final s = world();
    final pick = RivalEraBlock.missing(s, 'h', 'c').firstWhere((t) => TechTradeRules.problem(s, 'h', 'c', DealTerms(techGet: t.id)) == null);
    final c = await open(tester, s, initial: DealTerms(techGet: pick.id));
    expect(find.text(pick.name), findsWidgets);
    // Easy players do not trade technologies: still a hard no, which the builder says.
    expect(find.textContaining('does not trade technologies'), findsWidgets);
    expect(find.byKey(const ValueKey('deal-verdict')), findsOneWidget);
    expect(find.textContaining('will likely refuse'), findsOneWidget);
    await tap(tester, 'deal-send');
    final sent = c.read(gameStateProvider).diplomacy.proposals.single;
    expect(sent.terms!.techGet, pick.id);
    expect(sent.terms!.techGive, isNull);
  });

  testWidgets('the time window blocks the deal with its reason and the rounds to wait', (tester) async {
    final s0 = world();
    final traded = eraIds(2).first;
    final s = world(transfers: [TechTransfer(s0.turn - 1, 'c', 'h', traded)]);
    final pick = RivalEraBlock.missing(s, 'h', 'c').first;
    await open(tester, s, initial: DealTerms(techGet: pick.id));
    expect(find.byKey(const ValueKey('deal-block-reason')), findsOneWidget);
    // One round ago, a window of 3 rounds for a person and a computer player: 2 more rounds.
    expect(find.text('Time window: next trade in 2 rounds'), findsOneWidget);
    expect(find.textContaining('one technology in ${EraRules.humanWindow} rounds per pair'), findsOneWidget);
    expect(find.text('Blocked · 2 R'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('deal-send'))).onPressed, isNull);
  });

  testWidgets('without a technology the window is only noted', (tester) async {
    final s0 = world();
    final s = world(transfers: [TechTransfer(s0.turn - 2, 'c', 'h', eraIds(2).first)]);
    await open(tester, s);
    expect(find.byKey(const ValueKey('deal-window-note')), findsOneWidget);
    expect(find.textContaining('next trade with Rival 3 in 1 round'), findsOneWidget);
  });

  testWidgets('the picker says why a technology cannot go: era too high, bought lately, no library', (tester) async {
    final bought = eraIds(2).last;
    final s0 = world();
    // Rival 1 (era II) gets my technologies: era III ones are too high; one of mine was bought 5 rounds ago.
    final s = world(transfers: [TechTransfer(s0.turn - 5, 'b', 'h', bought)]);
    final h = {...s.researchOf('h').completed, ...eraIds(3).take(1)};
    final withThree = s.copyWith(research: {...s.research, 'h': PlayerResearch(completed: h)});
    await open(tester, withThree, other: 'a');
    await tap(tester, 'deal-tech-give');
    final list = TechPicker.candidates(withThree, 'h', 'a', true, (id) => id == 'h' ? 'You' : 'Rival 1');
    final reasons = {for (final (t, why) in list) t.id: why};
    expect(reasons[eraIds(3).first], 'Era III: higher than Rival 1\'s era III'.replaceAll('era III', 'era ${EraRules.romanOf(EraRules.eraOf(withThree, 'a'))}'));
    expect(reasons[bought], startsWith('Bought lately: not for sale for 15 more rounds'));
    expect(reasons[eraIds(1).first], isNull, reason: 'Rival 1 knows all of era I already: it is not listed');
    // The tradable ones come first, the blocked ones with a lock and the reason after them.
    final order = [for (final (_, why) in list) why == null];
    expect(order, [...order.where((x) => x), ...order.where((x) => !x)]);
    await tester.drag(find.descendant(of: find.byKey(const ValueKey('tech-picker')), matching: find.byType(ListView)), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bought lately'), findsOneWidget);
    expect(find.textContaining('Era III: higher than'), findsOneWidget);
    // A blocked row cannot be picked.
    await tester.tap(find.textContaining('Bought lately'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tech-picker')), findsOneWidget);
  });

  testWidgets('the rules of the receiver: no library, already known', (tester) async {
    final s = world(aLibrary: false);
    final id = eraIds(2).first;
    String? why(DealTerms t) => TechTradeText.reason(s, 'h', 'a', t, (x) => x == 'h' ? 'You' : 'Rival 1');
    expect(why(const DealTerms(techGet: 'agi_2')), 'AGI cannot be traded');
    expect(why(DealTerms(techGive: eraIds(2).first)), 'Rival 1 has no library to keep it in');
    expect(why(DealTerms(techGet: id)), isNotNull, reason: 'Rival 1 does not know it');
    final s2 = world();
    expect(TechTradeText.reason(s2, 'h', 'c', DealTerms(techGet: eraIds(2).first), (x) => x == 'h' ? 'You' : 'Rival 3'),
        'You already know it');
  });

  testWidgets('at text scale 1.3 the terms scroll and the actions stay in view', (tester) async {
    final s = world();
    final pick = RivalEraBlock.missing(s, 'h', 'c').first;
    await open(tester, s, scale: 1.3, initial: DealTerms(techGet: pick.id));
    expect(tester.takeException(), isNull);
    final send = tester.getRect(find.byKey(const ValueKey('deal-send')));
    expect(send.bottom, lessThanOrEqualTo(390));
    expect(send.height, greaterThanOrEqualTo(HudStyle.touch));
  });

  testWidgets('the info button explains the rules of technology deals and is a finger big', (tester) async {
    await open(tester, world());
    final info = find.byKey(const ValueKey('deal-info'));
    expect(tester.getSize(info).shortestSide, greaterThanOrEqualTo(HudStyle.touch));
    await tester.tap(info);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('deal-rules')), findsOneWidget);
    expect(find.textContaining('One technology per deal'), findsWidgets);
    expect(find.textContaining('cannot be sold on for ${EraRules.resaleBan} rounds'), findsOneWidget);
  });

  testWidgets('quick picks: +100 and Max fill the payment, Sight 10 R shares sight for ten rounds', (tester) async {
    await open(tester, world());
    await tap(tester, 'deal-quick-100');
    expect(tester.widget<Text>(find.byKey(const ValueKey('give-value'))).data, '100');
    await tap(tester, 'deal-quick-max');
    final cap = DealRules.paymentCap(world(), 'h', ResourceType.iron);
    expect(tester.widget<Text>(find.byKey(const ValueKey('give-value'))).data, '$cap');
    await tap(tester, 'deal-quick-sight');
    expect(tester.widget<FilterChip>(find.byKey(const ValueKey('deal-chip-sight'))).selected, isTrue);
    expect(find.text('Map sight 10 R'), findsOneWidget);
  });

  testWidgets('the rival card has the era comparison and catch-up chips that open the offer with the technology', (tester) async {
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
        home: Scaffold(body: Builder(builder: (context) => Center(child: TextButton(onPressed: () => Diplomacy3D.show(context), child: const Text('open'))))),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await about(tester, 'c', 'era');
    expect(find.byKey(const ValueKey('rival-era-c')), findsOneWidget);
    expect(find.text('ERA COMPARISON'), findsWidgets);
    expect(find.textContaining('seen: −50 % time (ally)'), findsOneWidget);
    final missing = RivalEraBlock.missing(s, 'h', 'c');
    final shown = missing.take(RivalEraBlock.maxChips);
    for (final t in shown) {
      final chip = find.byKey(ValueKey('catch-up-chip-${t.id}'));
      await tester.ensureVisible(chip);
      expect(tester.getSize(chip).height, greaterThanOrEqualTo(48), reason: t.id);
    }
    final first = missing.first;
    final chip = find.byKey(ValueKey('catch-up-chip-${first.id}'));
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    // The builder is open with the technology preselected.
    expect(find.byKey(const ValueKey('deal-builder')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('deal-tech-take')), matching: find.text(first.name)), findsOneWidget);
  });

  testWidgets('a rival that is not seen shows no research on its card (fog of war)', (tester) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final s = world().copyWith(fogOfWar: true);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(s);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: Scaffold(body: Builder(builder: (context) => Center(child: TextButton(onPressed: () => Diplomacy3D.show(context), child: const Text('open'))))),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // Rival 3 is an ally (research is shared): seen. Rival 1 and 2 are out of sight.
    await about(tester, 'c', 'era');
    expect(find.byKey(const ValueKey('catch-up-c')), findsOneWidget);
    expect(find.text('ERA COMPARISON'), findsOneWidget);
    for (final (id, rival) in [('a', 'Rival 1'), ('b', 'Rival 2')]) {
      await about(tester, id, 'era');
      expect(find.textContaining('You do not see the research of $rival'), findsOneWidget);
      expect(find.byKey(ValueKey('catch-up-$id')), findsNothing);
      expect(find.text('ERA COMPARISON'), findsNothing);
    }
  });
}
