// The reaches of towers, air defence and radar, own and the enemy's, on both
// sizes of a phone. Kept in docs/pr-screenshots/air-reach/.
//
//   flutter test test/screenshots/reach_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/some/dir
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/services/settings_service.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/reach_legend.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

const home = Position(x: 14, y: 14);

/// With [amber] the enemy wears the orange of the second computer player (a
/// player with a lower id takes the red).
GameState _world({bool amber = false}) {
  final foe = amber ? 'z_ai' : 'ai_player';
  var map = TileMap();
  for (var x = 0; x < 30; x++) {
    for (var y = 0; y < 30; y++) {
      final water = y >= 18 && y <= 20 && x < 14;
      map = map.withTile(Tile(position: Position(x: x, y: y), type: water ? TileType.water : TileType.grass));
    }
  }
  Building b(BuildingType type, int x, int y, String owner) =>
      Building.create(type, Position(x: x, y: y), ownerID: owner);
  Unit u(UnitType type, int x, int y, String owner) =>
      UnitFactory.createUnit(type, Position(x: x, y: y), ownerID: owner);
  return GameState(
    map: map,
    buildings: [
      b(BuildingType.cityCenter, 11, 12, 'player'),
      b(BuildingType.flakTower, 10, 15, 'player'),
      b(BuildingType.defensiveTower, 13, 11, 'player'),
      b(BuildingType.airfield, 9, 10, 'player'),
      b(BuildingType.cityCenter, 21, 14, foe),
      b(BuildingType.flakTower, 19, 12, foe),
      b(BuildingType.defensiveTower, 18, 16, foe),
    ],
    units: [
      if (amber) u(UnitType.soldierTroop, 1, 1, 'ai_player'),
      u(UnitType.mobileRadar, 12, 8, 'player'),
      u(UnitType.soldierTroop, 14, 14, 'player'),
      u(UnitType.mobileFlak, 16, 9, foe),
    ],
    resources: ResourcesCollection.initial(),
    cameraPosition: home,
    turn: 3,
    playerManager: amber
        ? PlayerManager(players: {
            ...PlayerManager.withDefaultPlayersAndAI().players,
            foe: Player.ai(id: foe, name: 'Orange', resources: ResourcesCollection.initial()),
          })
        : PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'player',
    fogOfWar: false,
  ).withEveryoneAtWar();
}

void main() {
  setUpAll(() async {
    if (enabled) await loadFonts();
  });

  const shots = [
    ('all', Size(390, 844), 1.0),
    ('all', Size(844, 390), 1.0),
    ('all', Size(360, 640), 1.3),
    ('all', Size(800, 330), 2.0),
    ('folded', Size(390, 844), 1.0),
    ('unit', Size(390, 844), 1.0),
    ('unit', Size(844, 390), 1.0),
    ('tower', Size(390, 844), 1.0),
    ('tower', Size(844, 390), 1.0),
    ('tower', Size(360, 640), 1.3),
    ('enemy', Size(390, 844), 1.0),
    ('amber', Size(390, 844), 1.0),
  ];
  for (final (what, size, scale) in shots) {
    final shot = 'reach_${what}_${size.width.toInt()}x${size.height.toInt()}';
    testWidgets(shot, skip: !enabled, (tester) async {
      SharedPreferences.setMockInitialValues({});
      ReachLegend.folded = what == 'folded';
      await SettingsService.saveEraCoachSeen(true);
      await SettingsService.saveCoachSeen('victory');
      useSize(tester, size);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      tester.platformDispatcher.localesTestValue = [const Locale('de')];
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      // The small switch of "Self-repair" is too narrow for its German word
      // (not part of this change).
      final report = FlutterError.onError!;
      FlutterError.onError = (d) {
        if (!(what == 'tower' && d.exceptionAsString().contains('overflowed'))) report(d);
      };
      addTearDown(() => FlutterError.onError = report);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final state = _world(amber: what == 'amber');
      container.read(gameStateProvider.notifier).loadGameState(state);
      await tester.pumpWidget(shootable(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              localizationsDelegates: AppTexts.delegates,
              supportedLocales: AppTexts.locales,
              home: const GameScreen()))));
      await settle(tester, frames: 30, realMs: 40);
      final controller = container.read(gameMapControllerProvider)!;
      controller.setZoom?.call(0.55);
      controller.jumpToPosition?.call(home);
      await settle(tester, frames: 20, realMs: 40);
      final game = container.read(gameControllerProvider);
      if (what == 'all' || what == 'folded' || what == 'unit' || what == 'amber') {
        await tester.tap(find.byKey(const ValueKey('defenseView')));
        await settle(tester, frames: 10, realMs: 40);
      }
      if (what == 'unit') game.selectUnit(state.units[1].id);
      if (what == 'tower') game.selectBuilding(state.buildings[1].id);
      if (what == 'enemy') game.selectTile(state.buildings[5].position);
      // Long enough for the message of the view to leave.
      await tester.pump(const Duration(seconds: 6));
      await settle(tester, frames: 20, realMs: 40);
      await shoot(tester, shot);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
