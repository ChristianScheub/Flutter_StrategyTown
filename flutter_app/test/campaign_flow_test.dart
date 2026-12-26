// The screens of the campaign: the pages of the chapters, the road of missions and the briefing.

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/start/campaign_screen.dart';
import 'package:flutter_city_frontend/screens/start/mission_map.dart';
import 'package:flutter_city_frontend/screens/start/mission_road_screen.dart';
import 'package:flutter_city_frontend/screens/start/removed_mission_dialog.dart';
import 'package:flutter_city_frontend/services/settings_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the campaign screen popped with.
Scenario? started;

Future<void> open(WidgetTester tester,
    {Map<String, Object> saved = const {}, Size size = const Size(390, 844), double scale = 1, bool still = false}) async {
  SharedPreferences.setMockInitialValues(saved);
  started = null;
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppTexts.delegates,
      supportedLocales: AppTexts.locales,
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: still), child: child!),
      home: Builder(
          builder: (context) => Scaffold(
              body: TextButton(
                  onPressed: () async =>
                      started = await Navigator.of(context).push<Scenario>(MaterialPageRoute(builder: (_) => const CampaignScreen())),
                  child: const Text('menu'))))));
  await tester.tap(find.text('menu'));
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
}

/// The system's Back.
Future<void> back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

/// The scroll mark in [area] shows, and lies wholly below what scrolls.
void expectStripBelowText(WidgetTester tester, Finder area) {
  final mark = find.descendant(of: area, matching: find.byKey(const ValueKey('scrollHint')));
  expect(mark, findsOneWidget);
  final text = find.descendant(of: area, matching: find.byType(SingleChildScrollView));
  expect(tester.getRect(mark).top, greaterThanOrEqualTo(tester.getRect(text).bottom));
}

Finder chapter(String id) => find.byKey(ValueKey('chapter-$id'));

