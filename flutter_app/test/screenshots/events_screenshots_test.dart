// Pictures of the random events for the pull request: runs only with
// --dart-define=SCREENSHOTS=true (see docs/pr-screenshots/README.md).
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/screens/start/new_game_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/stats_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'events_scenario.dart';
import 'scenario.dart';
import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

void main() {
  late GameState base;
  late List<Building> mine;

  setUpAll(() async {
    await loadFonts();
    GameRng.seed(5);
    final played = withHuman(playedGame(rounds: 70), me);
    mine = played.buildings.where((b) => b.type == BuildingType.cityCenter && b.ownerID == me).toList()
      ..sort((a, b) => b.level.compareTo(a.level));
    // The buildings the remedies need (a library for finds, housing, a market), and events on.
    base = withBuildings(played, mine.first.position, [BuildingType.library, BuildingType.housing, BuildingType.market])
        .copyWith(eventFrequency: EventFrequency.wild);
  });

  void shotTest(String name, Future<void> Function(WidgetTester tester) body) {
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      final onError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (!details.exceptionAsString().contains('overflowed')) onError?.call(details);
      };
      try {
        await body(tester);
      } finally {
        FlutterError.onError = onError;
        debugDefaultTargetPlatformOverride = null;
      }
    }, skip: !enabled);
  }

  ThemeData theme() {
    final t = AppTheme.lightTheme;
    const emoji = ['NotoColorEmoji', 'DejaVuSans'];
    return t.copyWith(
      textTheme: t.textTheme.apply(fontFamilyFallback: emoji),
      primaryTextTheme: t.primaryTextTheme.apply(fontFamilyFallback: emoji),
    );
  }

  Future<ProviderContainer> open(WidgetTester tester, GameState state,
      {required bool map3d, Size size = desktop, double zoom = 0.5, Position? at}) async {
    SharedPreferences.setMockInitialValues({'setting_3d_map': map3d});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(state);
    useSize(tester, size);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: shootable(MaterialApp(theme: theme(), home: const GameScreen(), debugShowCheckedModeBanner: false)),
    ));
    await settle(tester, frames: 6);
    final controller = c.read(gameMapControllerProvider)!;
    controller.setZoom?.call(zoom);
    controller.jumpToPosition?.call(at ?? state.cameraPosition);
    await settle(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
    });
    return c;
  }

  /// The game with [events] switched on, in round [turn].
  GameState inRound(int turn, {GameState? from}) => (from ?? base).copyWith(turn: turn);

  group('weather report', () {
    for (final (label, size) in [('desktop', desktop), ('phone', phone)]) {
      shotTest('drought and more coming ($label)', (tester) async {
        final t = roundWhere(base, (f) =>
            f.length >= 2 &&
            f.any((x) => x.kind == EventKind.drought && x.certain && x.happens && !x.mild) &&
            f.any((x) => x.kind != EventKind.drought && !x.calledOff));
        final c = await open(tester, inRound(t), map3d: true, size: size, zoom: 0.4, at: mine.first.position);
        // The decision window asks first on its own; the report is looked at after "Decide later".
        if (find.byKey(const ValueKey('droughtDecision')).evaluate().isNotEmpty) {
          await tester.tap(find.text('Decide later'));
          await settle(tester, frames: 4);
        }
        await tester.tap(find.byKey(const ValueKey('roundReportChip')));
        await settle(tester, frames: 6);
        expect(find.textContaining('WEATHER'), findsOneWidget);
        expect(find.textContaining('Drought'), findsWidgets);
        await shoot(tester, '01-weather-report-$label');
        expect(c.read(gameStateProvider).eventFrequency, EventFrequency.wild);
      });
    }

    shotTest('the decision window for a drought', (tester) async {
      final t = roundWhere(base, (f) => f.any((x) => x.kind == EventKind.drought && x.certain && x.happens && !x.mild));
      final c = await open(tester, inRound(t - 1), map3d: true, zoom: 0.4, at: mine.first.position);
      // A state that changes (the round comes) asks for the decision.
      c.read(gameStateProvider.notifier).loadGameState(inRound(t));
      await settle(tester, frames: 8);
      expect(find.byKey(const ValueKey('droughtDecision')), findsOneWidget);
      await shoot(tester, '02-drought-decision-window');
    });
  });

  group('history in the statistics', () {
    shotTest('events tab', (tester) async {
      // A history: events forced one after the other, as rounds go.
      var s = base;
      for (final (turn, kind) in [
        (61, EventKind.drought),
        (68, EventKind.richHarvest),
        (79, EventKind.plague),
        (88, EventKind.find),
      ]) {
        s = EventRules.forceStart(s.copyWith(turn: turn), kind);
        s = EventRules.endOfRound(s.copyWith(turn: turn + 7));
      }
      final t = roundWhere(s, (f) => f.isNotEmpty, from: 100);
      s = s.copyWith(turn: t);
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(gameStateProvider.notifier).loadGameState(s);
      useSize(tester, desktop);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: shootable(MaterialApp(
          theme: HudStyle.theme(ThemeData.dark()),
          home: const Stats3D(initialTab: StatsTab.events),
          debugShowCheckedModeBanner: false,
        )),
      ));
      await settle(tester, frames: 6);
      expect(find.text('SO FAR'), findsOneWidget);
      await shoot(tester, '03-event-history-statistics');
    });
  });

  group('new game option', () {
    for (final (name, size) in [('desktop', desktop), ('phone', phone)]) {
      shotTest('random events on Normal ($name)', (tester) async {
        SharedPreferences.setMockInitialValues({});
        useSize(tester, size);
        await tester.pumpWidget(shootable(MaterialApp(
          theme: theme(),
          home: const NewGameScreen(initial: GameSetup(levels: ['medium', 'medium'])),
          debugShowCheckedModeBanner: false,
        )));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const ValueKey('events-Normal')));
        await tester.tap(find.byKey(const ValueKey('events-Normal')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const ValueKey('events-help')));
        await tester.pumpAndSettle();
        expect(find.textContaining('About one event every 15 rounds'), findsOneWidget);
        await shoot(tester, '04-new-game-random-events-$name');
      });
    }
  });

  /// A unit of the player standing next to a tile, so that it sees it.
  Unit watcher(GameState s, Position at) => unitOf(UnitType.rider, freeNear(s, at, minDistance: 2));

  group('ruins on the map', () {
    Future<void> ruinShots(WidgetTester tester, EventKind kind, String name) async {
      var s = EventRules.forceStart(inRound(75), kind);
      final site = s.events.sites.firstWhere((x) => x.player == me && x.kind == kind);
      final at = Position(x: site.x, y: site.y);
      s = withUnits(s, [watcher(s, at)]);
      s = s.copyWith(cameraPosition: at);
      for (final (label, map3d) in [('3d', true), ('2d', false)]) {
        await open(tester, s, map3d: map3d, zoom: map3d ? 0.6 : 0.8, at: at);
        await shoot(tester, '$name-$label');
        await tester.pumpWidget(const SizedBox());
      }
    }

    shotTest('a find on the map (2D and 3D)', (tester) => ruinShots(tester, EventKind.find, '05-find-site-on-map'));
    shotTest('a ruin with the magic sword (2D and 3D)', (tester) => ruinShots(tester, EventKind.sword, '06-sword-ruin-on-map'));

    shotTest('the find dialog', (tester) async {
      // Some research, and a round whose ruin gives a technology with a gap in the tree.
      final done = {'tools', 'sawmilling', 'milling', 'quarrying'};
      final researched = inRound(75).copyWith(research: {...base.research, me: PlayerResearch(completed: done)});
      var s = researched;
      for (var t = 75; t < 400; t++) {
        final tryOne = EventRules.forceStart(researched.copyWith(turn: t), EventKind.find);
        final site = tryOne.events.sites.firstWhere((x) => x.player == me);
        final tech = EventRules.pickFind(tryOne, me, site.id);
        if (tech != null && tech.requires.isNotEmpty && tech.requires.any((r) => !done.contains(r))) {
          s = tryOne;
          break;
        }
      }
      final site = s.events.sites.firstWhere((x) => x.player == me);
      final at = Position(x: site.x, y: site.y);
      s = s.copyWith(cameraPosition: at);
      final scout = watcher(s, at);
      s = withUnits(s, [scout]);
      final c = await open(tester, s, map3d: true, zoom: 0.5, at: at);
      // The scout steps on the ruin.
      final r = executeCommand(c.read(gameStateProvider), MoveUnit(me, scout.id, at));
      final moved = r.ok
          ? r.state
          : EventRules.afterCommand(c.read(gameStateProvider).copyWith(units: [
              for (final u in c.read(gameStateProvider).units) if (u.id == scout.id) u.copyWith(position: at) else u
            ]));
      c.read(gameStateProvider.notifier).loadGameState(moved);
      await settle(tester, frames: 8);
      expect(find.byKey(const ValueKey('findDialog')), findsOneWidget);
      expect(find.textContaining('You found:'), findsOneWidget);
      await shoot(tester, '07-find-dialog');
    });
  });

  group('the magic sword', () {
    shotTest('a commander with the sword and its reach (3D and 2D)', (tester) async {
      var s = EventRules.forceStart(inRound(75), EventKind.sword);
      final site = s.events.sites.firstWhere((x) => x.player == me);
      final at = Position(x: site.x, y: site.y);
      final commander = unitOf(UnitType.commander, at);
      final guards = [
        for (var i = 0; i < 3; i++) unitOf(UnitType.soldierTroop, freeNear(s, at, skip: i, minDistance: 1)),
        unitOf(UnitType.archer, freeNear(s, at, skip: 4, minDistance: 3)),
        // Out of reach (4 tiles away): does not get the sword's help.
        unitOf(UnitType.soldierTroop, Position(x: at.x + 5, y: at.y)),
      ];
      s = withUnits(s, [commander, ...guards]).copyWith(cameraPosition: at);
      s = EventRules.afterCommand(s);
      expect(EventRules.swordOf(s, me), isNotNull);
      for (final (label, map3d) in [('3d', true), ('2d', false)]) {
        await open(tester, s, map3d: map3d, zoom: map3d ? 0.6 : 0.8, at: at);
        if (map3d) {
          await tester.tap(find.byKey(const ValueKey('roundReportChip')));
          await settle(tester, frames: 6);
        }
        await shoot(tester, '08-sword-commander-aura-$label');
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('plague', () {
    shotTest('units in the region of a plague (3D and 2D)', (tester) async {
      var s = inRound(80);
      final city = mine.first.position;
      final troops = [
        for (var i = 0; i < 6; i++) unitOf(i.isEven ? UnitType.soldierTroop : UnitType.archer, freeNear(s, city, skip: i * 2, minDistance: 2)),
        unitOf(UnitType.soldierTroop, Position(x: city.x + 12, y: city.y + 7)),
      ];
      s = withUnits(s, troops);
      s = EventRules.forceStart(s, EventKind.plague);
      final effect = s.events.effects.firstWhere((e) => e.player == me && e.kind == EventKind.plague);
      final at = Position(x: effect.x, y: effect.y);
      s = s.copyWith(cameraPosition: at);
      for (final (label, map3d) in [('3d', true), ('2d', false)]) {
        await open(tester, s, map3d: map3d, zoom: map3d ? 0.5 : 0.7, at: at);
        if (map3d) {
          await tester.tap(find.byKey(const ValueKey('roundReportChip')));
          await settle(tester, frames: 6);
          expect(find.textContaining('Plague'), findsWidgets);
        }
        await shoot(tester, '09-plague-region-$label');
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}
