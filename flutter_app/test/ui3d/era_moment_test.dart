// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_help.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_moment.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';

void main() {
  group('the moment of a new era', () {
    test('says how the player stands to the rivals it may see', () {
      // 'h' reaches era IV (all of II and 8 of III with the key technology).
      final three = eraIds(3).where((t) => t != 'engineering').toList();
      final h = {...upToEra(2), ...three.take((eraIds(3).length * 0.6).ceil() - 1), 'engineering'};
      var s = eraWorld(research: {'h': h, 'a': upToEra(3), 'b': upToEra(1), 'c': upToEra(2)});
      expect(EraRules.eraOf(s, 'h'), 4);
      final level = EraMoment.of(s, 'h', 4);
      expect(level.roman, 'IV');
      expect(level.name, 'Industrialisation');
      expect(level.standing, 'Rival 1 is level');
      // Nobody level: the player is first.
      s = eraWorld(research: {'h': h});
      expect(EraMoment.of(s, 'h', 4).standing, 'You are the first');
      // Somebody ahead of the new era.
      s = eraWorld(research: {'h': h, 'a': {for (final t in TechTree.standard.technologies) if (t.implemented) t.id}});
      expect(EraMoment.of(s, 'h', 4).standing, 'Rival 1 is ahead of you');
    });

    test('with fog of war only rivals that are seen count', () {
      final s = eraWorld(research: {'a': upToEra(4)}, fog: true);
      expect(EraMoment.of(s, 'h', 3).standing, 'Nobody else is in sight');
    });

    testWidgets('the stamp shows the numeral and the name and leaves on a tap', (tester) async {
      var done = 0;
      await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: EraStamp(moment: const EraMoment(3, 80, 'Rival 1 is level'), onDone: () => done++),
      ));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('NEW ERA REACHED'), findsOneWidget);
      expect(find.text('Gunpowder Age'), findsOneWidget);
      expect(find.text('Round 80 · Rival 1 is level'), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('eraStampNumeral')), matching: find.text('III')), findsOneWidget);
      expect(find.text('Tap to skip'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('eraStamp')));
      expect(done, 1);
      // Left alone it leaves by itself.
      await tester.pump(const Duration(seconds: 6));
      expect(done, 2);
    });

    testWidgets('with reduced motion the numeral just appears', (tester) async {
      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(home: EraStamp(moment: const EraMoment(2, 40, 'You are the first'), onDone: () {})),
      ));
      // No tick of the clock: everything is already there at full size.
      final opacity = tester.widget<Opacity>(find.ancestor(of: find.byKey(const ValueKey('eraStampNumeral')), matching: find.byType(Opacity)).first);
      expect(opacity.opacity, 1);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('the banner has a link to the round report and closes itself', (tester) async {
      var report = 0, closed = 0;
      await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: Scaffold(
            body: EraBanner(
                moment: const EraMoment(4, 88, 'Rival 1 is level'), onClose: () => closed++, onReport: () => report++)),
      ));
      expect(find.text('Industrialisation reached'), findsOneWidget);
      final link = find.byKey(const ValueKey('eraBannerReport'));
      expect(tester.getSize(link).height, greaterThanOrEqualTo(HudStyle.touch));
      await tester.tap(link);
      expect(report, 1);
      await tester.pump(const Duration(seconds: 8));
      expect(closed, 1);
    });

    testWidgets('without a report there is no link', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: EraBanner(moment: const EraMoment(4, 88, 'x'), onClose: () {})),
      ));
      expect(find.byKey(const ValueKey('eraBannerReport')), findsNothing);
      await tester.pump(const Duration(seconds: 8));
    });
  });

  group('the round report', () {
    test('tells the era reached, research finished with catch-up, and technologies that changed hands', () {
      final three = eraIds(3).where((t) => t != 'engineering').toList();
      final before = eraWorld(research: {'h': {...upToEra(2), ...three.take((eraIds(3).length * 0.6).ceil() - 1)}, 'c': upToEra(3)});
      var after = ResearchRules.grant(before.copyWith(turn: before.turn + 1), 'h', 'engineering');
      // The ally 'c' knew engineering: the research was shortened.
      final entries = RoundReport.researchNews(before, after, 'h');
      final text = entries.map((e) => e.text).toList();
      expect(text, contains('Era reached: IV Industrialisation'));
      expect(text.any((t) => t.startsWith('Research done: Engineering') && t.contains('caught up: a rival knew it')), isTrue, reason: '$text');
      expect(entries.every((e) => e.section == ReportSection.done), isTrue);
      // A technology that came in a deal: "technology traded", not "research done".
      final got = eraIds(3).first;
      var traded = ResearchRules.grant(before.copyWith(turn: before.turn + 1), 'h', got);
      traded = traded.copyWith(
          diplomacy: traded.diplomacy.copyWith(techTransfers: [TechTransfer(before.turn, 'c', 'h', got)]));
      final t2 = RoundReport.researchNews(before, traded, 'h').map((e) => e.text).toList();
      final name = TechTree.standard.byId(got)!.name;
      expect(t2, ['Technology traded: $name from Rival 3']);
      // One the player gave.
      var gave = before.copyWith(turn: before.turn + 1);
      gave = gave.copyWith(diplomacy: gave.diplomacy.copyWith(techTransfers: [TechTransfer(before.turn, 'h', 'a', got)]));
      expect(RoundReport.researchNews(before, gave, 'h').map((e) => e.text), ['Technology traded: $name to Rival 1']);
      // Nothing happened: nothing is told.
      expect(RoundReport.researchNews(before, before.copyWith(turn: before.turn + 1), 'h'), isEmpty);
    });

    test('a research finished without a rival that knew it has no catch-up note', () {
      final before = eraWorld(research: {'h': upToEra(1), 'a': upToEra(1), 'b': upToEra(1), 'c': upToEra(1)});
      final id = eraIds(2).first;
      final after = ResearchRules.grant(before.copyWith(turn: before.turn + 1), 'h', id);
      final text = RoundReport.researchNews(before, after, 'h').map((e) => e.text).single;
      expect(text, 'Research done: ${TechTree.standard.byId(id)!.name}');
    });
  });

  testWidgets('the first hint stays until Understood', (tester) async {
    var done = 0;
    await tester.pumpWidget(MaterialApp(
      theme: HudStyle.theme(ThemeData()),
      home: Scaffold(body: EraCoach(era: 3, onUnderstood: () => done++)),
    ));
    await tester.pump(const Duration(seconds: 60));
    expect(find.byKey(const ValueKey('eraCoach')), findsOneWidget);
    expect(find.textContaining('Your era: Gunpowder Age (III). Your research runs next to it.'), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('eraCoachDone'))).height, greaterThanOrEqualTo(HudStyle.touch));
    await tester.tap(find.byKey(const ValueKey('eraCoachDone')));
    expect(done, 1);
  });
}