void main() {
  setUpAll(Campaign.install);

  testWidgets('it opens on the first chapter, with the list peeking and no card of the list', (tester) async {
    await open(tester);
    expect(chapter('foundations'), findsOneWidget);
    expect(find.text('1 of ${Campaign.chapters.length}'), findsOneWidget);
    expect(find.byKey(const ValueKey('list-foundations')), findsNothing);
    expect(find.text('All chapters'), findsOneWidget);
    expect(find.text('2 · Alexander'), findsOneWidget);
    expect(find.textContaining('Open', findRichText: true), findsWidgets);
    expect(find.text('Last played'), findsNothing);
    // At least 24 of the neighbours show.
    expect(390 - tester.getRect(chapter('foundations')).right, greaterThanOrEqualTo(24));
    for (final key in ['previous', 'next', 'chapter-counter', 'back', 'open-foundations']) {
      expect(tester.getSize(find.byKey(ValueKey(key))).height, greaterThanOrEqualTo(48), reason: key);
    }
    for (final label in ['Previous chapter', 'Next chapter']) {
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }
  });

  testWidgets('it opens on the chapter opened last, and the list marks it', (tester) async {
    await open(tester, saved: {'setting_campaign_chapter': 'caesar', 'setting_campaign_stars': '{"foundations_01":2}'});
    expect(chapter('caesar'), findsOneWidget);
    expect(find.text('Last played'), findsOneWidget);
    await tap(tester, 'chapter-counter');
    expect(find.text('All chapters'), findsOneWidget);
    expect(find.byKey(const ValueKey('list-caesar')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('list-caesar')), matching: find.text('Last played')), findsOneWidget);
    expect(find.textContaining('In progress', findRichText: true), findsOneWidget);
    expect(find.text('2 of 30 stars'), findsOneWidget);
    // The list has the arrow forward only.
    expect(find.byKey(const ValueKey('chapter-counter')), findsNothing);
    expect(find.byKey(const ValueKey('previous')), findsNothing);
    await tap(tester, 'next');
    expect(chapter('foundations'), findsOneWidget);
  });

  testWidgets('a row of the list jumps to its card; Back returns to the list, then leaves', (tester) async {
    await open(tester);
    await tap(tester, 'previous');
    await tap(tester, 'list-caesar');
    expect(chapter('caesar'), findsOneWidget);
    await back(tester);
    expect(find.byKey(const ValueKey('list-caesar')), findsOneWidget);
    await back(tester);
    expect(find.text('menu'), findsOneWidget);
  });

  testWidgets('Back from a card the player did not reach from the list leaves the campaign', (tester) async {
    await open(tester);
    await tap(tester, 'next');
    await tap(tester, 'back');
    expect(find.text('menu'), findsOneWidget);
  });

  testWidgets('a swipe turns the page, a drag up scrolls the card and does not', (tester) async {
    await open(tester, size: const Size(800, 330), scale: 2);
    final card = tester.getCenter(chapter('foundations'));
    await tester.dragFrom(card, const Offset(0, -60));
    await tester.pumpAndSettle();
    expect(chapter('foundations'), findsOneWidget);
    expect(find.text('All chapters · 1 of ${Campaign.chapters.length}'), findsOneWidget);
    await tester.flingFrom(card, const Offset(-400, 0), 1500);
    await tester.pumpAndSettle();
    expect(chapter('alexander'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a swipe towards the list that is taken back does not count as coming from it', (tester) async {
    await open(tester);
    final swipe = await tester.startGesture(tester.getCenter(chapter('foundations')));
    for (var i = 0; i < 12; i++) {
      await swipe.moveBy(const Offset(25, 0));
      await tester.pump();
    }
    expect(find.text('All chapters'), findsWidgets);
    for (var i = 0; i < 12; i++) {
      await swipe.moveBy(const Offset(-25, 0));
      await tester.pump();
    }
    await swipe.up();
    await tester.pumpAndSettle();
    expect(chapter('foundations'), findsOneWidget);
    await back(tester);
    expect(find.text('menu'), findsOneWidget);
  });

  testWidgets('Back during the glide from the list to a card goes back to the list', (tester) async {
    await open(tester);
    await tap(tester, 'chapter-counter');
    await tester.tap(find.byKey(const ValueKey('list-caesar')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('menu'), findsNothing);
    expect(find.byKey(const ValueKey('list-caesar')), findsOneWidget);
  });

  testWidgets('choosing a mission does not build its row anew', (tester) async {
    await open(tester);
    await tap(tester, 'open-foundations');
    final row = find.byKey(const ValueKey('mission-foundations_03'));
    final before = tester.element(row);
    await tap(tester, 'mission-foundations_03');
    expect(tester.element(row), same(before));
  });

  testWidgets('with reduced motion the list opened from a running game appears at once', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
            localizationsDelegates: AppTexts.delegates,
            supportedLocales: AppTexts.locales,
            builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
            home: Consumer(
                builder: (context, ref, _) =>
                    TextButton(onPressed: () => RemovedMissionDialog.showInGame(context, ref), child: const Text('load'))))));
    await tester.tap(find.text('load'));
    await tester.pumpAndSettle();
    await tap(tester, 'removedMissionBack');
    expect(ModalRoute.of(tester.element(find.byType(CampaignScreen)))!.transitionDuration, Duration.zero);
  });

  testWidgets('with reduced motion a swipe and an arrow turn the page at once', (tester) async {
    await open(tester, still: true);
    await tester.tap(find.byKey(const ValueKey('next')));
    await tester.pump();
    expect(chapter('alexander'), findsOneWidget);
    await tester.fling(chapter('alexander'), const Offset(300, 0), 1500);
    await tester.pump();
    expect(chapter('foundations'), findsOneWidget);
  });

  testWidgets('the road stands at the first mission without a star and marks it with a word', (tester) async {
    final won = [for (var i = 1; i <= 7; i++) '"foundations_0$i":2'].join(',');
    await open(tester, saved: {'setting_campaign_stars': '{$won}'});
    await tap(tester, 'open-foundations');
    expect(await SettingsService.loadCampaignChapter(), 'foundations');
    final next = find.byKey(const ValueKey('mission-foundations_08'));
    expect(next.hitTestable(), findsOneWidget);
    expect(find.descendant(of: next, matching: find.textContaining('Next', findRichText: true)), findsOneWidget);
    expect(find.text('8 · Across the Water'), findsOneWidget);
    expect(tester.getSize(next).height, greaterThanOrEqualTo(48));
    expect(find.bySemanticsLabel(RegExp('^Mission 8: Across the Water, Next')), findsOneWidget);
    await back(tester);
    expect(chapter('foundations'), findsOneWidget);
  });

  testWidgets('a road with every star has no next mission and stands at its end', (tester) async {
    final won = [for (final m in Campaign.chapters.first.missions) '"${m.id}":1'].join(',');
    await open(tester, saved: {'setting_campaign_stars': '{$won}'});
    await tap(tester, 'open-foundations');
    expect(find.byKey(const ValueKey('mission-foundations_10')).hitTestable(), findsOneWidget);
    expect(find.textContaining('Next', findRichText: true), findsNothing);
    expect(find.text('10 · The Rival'), findsOneWidget);
  });

  testWidgets('the briefing of a chosen mission says how to win and starts it', (tester) async {
    await open(tester);
    await tap(tester, 'open-foundations');
    await tap(tester, 'mission-foundations_02');
    await tap(tester, 'briefing');
    expect(find.text('How to win'), findsOneWidget);
    expect(find.text('Grow the city to level 3'), findsOneWidget);
    expect(find.text('You lose if:'), findsOneWidget);
    expect(find.text('Round 80 ends without a win'), findsOneWidget);
    expect(find.text('Bonus stars'), findsOneWidget);
    expect(find.byKey(const ValueKey('mission-map')), findsOneWidget);
    expect(tester.getTopLeft(find.text('How to win')).dy, lessThan(tester.getTopLeft(find.byType(MissionMap)).dy));
    // Back is one level: the road, then the card.
    await back(tester);
    expect(find.byKey(const ValueKey('briefing')), findsOneWidget);
    await tap(tester, 'briefing');
    await tap(tester, 'mission-start');
    expect(started?.id, 'foundations_02');
  });

  testWidgets('a great battle is marked, lists its goals by act and when armies flee', (tester) async {
    await open(tester, saved: {'setting_campaign_chapter': 'caesar'}, size: const Size(844, 390));
    await tap(tester, 'open-caesar');
    await tester.ensureVisible(find.byKey(const ValueKey('mission-caesar_05')));
    await tap(tester, 'mission-caesar_05');
    expect(find.descendant(of: find.byKey(const ValueKey('mission-caesar_05')), matching: find.textContaining('Great battle', findRichText: true)), findsOneWidget);
    await tap(tester, 'briefing');
    for (final line in [
      'Act 1 · Deploy', 'Close the inner ring', 'Act 2 · Battle', 'Beat the relief army', 'Act 3 · Decision', 'Take Alesia',
      'The enemy flees if its general falls', 'It also flees below 31 units', 'Your ring town falls', 'Round 90 ends without a win',
    ]) {
      expect(find.text(line), findsOneWidget, reason: line);
    }
  });

  for (final size in const [Size(844, 390), Size(800, 330)]) {
    testWidgets('sideways the briefing has two columns that scroll on their own, ${size.width.toInt()}', (tester) async {
      await open(tester, saved: {'setting_campaign_chapter': 'caesar'}, size: size, scale: 1.3);
      await tap(tester, 'open-caesar');
      await tester.ensureVisible(find.byKey(const ValueKey('mission-caesar_05')));
      await tap(tester, 'mission-caesar_05');
      await tap(tester, 'briefing');
      final goals = find.byKey(const ValueKey('briefing-goals')), more = find.byKey(const ValueKey('briefing-more'));
      expect(find.descendant(of: goals, matching: find.text('How to win')), findsOneWidget);
      expect(find.descendant(of: goals, matching: find.text('You lose if:')), findsOneWidget);
      for (final inRight in [find.byType(MissionMap), find.text('Bonus stars')]) {
        expect(find.descendant(of: more, matching: inRight), findsOneWidget);
      }
      expect(tester.getRect(goals).right, lessThanOrEqualTo(tester.getRect(more).left));
      final button = tester.getRect(find.byKey(const ValueKey('mission-start')));
      for (final column in [goals, more]) {
        expectStripBelowText(tester, column);
        await tester.drag(column, const Offset(0, -1000));
        await tester.pumpAndSettle();
      }
      expect(tester.getRect(find.byKey(const ValueKey('mission-start'))), button);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the scroll mark lies below the text of the card, the road and the briefing', (tester) async {
    await open(tester, saved: {'setting_campaign_chapter': 'caesar'}, size: const Size(360, 640), scale: 2);
    expectStripBelowText(tester, chapter('caesar'));
    await tap(tester, 'open-caesar');
    expectStripBelowText(tester, find.byType(MissionRoadScreen));
    await tap(tester, 'briefing');
    expectStripBelowText(tester, find.byKey(const ValueKey('briefing-page')));
  });

  test('the map of a mission under fog of war shows nothing of the enemy', () {
    // The great battle of the chapter, as if it lay under fog.
    final m = Campaign.byId('caesar_05')!;
    final s = m.start as PlacedStart;
    final fogged = missionMapPlaces(Scenario(
      id: m.id,
      title: m.title,
      group: m.group,
      objectives: m.objectives,
      wars: m.wars,
      alliances: m.alliances,
      start: PlacedStart(mapId: s.mapId, rows: s.rows, sides: s.sides, ruins: s.ruins, fogOfWar: true),
    ));
    expect(fogged, isNotEmpty);
    expect(fogged.where((p) => p.side == MapSide.enemy), isEmpty);
    expect(missionMapPlaces(Campaign.byId('caesar_05')!).map((p) => p.side).toSet(), MapSide.values.toSet());
  });
}
