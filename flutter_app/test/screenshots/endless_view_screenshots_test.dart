// Pictures of an endless world round the player's own map: at the start, after moving far, zoomed all the way out, the world
// overview, and with fog of war; phones upright and sideways. Plain `flutter test` skips it (--dart-define=SCREENSHOTS=true).
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/world_overview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

void main() {
  setUpAll(loadFonts);

  testWidgets('an endless world round an own map', (tester) async {
    final own = MapShapes.generate(const MapRecipe(shape: MapShape.island, seed: 9, size: 96), name: 'Insel');
    for (final (size, o) in [(const Size(390, 844), 'p'), (const Size(844, 390), 'l')]) {
      for (final fog in [false, true]) {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        try {
          SharedPreferences.setMockInitialValues({});
          final c = ProviderContainer();
          c.read(gameStateProvider.notifier).loadGameState(GameState.initial());
          useSize(tester, size);
          await tester.pumpWidget(UncontrolledProviderScope(
            container: c,
            child: shootable(MaterialApp(
                theme: AppTheme.lightTheme,
                localizationsDelegates: AppTexts.delegates,
                supportedLocales: AppTexts.locales,
                locale: const Locale('de'),
                debugShowCheckedModeBanner: false,
                home: const GameScreen())),
          ));
          await settle(tester, frames: 4);
          final started = c.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: GameSetup(levels: const ['easy'], fogOfWar: fog), drawn: own, endless: true);
          expect(started, isTrue);
          await settle(tester, frames: 8);
          // One of the player's own far from home.
          final now = c.read(gameStateProvider);
          final settler = now.units.firstWhere((u) => u.ownerID == now.currentPlayerId);
          c.read(gameStateProvider.notifier).loadGameState(now.copyWith(buildings: [
            ...now.buildings,
            Building.create(BuildingType.cityCenter, const Position(x: -120, y: 90), ownerID: settler.ownerID),
          ], units: [
            ...now.units,
            UnitFactory.createUnit(UnitType.rider, const Position(x: 620, y: -430), ownerID: settler.ownerID),
          ]));
          await settle(tester, frames: 8);
          final tip = find.text('Verstanden');
          if (tip.evaluate().isNotEmpty) {
            await tester.tap(tip);
            await settle(tester, frames: 4);
          }
          // The settler's panel is put away: the map is what these pictures are about.
          final close = find.byIcon(Icons.close);
          if (close.evaluate().isNotEmpty) {
            await tester.tap(close.first);
            await settle(tester, frames: 4);
          }
          final controller = c.read(gameMapControllerProvider)!;
          Future<void> shot(String name) async {
            await settle(tester, frames: 40, realMs: 20);
            await shoot(tester, 'view-$o-${fog ? 'fog-' : ''}$name', ratio: 1.5);
          }

          controller.setZoom?.call(0.5);
          await shot('1-start');
          controller.jumpToPosition?.call(const Position(x: 75, y: -40));
          await shot('2-far');
          // With fog of war far off: the mini map still shows where.
          if (fog) {
            controller.jumpToPosition?.call(const Position(x: 320, y: -290));
          }
          controller.setZoom?.call(0.0001);
          await shot('3-out');
          controller.setZoom?.call(0.0001);
          await shot('4-out-again');
          final button = find.byType(WorldOverviewButton);
          if (button.evaluate().isNotEmpty) {
            await tester.tap(button);
            await shot('5-overview');
          }
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 5));
          c.dispose();
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      }
    }
  }, skip: !enabled);
}
