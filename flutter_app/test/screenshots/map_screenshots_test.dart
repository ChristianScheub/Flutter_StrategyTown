// Pictures of the realistic world for the pull request: `tool/map_screenshots.sh`
// runs this file. Plain `flutter test` skips it (it needs --dart-define=SCREENSHOTS=true).
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/screens/start/new_game_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/world_overview.dart' show WorldOverviewButton;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'scenario.dart';
import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

/// Places on the map of seed 5 (found with the generator: see docs/pr-screenshots/map/README.md).
const homeView = Position(x: 0, y: 0);
const riverView = Position(x: 24, y: -117); // rivers that join, fords, mountains, a lake and the sea
const seaView = Position(x: -96, y: -114); // a sea with its coast, a bay, a lake and an island

void main() {
  late GameState played;
  late GameState realFresh;
  late GameState classicFresh;

  setUpAll(() async {
    await loadFonts();
    played = withHuman(playedGame(seed: 5, rounds: 30), 'ai_player_1');
    realFresh = freshGame(seed: 5, style: WorldStyle.realistic);
    classicFresh = freshGame(seed: 5, style: WorldStyle.classic);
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
      {required bool map3d, Size size = desktop, required double zoom, required Position at, bool reveal = true}) async {
    SharedPreferences.setMockInitialValues({'setting_3d_map': map3d});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(state.copyWith(cameraPosition: at));
    useSize(tester, size);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: shootable(MaterialApp(theme: theme(), home: const GameScreen(), debugShowCheckedModeBanner: false)),
    ));
    await settle(tester, frames: 6);
    if (reveal) {
      // Riders stand in a grid over the place and go home again: what they
      // saw stays known, so the map is lit there.
      final notifier = c.read(gameStateProvider.notifier);
      final riders = [
        for (var i = -3; i <= 3; i++)
          for (var j = -2; j <= 2; j++)
            UnitFactory.createUnit(UnitType.rider, Position(x: at.x + i * 12, y: at.y + j * 9), ownerID: state.currentPlayerId)
                .copyWith(id: 'reveal-$i-$j'),
      ];
      notifier.loadGameState(state.copyWith(cameraPosition: at, units: [...state.units, ...riders]));
      await settle(tester, frames: 3);
      notifier.loadGameState(state.copyWith(cameraPosition: at));
      await settle(tester, frames: 3);
    }
    final controller = c.read(gameMapControllerProvider)!;
    controller.setZoom?.call(zoom);
    controller.jumpToPosition?.call(at);
    await settle(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
    });
    return c;
  }

  // Terrain pictures: the same view in 3D and 2D.
  for (final (name, at, zoom3, zoom2) in [
    ('river', riverView, 0.5, 0.45),
    ('sea', seaView, 0.35, 0.35),
  ]) {
    for (final (label, map3d) in [('3d', true), ('2d', false)]) {
      shotTest('$name ($label)', (tester) async {
        await open(tester, played, map3d: map3d, zoom: map3d ? zoom3 : zoom2, at: at);
        await shoot(tester, '$name-$label-desktop');
      });
    }
  }

  // The home land: mountains and forests in clusters, and the first cities.
  for (final (label, map3d) in [('3d', true), ('2d', false)]) {
    shotTest('home land ($label)', (tester) async {
      final city = played.buildings.firstWhere((b) => b.type == BuildingType.cityCenter && b.ownerID == 'ai_player_1');
      await open(tester, played, map3d: map3d, zoom: map3d ? 0.3 : 0.45, at: city.position);
      await shoot(tester, 'home-land-$label-desktop');
    });
  }

  // Classic and realistic, the same seed, the same place.
  for (final (name, at, zoom3, zoom2) in [
    ('sea', seaView, 0.35, 0.35),
    ('home', homeView, 0.3, 0.45),
  ]) {
    for (final (label, map3d) in [('3d', true), ('2d', false)]) {
      for (final style in ['classic', 'realistic']) {
        shotTest('compare $name $style ($label)', (tester) async {
          await open(tester, style == 'classic' ? classicFresh : realFresh, map3d: map3d, zoom: map3d ? zoom3 : zoom2, at: at);
          await shoot(tester, 'compare-$name-$style-$label');
        });
      }
    }
  }

  for (final (name, size) in [('desktop', desktop), ('phone', phone)]) {
    shotTest('new game: the world setting ($name)', (tester) async {
      SharedPreferences.setMockInitialValues({});
      useSize(tester, size);
      await tester.pumpWidget(shootable(MaterialApp(
        theme: theme(),
        home: const NewGameScreen(initial: GameSetup(levels: ['medium', 'medium'])),
        debugShowCheckedModeBanner: false,
      )));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('world-Realistic')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('world-help')), findsOneWidget);
      await shoot(tester, 'new-game-world-$name');
      await tester.tap(find.byKey(const ValueKey('world-Classic')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('world-Realistic')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Classic: many small lakes'), findsOneWidget);
      await shoot(tester, 'new-game-world-classic-$name');
    });
  }

  shotTest('world overview with the sea and the rivers', (tester) async {
    final c = await open(tester, played, map3d: true, zoom: 0.4, at: homeView);
    // Riders walk from home to the sea; what they saw stays known.
    final home = played.buildings.firstWhere((b) => b.type == BuildingType.cityCenter && b.ownerID == 'ai_player_1').position;
    final notifier = c.read(gameStateProvider.notifier);
    final others = played.units.where((u) => !(u.ownerID == 'ai_player_1' && u.type == UnitType.rider));
    for (var i = 0; i <= 8; i++) {
      final x = home.x + (seaView.x - home.x) * i ~/ 8, y = home.y + (seaView.y - home.y) * i ~/ 8;
      final rider = UnitFactory.createUnit(UnitType.rider, Position(x: x, y: y), ownerID: 'ai_player_1').copyWith(id: 'scout-$i');
      notifier.loadGameState(played.copyWith(units: [...others, rider]));
      await settle(tester, frames: 2);
    }
    notifier.loadGameState(played);
    await settle(tester, frames: 4);
    await tester.tap(find.byType(WorldOverviewButton));
    await settle(tester, frames: 8);
    expect(find.text('World overview'), findsOneWidget);
    await shoot(tester, 'world-overview-sea');
  });
}
