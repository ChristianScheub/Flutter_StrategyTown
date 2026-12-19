// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/mode_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/mode_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/repair_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/repair_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/round_digest.dart';
import 'package:flutter_city_frontend/ui3d/hud/autopilot_hub.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_digest_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui3d/era_world.dart';

/// The full mode without noise: the end of a round goes into the digest, rounds
/// that run on their own come as one digest, the player can look back, and the
/// number of rounds before the next question is a setting.
void main() {
  group('settings', () {
    test('ask every: default 5, saved only when it differs, junk falls back', () {
      expect(const FullSettings().askEvery, 5);
      expect(const FullSettings().toJson().containsKey('askEvery'), isFalse);
      final ten = const FullSettings().copyWith(askEvery: 10);
      expect(ten.toJson()['askEvery'], 10);
      expect(FullSettings.fromJson(ten.toJson()), ten);
      expect(FullSettings.fromJson({'askEvery': 7}).askEvery, 5, reason: 'only the offered choices');
      expect(FullSettings.fromJson({'askEvery': 'x'}).askEvery, 5);
      expect(HubSettings.fromJson(HubSettings.standard.withFull(ten).toJson()).full.askEvery, 10);
    });
  });

  group('what the end of a round brought', () {
    test('research finished and an era reached are news of the round', () {
      final before = eraWorld(research: {'h': upToEra(1)});
      final after = eraWorld(research: {'h': upToEra(2)});
      final news = RoundNews.between(before, after, 'h');
      expect(news.researchDone, isNotEmpty);
      expect(news.era, 'III');
      expect(news.isEmpty, isFalse);
      expect(RoundNews.between(after, after, 'h').isEmpty, isTrue);
    });

    test('the digest tells it: research, promotions, era', () {
      const news = RoundNews(researchDone: ['Fortification'], veterans: 2, elites: 1, era: 'III');
      final d = const RoundDigest(round: 7).withNews(news);
      final lines = {for (final (a, w) in d.lines()) a: w};
      expect(lines['Research'], 'finished Fortification');
      expect(lines['Promotions'], '2 to Veteran, 1 to Elite');
      expect(lines['Era'], 'Reached era III');
      expect(d.isEmpty, isFalse);
    });
  });

  group('rounds that run on their own', () {
    test('they add up: sums, the research of all, the cities from first to last', () {
      final a = const RoundDigest(round: 92, trained: {'Archer': 9}, moved: 100, citiesBefore: 3, citiesAfter: 3, resources: {ResourceType.wood: -100})
          .withNews(const RoundNews(researchDone: ['Fortification'], veterans: 2));
      final b = const RoundDigest(round: 93, trained: {'Archer': 1, 'Farmer': 1}, moved: 40, citiesBefore: 3, citiesAfter: 4, resources: {ResourceType.wood: -50})
          .withNews(const RoundNews(researchDone: ['Forestry'], veterans: 1, era: 'III'));
      final all = RoundDigest.combine([a, b]);
      expect(all.title, 'Rounds 92–93');
      expect(all.rounds, 2);
      expect(all.trained, {'Archer': 10, 'Farmer': 1});
      expect(all.moved, 140);
      expect(all.citiesBefore, 3);
      expect(all.citiesAfter, 4);
      expect(all.resources[ResourceType.wood], -150);
      expect(all.news.researchDone, ['Fortification', 'Forestry']);
      expect(all.news.veterans, 3);
      expect(all.news.era, 'III');
      expect(RoundDigest.combine([a]), same(a));
      expect(a.title, 'Round 92');
    });

    ModeRunner build(GameState Function() read, HubSettings hub0, List<String> log, {int Function()? bump}) {
      var hub = hub0;
      return ModeRunner(
        read: read,
        settings: () => hub,
        setSettings: (h) => hub = h,
        playSide: (id, full) => true,
        releaseSide: (id) {},
        endTurn: () async => log.add('end'),
        schedule: (f) => f(),
      );
    }

    test('"Run N rounds" shows one digest after N rounds, with the rounds in the history', () {
      var state = eraWorld(turn: 10);
      final log = <String>[];
      final r = build(() => state, HubSettings.standard.withMode(ControlMode.full), log);
      r.startRound();
      expect(r.pending, isNotNull);
      expect(r.running, isFalse);
      r.confirm(runRounds: 3);
      expect(r.running, isTrue);
      expect(r.pending, isNull);
      for (var i = 0; i < 2; i++) {
        state = state.copyWith(turn: state.turn + 1);
        r.startRound();
        expect(r.pending, isNull, reason: 'no digest while the rounds run');
      }
      state = state.copyWith(turn: state.turn + 1);
      r.startRound();
      expect(r.running, isFalse);
      expect(r.pending, isNotNull);
      expect(r.pending!.title, 'Rounds 11–13', reason: 'the three rounds that ran, added up');
      expect(r.pending!.rounds, 3);
      expect(r.history.map((d) => d.round), [10, 11, 12, 13]);
    });

    test('pause: the next round shows its digest', () {
      var state = eraWorld(turn: 20);
      final r = build(() => state, HubSettings.standard.withMode(ControlMode.full), []);
      r.startRound();
      r.confirm(runRounds: 10);
      expect(r.skipLeft, 9);
      r.stopAfterRound();
      expect(r.skipLeft, 0);
      state = state.copyWith(turn: state.turn + 1);
      r.startRound();
      expect(r.pending, isNotNull);
    });

    test('the news of the round end come into the next digest and are not lost', () {
      var state = eraWorld(turn: 30, research: {'h': upToEra(1)});
      final r = build(() => state, HubSettings.standard.withMode(ControlMode.full), []);
      r.startRound();
      r.confirm();
      final before = state;
      state = eraWorld(turn: 31, research: {'h': upToEra(2)});
      r.observe(before, state);
      r.startRound();
      final lines = {for (final (a, w) in r.pending!.lines()) a: w};
      expect(lines['Era'], 'Reached era III');
      expect(lines['Research'], contains('finished'));
    });

    test('rounds that run on their own wait a moment between each, a take-over stops them', () async {
      var state = eraWorld(turn: 40);
      var hub = HubSettings.standard.withMode(ControlMode.full);
      final log = <String>[];
      final r = ModeRunner(
        read: () => state,
        settings: () => hub,
        setSettings: (h) => hub = h,
        playSide: (id, full) => true,
        releaseSide: (id) {},
        endTurn: () async => log.add('end'),
        schedule: (f) => f(),
        pace: const Duration(milliseconds: 30),
      );
      r.startRound();
      r.confirm(runRounds: 3);
      expect(log, ['end'], reason: 'the confirmed round ends at once');
      state = state.copyWith(turn: state.turn + 1);
      r.startRound();
      expect(log, ['end'], reason: 'the next round waits');
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(log, ['end', 'end']);
      // A take-over during the pause: the round does not end by itself.
      state = state.copyWith(turn: state.turn + 1);
      r.startRound();
      r.takeOver(ControlMode.manual);
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(log, ['end', 'end']);
    });

    test('quiet only in the full mode', () {
      final manual = build(() => eraWorld(), HubSettings.standard, []);
      final full = build(() => eraWorld(), HubSettings.standard.withMode(ControlMode.full), []);
      expect(manual.quiet, isFalse);
      expect(full.quiet, isTrue);
    });
  });

  group('the windows', () {
    Future<ProviderContainer> open(WidgetTester tester, Widget home, {HubSettings? hub, GameState? state}) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(600, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(gameStateProvider.notifier).loadGameState(state ?? eraWorld());
      if (hub != null) container.read(autopilotHubProvider).update(hub);
      await tester.pumpWidget(UncontrolledProviderScope(container: container, child: MaterialApp(home: home)));
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets('the digest sheet: a summed title, the choice of rounds, the history', (tester) async {
      final hub = HubSettings.standard.withMode(ControlMode.full).withFull(const FullSettings(askEvery: 10));
      final c = ProviderContainer();
      addTearDown(c.dispose);
      var h = hub;
      final runner = ModeRunner(
        read: () => eraWorld(),
        settings: () => h,
        setSettings: (x) => h = x,
        playSide: (id, full) => true,
        releaseSide: (id) {},
        endTurn: () async {},
        schedule: (f) => f(),
      );
      runner.history.addAll([const RoundDigest(round: 1, trained: {'Farmer': 1}), const RoundDigest(round: 2, moved: 5)]);
      runner.pending = RoundDigest.combine(
          [const RoundDigest(round: 5, trained: {'Archer': 2}), const RoundDigest(round: 6, trained: {'Archer': 3})]);
      tester.view.physicalSize = const Size(600, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [modeRunnerProvider.overrideWith((ref) => runner)],
        child: const MaterialApp(home: RoundDigestSheet()),
      ));
      await tester.pump();
      expect(find.text('Rounds 5–6 · what was done'), findsOneWidget);
      expect(find.byKey(const ValueKey('digestSummed')), findsOneWidget);
      expect(find.text('5 × Archer'), findsOneWidget);
      expect(find.text('Run 10 rounds'), findsOneWidget, reason: 'the setting, not a fixed 5');
      await tester.tap(find.byKey(const ValueKey('digestHistory')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('roundHistory')), findsOneWidget);
      expect(find.byKey(const ValueKey('history-2')), findsOneWidget);
      expect(find.byKey(const ValueKey('history-1')), findsOneWidget);
      // Newest first.
      expect(tester.getTopLeft(find.byKey(const ValueKey('history-2'))).dy, lessThan(tester.getTopLeft(find.byKey(const ValueKey('history-1'))).dy));
    });

    testWidgets('the strip while rounds run: how many are left, and a pause', (tester) async {
      var h = HubSettings.standard.withMode(ControlMode.full);
      final runner = ModeRunner(
        read: () => eraWorld(),
        settings: () => h,
        setSettings: (x) => h = x,
        playSide: (id, full) => true,
        releaseSide: (id) {},
        endTurn: () async {},
        schedule: (f) => f(),
      )..skipLeft = 4;
      await tester.pumpWidget(ProviderScope(
        overrides: [modeRunnerProvider.overrideWith((ref) => runner)],
        child: const MaterialApp(home: Scaffold(body: Center(child: AutoplayStrip()))),
      ));
      await tester.pump();
      expect(find.text('Playing for you · 4 more rounds'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('autoplayPause')));
      await tester.pump();
      expect(runner.skipLeft, 0);
      expect(find.byKey(const ValueKey('autoplayStrip')), findsNothing, reason: 'nothing runs any more');
    });

    testWidgets('the autopilot window: a card with the three modes at the first opening, once', (tester) async {
      await open(tester, const AutopilotHub());
      expect(find.byKey(const ValueKey('hubHint')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('hubHintOk')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('hubHint')), findsNothing);
      // Opened again: it was understood.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(UncontrolledProviderScope(
        container: ProviderContainer(),
        child: const MaterialApp(home: AutopilotHub()),
      ));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('hubHint')), findsNothing);
    });

    testWidgets('Selective to Manual asks first when an area is on (Cancel keeps Selective), not when none is', (tester) async {
      SharedPreferences.setMockInitialValues({'setting_coach_autopilot': true});
      final c = await open(tester, const AutopilotHub(), hub: HubSettings.standard.withMode(ControlMode.selective));
      // No area on: nothing to lose, the mode changes at once.
      await tester.tap(find.byKey(const ValueKey('hubMode-manual')));
      await tester.pumpAndSettle();
      expect(c.read(autopilotHubProvider).settings.mode, ControlMode.manual);
      // Back to Selective with the repair area on.
      await tester.tap(find.byKey(const ValueKey('hubMode-selective')));
      await tester.pumpAndSettle();
      c.read(repairAutopilotProvider).update(const RepairSettings(enabled: true));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('hubMode-manual')));
      await tester.pumpAndSettle();
      expect(find.text('Stop all areas?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(c.read(autopilotHubProvider).settings.mode, ControlMode.selective);
      await tester.tap(find.byKey(const ValueKey('hubMode-manual')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('hubConfirmYes')));
      await tester.pumpAndSettle();
      expect(c.read(autopilotHubProvider).settings.mode, ControlMode.manual);
    });

    testWidgets('the full panel offers the rounds to ask after, and saves the choice', (tester) async {
      SharedPreferences.setMockInitialValues({'setting_coach_autopilot': true});
      final c = await open(tester, const AutopilotHub(), hub: HubSettings.standard.withMode(ControlMode.full));
      await tester.scrollUntilVisible(find.byKey(const ValueKey('fullAsk-10')), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byKey(const ValueKey('fullAsk-10')));
      await tester.pumpAndSettle();
      expect(c.read(autopilotHubProvider).settings.full.askEvery, 10);
    });
  });
}
