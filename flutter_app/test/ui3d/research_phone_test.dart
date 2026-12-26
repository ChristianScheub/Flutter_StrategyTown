// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/autopilot/research_planner.dart';
import 'package:flutter_city_frontend/services/autopilot/research_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/research_settings.dart';
import 'package:flutter_city_frontend/services/research_news.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_moment.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_view.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_nav.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/research_tree_model.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_city_frontend/ui3d/hud/tech_tree_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';

/// The flows of the research tree on a phone (the tree that only scrolls down).
void main() {
  const portrait = Size(390, 844);
  final tree = TechTree.standard;
  Technology tech(String id) => tree.byId(id)!;

  Future<ProviderContainer> open(WidgetTester tester, GameState state,
      {Size size = portrait, double scale = 1.0, String? focus}) async {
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
        home: TechTree3D(focus: focus),
      ),
    ));
    await tester.pumpAndSettle();
    return c;
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) => tap(tester, find.byKey(ValueKey(key)));

  Future<void> tapCard(WidgetTester tester, String id) => tap(
      tester, find.descendant(of: find.byKey(ValueKey('tech-$id')), matching: find.text(tech(id).name)));

  String textsOf(WidgetTester tester, String key) => tester
      .widgetList<Text>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Text)))
      .map((t) => t.data ?? t.textSpan!.toPlainText())
      .join('|');

  // Era III with four of its technologies, everything paid for, two universities.
  GameState third({Set<String>? mine}) {
    final three = eraIds(3).where((t) => t != 'engineering').toList();
    return eraWorld(research: {'h': mine ?? {...upToEra(2), ...three.take(4)}});
  }

  group('the list of an era', () {
    test('a tree: each card under one open requirement, at most two levels, the rest said in words', () {
      final nodes = ResearchTree.forest(ResearchTree.techsOf(3), upToEra(2));
      expect(nodes.map((n) => n.tech.id).toSet(), eraIds(3).toSet());
      final at = {for (var i = 0; i < nodes.length; i++) nodes[i].tech.id: i};
      for (final n in nodes) {
        expect(n.level, lessThanOrEqualTo(maxResearchLevel));
        if (n.parent != null) {
          expect(at[n.parent]!, lessThan(at[n.tech.id]!), reason: '${n.tech.id} after ${n.parent}');
          expect(n.tech.requires, contains(n.parent));
          // Only where the indentation is at its limit is the parent said in words as well.
          final capped = n.level == maxResearchLevel && nodes[at[n.parent]!].level == maxResearchLevel;
          expect(n.also.contains(n.parent), capped, reason: n.tech.id);
        }
      }
    });

    testWidgets('researched ones are folded away above; the recommended one has a button of its own', (tester) async {
      final s = third();
      await open(tester, s);
      final done = eraIds(3).firstWhere((id) => s.researchOf('h').completed.contains(id));
      expect(find.byKey(ValueKey('tech-$done')), findsNothing);
      expect(find.text('4 researched'), findsOneWidget);
      await tapKey(tester, 'researchedToggle');
      expect(find.byKey(ValueKey('tech-$done')), findsOneWidget);
      final star = EraView.recommended(s, 'h')!;
      expect(find.byKey(ValueKey('research-$star')), findsOneWidget);
      expect(find.byKey(const ValueKey('recommendedStar')), findsOneWidget);
    });

    testWidgets('a tap on Research starts it at the fastest university, says so and keeps the list open', (tester) async {
      final s = third();
      final c = await open(tester, s);
      final star = EraView.recommended(s, 'h')!;
      await tapKey(tester, 'research-$star');
      expect(c.read(gameStateProvider).researchOf('h').active.values.map((a) => a.techId), [star]);
      expect(find.byKey(const ValueKey('startedNote')), findsOneWidget);
      expect(find.textContaining('${tech(star).name} started'), findsOneWidget);
      expect(textsOf(tester, 'tech-$star'), contains('rounds left · near'));
      expect(textsOf(tester, 'uniRow'), contains('1 of 2 free'));
      // Nothing undoes or cancels it.
      expect(find.textContaining('Undo'), findsNothing);
      await tester.pump(const Duration(seconds: 4));
      expect(find.byKey(const ValueKey('startedNote')), findsNothing);
    });

    testWidgets('all universities busy: the card says when one is free, in red, and has no button', (tester) async {
      var s = third();
      final unis = [for (final b in s.buildings) if (b.ownerID == 'h' && b.type == BuildingType.university) b.id];
      final three = eraIds(3).where((t) => !s.researchOf('h').completed.contains(t)).toList();
      s = s.copyWith(research: {
        ...s.research,
        'h': s.researchOf('h').copyWith(active: {unis[0]: ActiveResearch(three[0], 3), unis[1]: ActiveResearch(three[1], 5)}),
      });
      await open(tester, s);
      expect(textsOf(tester, 'uniRow'), contains('All 2 busy · next in 3 R'));
      final waiting = tree.technologies.firstWhere((t) => t.era == 3 && TechTree3D.statusOf(s, 'h', t) == TechStatus.available);
      expect(textsOf(tester, 'tech-${waiting.id}'), contains('free university in 3 R'));
      expect(find.byKey(ValueKey('research-${waiting.id}')), findsNothing);
      await tapKey(tester, 'uniRow');
      expect(find.text('Your universities'), findsOneWidget);
      expect(find.text(tech(three[0]).name), findsWidgets);
      expect(find.byType(LinearProgressIndicator), findsWidgets);
    });

    testWidgets('too few resources: the card names what is missing and the sheet cannot start it', (tester) async {
      var s = third();
      final players = s.playerManager.updatePlayerResources('h', ResourcesCollection.initial());
      s = s.copyWith(playerManager: players);
      await open(tester, s);
      final open3 = tree.technologies.firstWhere((t) => t.era == 3 && TechTree3D.statusOf(s, 'h', t) == TechStatus.available);
      expect(textsOf(tester, 'tech-${open3.id}'), contains('short'));
      expect(find.byKey(ValueKey('research-${open3.id}')), findsNothing);
      await tapCard(tester, open3.id);
      expect(tester.widget<FilledButton>(find.byKey(const ValueKey('techStart'))).onPressed, isNull);
      expect(find.byKey(const ValueKey('techBlocker')), findsOneWidget);
    });

    testWidgets('another university can be chosen before starting', (tester) async {
      final s = third();
      final c = await open(tester, s);
      final star = EraView.recommended(s, 'h')!;
      await tapCard(tester, star);
      await tapKey(tester, 'uniPick');
      final unis = [for (final b in s.buildings) if (b.ownerID == 'h' && b.type == BuildingType.university) b.id]..sort();
      await tapKey(tester, 'uni-${unis.last}');
      await tapKey(tester, 'techStart');
      expect(c.read(gameStateProvider).researchOf('h').active.keys, [unis.last]);
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('chips walk through what a technology needs and opens, and back', (tester) async {
      final s = third();
      await open(tester, s);
      await tapCard(tester, 'engineering');
      final need = tech('engineering').requires.first;
      await tapKey(tester, 'need-$need');
      expect(tester.widget<Text>(find.byKey(const ValueKey('techName'))).data, tech(need).name);
      await tapKey(tester, 'sheetBack');
      expect(tester.widget<Text>(find.byKey(const ValueKey('techName'))).data, 'Engineering');
    });

    testWidgets('the branch filter leaves only that branch', (tester) async {
      final s = third();
      await open(tester, s);
      final naval = tree.technologies.where((t) => t.era == 3 && t.branch == TechBranch.naval && !s.researchOf('h').completed.contains(t.id));
      final other = tree.technologies.firstWhere((t) => t.era == 3 && t.branch != TechBranch.naval && !s.researchOf('h').completed.contains(t.id));
      await tapKey(tester, 'techFilter');
      await tapKey(tester, 'filter-naval');
      for (final t in naval) {
        expect(find.byKey(ValueKey('tech-${t.id}')), findsOneWidget, reason: t.id);
      }
      expect(find.byKey(ValueKey('tech-${other.id}')), findsNothing);
    });

    testWidgets('every era is shown by branches that open and close, and stay as they were left', (tester) async {
      final s = third();
      await open(tester, s);
      final left = [for (final t in ResearchTree.techsOf(3)) if (!s.researchOf('h').completed.contains(t.id)) t];
      final branches = {for (final t in left) t.branch};
      for (final b in TechBranch.values) {
        expect(find.byKey(ValueKey('branchHead-${b.name}')), branches.contains(b) ? findsOneWidget : findsNothing, reason: b.name);
      }
      // Everything that can be researched is in sight from the start.
      for (final t in left.where((t) => TechTree3D.statusOf(s, 'h', t) == TechStatus.available)) {
        expect(find.byKey(ValueKey('tech-${t.id}')), findsOneWidget, reason: t.id);
      }
      final star = tech(EraView.recommended(s, 'h')!);
      final head = 'branchHead-${star.branch.name}';
      expect(tester.getSize(find.byKey(ValueKey(head))).height, greaterThanOrEqualTo(48));
      final semantics = tester.ensureSemantics();
      expect(tester.getSemantics(find.byKey(ValueKey(head))), isSemantics(hasExpandedState: true, isExpanded: true));
      await tapKey(tester, head);
      expect(find.byKey(ValueKey('tech-${star.id}')), findsNothing);
      expect(tester.getSemantics(find.byKey(ValueKey(head))), isSemantics(hasExpandedState: true, isExpanded: false));
      semantics.dispose();
      // Another era and back: still closed.
      await tapKey(tester, 'eraPicker');
      await tapKey(tester, 'eraTab-II');
      await tapKey(tester, 'eraPicker');
      await tapKey(tester, 'eraTab-III');
      expect(find.byKey(ValueKey('tech-${star.id}')), findsNothing);
      await tapKey(tester, head);
      expect(find.byKey(ValueKey('tech-${star.id}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('starting a research closes nothing', (tester) async {
      final s = third();
      await open(tester, s);
      final star = EraView.recommended(s, 'h')!;
      final before = [for (final t in ResearchTree.techsOf(3)) if (find.byKey(ValueKey('tech-${t.id}')).evaluate().isNotEmpty) t.id];
      await tapKey(tester, 'research-$star');
      for (final id in before) {
        expect(find.byKey(ValueKey('tech-$id')), findsOneWidget, reason: id);
      }
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('a finished era has no empty branches', (tester) async {
      await open(tester, third());
      await tapKey(tester, 'eraPicker');
      await tapKey(tester, 'eraTab-I');
      expect(find.byKey(const ValueKey('researchedToggle')), findsOneWidget);
      for (final b in TechBranch.values) {
        expect(find.byKey(ValueKey('branchHead-${b.name}')), findsNothing, reason: b.name);
      }
    });

    testWidgets("the branch of the era's key starts open, also while the key cannot be researched", (tester) async {
      final s = third();
      await open(tester, s);
      final key = tech(TechTree.eraKeys[3]!);
      expect(TechTree3D.statusOf(s, 'h', key), TechStatus.locked);
      expect(
        ResearchTree.techsOf(3).where((t) => t.branch == key.branch && TechTree3D.statusOf(s, 'h', t) == TechStatus.available),
        isEmpty,
        reason: 'nothing else opens the branch',
      );
      expect(find.byKey(ValueKey('tech-${key.id}')), findsOneWidget);
    });

    testWidgets('a locked era opens the branch of its key; a search hit opens its own and keeps the others', (tester) async {
      await open(tester, third());
      await tapKey(tester, 'eraPicker');
      await tapKey(tester, 'eraTab-V');
      final ofFive = ResearchTree.techsOf(5);
      final first = tech(TechTree.eraKeys[5]!).branch;
      final other = ofFive.firstWhere((t) => t.branch != first);
      for (final t in ofFive) {
        expect(find.byKey(ValueKey('tech-${t.id}')), t.branch == first ? findsOneWidget : findsNothing, reason: t.id);
      }
      await tapKey(tester, 'searchButton');
      await tester.enterText(find.byKey(const ValueKey('searchField')), other.name);
      await tester.pumpAndSettle();
      await tapKey(tester, 'found-${other.id}');
      await tapKey(tester, 'techClose');
      expect(find.byKey(ValueKey('tech-${other.id}')).hitTestable(), findsOneWidget);
      expect(find.byKey(ValueKey('tech-${ofFive.firstWhere((t) => t.branch == first).id}')), findsOneWidget);
    });

    testWidgets('setting a goal opens the branch of the next step', (tester) async {
      final s = third();
      final c = await open(tester, s);
      for (final b in TechBranch.values) {
        final head = find.byKey(ValueKey('branchHead-${b.name}'));
        if (head.evaluate().isNotEmpty && find.byKey(const ValueKey('researchList')).evaluate().isNotEmpty) {
          final opened = ResearchTree.techsOf(3).any((t) => t.branch == b && find.byKey(ValueKey('tech-${t.id}')).evaluate().isNotEmpty);
          if (opened) await tapKey(tester, 'branchHead-${b.name}');
        }
      }
      await tapKey(tester, 'searchButton');
      await tester.enterText(find.byKey(const ValueKey('searchField')), tech('fighters').name);
      await tester.pumpAndSettle();
      await tapKey(tester, 'found-fighters');
      await tapKey(tester, 'goalSet');
      final settings = c.read(researchAutopilotProvider).settings;
      final next = ResearchTree.nextStep(c.read(gameStateProvider), 'h', 'fighters', settings.preference)!;
      expect(find.byKey(ValueKey('tech-${next.id}')).hitTestable(), findsOneWidget);
    });

    testWidgets('no requirement is lost between branches: what has no line is said on the card', (tester) async {
      final s = third();
      await open(tester, s);
      for (var era = 2; era <= 6; era++) {
        await tapKey(tester, 'eraPicker');
        await tapKey(tester, 'eraTab-${EraRules.romanOf(era)}');
        for (final b in TechBranch.values) {
          final head = find.byKey(ValueKey('branchHead-${b.name}'));
          if (head.evaluate().isEmpty) continue;
          final shown = ResearchTree.techsOf(era)
              .any((t) => t.branch == b && find.byKey(ValueKey('tech-${t.id}')).evaluate().isNotEmpty);
          if (!shown) await tapKey(tester, 'branchHead-${b.name}');
        }
        for (final t in ResearchTree.techsOf(era)) {
          if (!t.implemented || s.researchOf('h').completed.contains(t.id) || ResearchTree.needsWholeEra(t)) continue;
          for (final r in t.requires) {
            if (s.researchOf('h').completed.contains(r) || tech(r).branch == t.branch) continue;
            expect(textsOf(tester, 'tech-${t.id}'), contains(tech(r).name), reason: '${t.id} needs $r');
          }
        }
      }
    });

    testWidgets('a researched requirement wears a drawn tick, and the line is read as one sentence', (tester) async {
      // Cavalry tactics needs horseback riding (researched) and gunpowder (open).
      await open(tester, third(mine: upToEra(2)));
      final t = tech('cavalry_tactics');
      if (find.byKey(ValueKey('tech-${t.id}')).evaluate().isEmpty) {
        await tapKey(tester, 'branchHead-${t.branch.name}');
      }
      final card = find.byKey(ValueKey('tech-${t.id}'));
      final line = find.descendant(of: card, matching: find.byWidgetPredicate((w) => w is Text && w.semanticsLabel != null));
      final read = tester.widget<Text>(line).semanticsLabel!;
      final name = tech('horseback_riding').name;
      expect(read, contains('$name, Researched'));
      expect(read, isNot(contains('✓')));
      expect(tester.widget<Text>(line).textSpan!.toPlainText(includeSemanticsLabels: false),
          contains('$name\u00a0${String.fromCharCode(Icons.check.codePoint)}'));
    });

    testWidgets('a locked era says what opens it; the way back says how much is still open', (tester) async {
      final s = third();
      await open(tester, s);
      await tapKey(tester, 'eraNext');
      final gate = EraView.gateOf(s, 'h', 3)!;
      expect(textsOf(tester, 'lockedEra'), 'Opens after III: ${gate.needed} of ${gate.total} and Engineering');
      final left = eraIds(3).where((t) => !s.researchOf('h').completed.contains(t)).length;
      // Era III is open and not finished: the way back to it says so.
      expect(find.text('$left open'), findsOneWidget);
    });

    testWidgets('the previous era shows what is open there', (tester) async {
      final s = eraWorld(research: {'h': {...upToEra(2), 'engineering', ...eraIds(3).take(8)}});
      await open(tester, s);
      expect(EraRules.eraOf(s, 'h'), 4);
      final left = eraIds(3).where((t) => !s.researchOf('h').completed.contains(t)).length;
      expect(find.text('$left open'), findsOneWidget);
    });
  });

  group('goal and search', () {
    testWidgets('a goal set from the details marks the next step, switches nothing on and spends nothing', (tester) async {
      final s = third();
      final c = await open(tester, s);
      final before = c.read(gameStateProvider).getPlayerResources('h').getAmount(ResourceType.wood);
      await tapKey(tester, 'searchButton');
      await tester.enterText(find.byKey(const ValueKey('searchField')), 'fighter');
      await tester.pumpAndSettle();
      await tapKey(tester, 'found-fighters');
      expect(find.byKey(const ValueKey('wayRounds')), findsOneWidget);
      await tapKey(tester, 'goalSet');
      final settings = c.read(researchAutopilotProvider).settings;
      expect(settings.goal, ResearchGoal.tech);
      expect(settings.techId, 'fighters');
      expect(settings.enabled, isFalse);
      expect(c.read(gameStateProvider).researchOf('h').active, isEmpty);
      expect(c.read(gameStateProvider).getPlayerResources('h').getAmount(ResourceType.wood), before);
      // The next step is the one the autopilot would take, and it is marked.
      final next = ResearchPlanner.ranked(s, 'h', settings).first.tech;
      expect(find.byKey(const ValueKey('nextTag')), findsOneWidget);
      expect(textsOf(tester, 'tech-${next.id}'), contains('goal: next'));
      expect(textsOf(tester, 'goalRow'), contains('Fighters · 0 of ${settings.goalSteps}'));
      expect(textsOf(tester, 'goalRow'), contains('next: ${next.name}'));
    });

    testWidgets('the way shown is the autopilot\'s own, the era gates included', (tester) async {
      final s = third();
      final way = ResearchTree.wayTo(s, 'h', 'fighters', ResearchPreference.balanced);
      expect(way.map((t) => t.id).toSet(), ResearchPlanner.neededFor(s, 'h', 'fighters', ResearchPreference.balanced));
      expect(way.map((t) => t.id), containsAll(['engineering', 'electricity', 'flight', 'fighters']));
    });

    testWidgets('with Auto on, research follows the goal; the goal can be removed and the count grows as it goes', (tester) async {
      final s = third();
      final c = await open(tester, s);
      final way = ResearchTree.wayTo(s, 'h', 'fighters', ResearchPreference.balanced);
      c.read(researchAutopilotProvider)
          .restore(ResearchSettings(goal: ResearchGoal.tech, techId: 'fighters', goalSteps: way.length));
      await tester.pumpAndSettle();
      await tapKey(tester, 'techAutoSwitch');
      expect(c.read(researchAutopilotProvider).settings.enabled, isTrue);
      final running = c.read(gameStateProvider).researchOf('h').active.values.map((a) => a.techId).toSet();
      expect(running, isNotEmpty);
      expect(way.map((t) => t.id).toSet(), containsAll(running));
      await tapKey(tester, 'techAutoSwitch');
      expect(c.read(researchAutopilotProvider).settings.enabled, isFalse);
      await tapKey(tester, 'goalRow');
      expect(find.text('Your goal: Fighters'), findsOneWidget);
      await tapKey(tester, 'goalRemove');
      expect(c.read(researchAutopilotProvider).settings.goal, ResearchGoal.recommended);
      expect(textsOf(tester, 'goalRow'), 'Set a goal');
    });

    testWidgets('a locked technology leads to what has to be done first, and back', (tester) async {
      final s = third();
      await open(tester, s);
      await tapKey(tester, 'searchButton');
      await tester.enterText(find.byKey(const ValueKey('searchField')), 'fighters');
      await tester.pumpAndSettle();
      await tapKey(tester, 'found-fighters');
      final to = ResearchTree.nextStep(s, 'h', 'fighters', ResearchPreference.balanced)!;
      expect(find.text('Go to ${to.name}'), findsOneWidget);
      await tapKey(tester, 'goTo');
      expect(find.byKey(const ValueKey('techSheet')), findsNothing);
      expect(find.byKey(ValueKey('tech-${to.id}')), findsOneWidget);
      await tapKey(tester, 'backTo');
      expect(find.text('V Modern'), findsOneWidget);
      expect(find.byKey(const ValueKey('tech-fighters')), findsOneWidget);
    });

    testWidgets('the search finds by the unit it brings', (tester) async {
      await open(tester, third());
      await tapKey(tester, 'searchButton');
      await tester.enterText(find.byKey(const ValueKey('searchField')), 'cannon');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('found-artillery')), findsOneWidget);
    });

    testWidgets('the back key closes a sheet before it closes the screen', (tester) async {
      await open(tester, third());
      await tapKey(tester, 'eraPicker');
      expect(find.byKey(const ValueKey('techSheet')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('techSheet')), findsNothing);
      expect(find.byType(TechTree3D), findsOneWidget);
    });
  });

  group('what was just finished', () {
    testWidgets('is named above and what it opened is marked new', (tester) async {
      final three = eraIds(3).where((t) => t != 'engineering').toList();
      final before = eraWorld(research: {'h': upToEra(2)});
      final first = three.first;
      final after = eraWorld(research: {'h': {...upToEra(2), first}});
      final c = await open(tester, after);
      c.read(researchNewsProvider.notifier).record(before, after, 'h');
      await tester.pumpAndSettle();
      expect(find.text('1 researched · ${tech(first).name} new'), findsOneWidget);
      final opened = tree.technologies.where((t) => t.era == 3 && t.requires.contains(first) && TechTree3D.statusOf(after, 'h', t) == TechStatus.available);
      for (final t in opened) {
        expect(textsOf(tester, 'tech-${t.id}'), contains('new'));
      }
    });

    testWidgets('the round report offers to choose the next research', (tester) async {
      var chosen = 0;
      final before = eraWorld(research: {'h': upToEra(2)});
      final after = eraWorld(research: {'h': {...upToEra(2), 'gunpowder'}});
      final report = RoundReport(8, 'h', RoundReport.researchNews(before, after, 'h'));
      Future<void> show({required VoidCallback? onResearch, required RoundReport r}) => tester.pumpWidget(MaterialApp(
            theme: HudStyle.theme(ThemeData()),
            home: Scaffold(body: RoundReportView(report: r, onLookAt: (_) {}, onClose: () {}, onResearch: onResearch)),
          ));
      await show(onResearch: () => chosen++, r: report);
      await tapKey(tester, 'chooseNextResearch');
      expect(chosen, 1);
      await show(onResearch: () {}, r: const RoundReport(8, 'h', []));
      expect(find.byKey(const ValueKey('chooseNextResearch')), findsNothing);
    });

    testWidgets('the stamp of a new era names what it brings and leads to it', (tester) async {
      var seen = 0, done = 0;
      final s = eraWorld(research: {'h': upToEra(3)});
      final brought = [for (final t in tree.technologies) if (t.era == 4 && TechTree3D.statusOf(s, 'h', t) == TechStatus.available) t];
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: EraStamp(moment: const EraMoment(4, 7, 'You are the first'), brought: brought, onSee: () => seen++, onDone: () => done++),
      ));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(brought.first.name), findsOneWidget);
      expect(find.text('and ${brought.length - 3} more'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('eraStampSee')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('eraStampSee')));
      expect(seen, 1);
      expect(done, 0);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('what the review found', () {
    for (final era in [1, 2]) {
      testWidgets('the recommended technology is in sight when the list opens (era $era, a short phone)', (tester) async {
        final s = eraWorld(research: {'h': upToEra(era - 1)});
        await open(tester, s, size: const Size(390, 768));
        final star = EraView.recommended(s, 'h')!;
        final button = tester.getRect(find.byKey(ValueKey('research-$star')));
        final list = tester.getRect(find.byKey(const ValueKey('researchList')));
        expect(button.top, greaterThanOrEqualTo(list.top), reason: star);
        expect(button.bottom, lessThanOrEqualTo(list.bottom), reason: star);
      });
    }

    for (final (name, size) in [('upright', portrait), ('sideways', const Size(844, 390))]) {
      testWidgets('the keyboard does not cover the search ($name)', (tester) async {
        await open(tester, third(), size: size);
        await tapKey(tester, 'searchButton');
        final keyboard = size.height * 0.4;
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const ValueKey('searchField')), 'fighters');
        await tester.pumpAndSettle();
        for (final key in ['searchField', 'found-fighters']) {
          await tester.ensureVisible(find.byKey(ValueKey(key)));
          await tester.pumpAndSettle();
          expect(tester.getRect(find.byKey(ValueKey(key))).bottom, lessThanOrEqualTo(size.height - keyboard), reason: key);
        }
        expect(tester.takeException(), isNull);
      });
    }

    for (final size in [const Size(915, 412), const Size(932, 430)]) {
      testWidgets('a wide phone held sideways has the list, not the desktop graph (${size.width.toInt()})', (tester) async {
        await open(tester, third(), size: size);
        expect(find.byKey(const ValueKey('researchList')), findsOneWidget);
        expect(find.byKey(const ValueKey('techSide')), findsOneWidget);
        expect(find.byType(InteractiveViewer), findsNothing);
      });
    }

    testWidgets('a sheet opened from a chip starts at its top', (tester) async {
      await open(tester, third(), size: const Size(844, 390));
      await tapCard(tester, 'engineering');
      final chip = find.descendant(of: find.byKey(const ValueKey('techSheet')), matching: find.byWidgetPredicate((w) => w.key.toString().contains('need-')));
      await tap(tester, chip.last);
      final sheet = tester.getRect(find.byKey(const ValueKey('techSheet')));
      expect(tester.getRect(find.byKey(const ValueKey('techName'))).top, greaterThanOrEqualTo(sheet.top));
      expect(tester.getRect(find.byKey(const ValueKey('sheetBack'))).top, greaterThanOrEqualTo(sheet.top));
    });

    testWidgets('turning the phone keeps the search and what was typed', (tester) async {
      await open(tester, third());
      await tapKey(tester, 'searchButton');
      await tester.enterText(find.byKey(const ValueKey('searchField')), 'cannon');
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(844, 390);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('found-artillery')), findsOneWidget);
    });

    test('with research running the way is still the planner\'s: what it names, plus what runs towards the goal', () {
      final base = eraWorld(research: {'h': {}});
      final uni = base.buildings.firstWhere((b) => b.ownerID == 'h' && b.type == BuildingType.university).id;
      var compared = 0;
      for (final running in eraIds(1).where((id) => tech(id).requires.isEmpty)) {
        final s = base.copyWith(research: {...base.research, 'h': base.researchOf('h').copyWith(active: {uni: ActiveResearch(running, 3)})});
        for (final target in eraIds(2)) {
          final needed = ResearchPlanner.neededFor(s, 'h', target, ResearchPreference.balanced);
          final way = ResearchTree.wayTo(s, 'h', target, ResearchPreference.balanced).map((t) => t.id).toSet();
          // Era II is closed, so whatever runs in era I counts towards opening it.
          expect(way, {...needed, running}, reason: '$running -> $target');
          compared++;
        }
      }
      expect(compared, greaterThan(10));
    });

    testWidgets('a low window shows the button of a new era without scrolling', (tester) async {
      final s = eraWorld(research: {'h': upToEra(3)});
      final brought = [for (final t in tree.technologies) if (t.era == 4 && TechTree3D.statusOf(s, 'h', t) == TechStatus.available) t];
      tester.view.physicalSize = const Size(667, 375);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: EraStamp(moment: const EraMoment(4, 7, 'You are the first'), brought: brought, onSee: () {}, onDone: () {}),
      ));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getRect(find.byKey(const ValueKey('eraStampSee'))).bottom, lessThanOrEqualTo(375));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  });

  // Under the view stand its margin and the bottom bar; with the keyboard up the system inset is no padding any more.
  for (final (name, size, inset) in [
    ('upright, home bar', portrait, 34.0),
    ('upright, three buttons', portrait, 48.0),
    ('sideways, home bar', const Size(844, 390), 21.0),
  ]) {
    testWidgets('the keyboard does not cover the search with the bottom bar and a system inset ($name)', (tester) async {
      HudNavHost.instance.attach(tester, bar: (_, _) => const SizedBox(height: HudBar.height), closePages: () {});
      addTearDown(() => HudNavHost.instance.detach(tester));
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.viewPadding = FakeViewPadding(bottom: inset);
      tester.view.padding = FakeViewPadding(bottom: inset);
      addTearDown(tester.view.reset);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(gameStateProvider.notifier).loadGameState(third());
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(theme: HudStyle.theme(ThemeData()), home: const HudPageFrame(child: TechTree3D())),
      ));
      await tester.pumpAndSettle();
      await tapKey(tester, 'searchButton');
      final keyboard = size.height * 0.4;
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      tester.view.padding = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('searchField')), 'fighters');
      await tester.pumpAndSettle();
      final sheet = tester.getRect(find.byKey(const ValueKey('techSheet')));
      expect(sheet.bottom, moreOrLessEquals(size.height - keyboard, epsilon: 2));
    });
  }

  for (final (name, size) in [('390', portrait), ('360', const Size(360, 740)), ('sideways', const Size(740, 360))]) {
    testWidgets('nothing overflows at text scale 1.3 in any window ($name)', (tester) async {
      final s = third();
      final c = await open(tester, s, size: size, scale: 1.3);
      c.read(researchAutopilotProvider).restore(const ResearchSettings(goal: ResearchGoal.tech, techId: 'fighters'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'list');
      for (final key in ['uniRow', 'eraPicker', 'searchButton', 'goalRow']) {
        await tapKey(tester, key);
        expect(tester.takeException(), isNull, reason: key);
        await tapKey(tester, 'techClose');
      }
      final star = EraView.recommended(s, 'h')!;
      await tapCard(tester, star);
      expect(tester.takeException(), isNull, reason: 'details');
      await tapKey(tester, 'uniPick');
      expect(tester.takeException(), isNull, reason: 'where');
      await tapKey(tester, 'techClose');
      final late = eraWorld(research: {'h': upToEra(5)});
      c.read(gameStateProvider.notifier).loadGameState(late);
      await tester.pumpAndSettle();
      await tapKey(tester, 'eraPicker');
      await tapKey(tester, 'eraTab-VI');
      expect(tester.takeException(), isNull, reason: 'large era');
    });
  }
}
