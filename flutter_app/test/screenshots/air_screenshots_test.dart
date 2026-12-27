// Aircraft on their bases: the numbers on the map, the hangar in the card and
// the relocation, on both sizes of a phone. Kept in docs/pr-screenshots/air-screens/.
//
//   flutter test test/screenshots/air_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/some/dir
@Tags(['screenshots'])
library;

import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/air/air_draft.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/services/settings_service.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

const home = Position(x: 14, y: 14);

GameState _world() {
  var map = TileMap();
  for (var x = 0; x < 30; x++) {
    for (var y = 0; y < 30; y++) {
      final water = y >= 17 && x < 30;
      map = map.withTile(Tile(position: Position(x: x, y: y), type: water ? TileType.water : TileType.grass));
    }
  }
  Building b(BuildingType type, int x, int y, String owner) =>
      Building.create(type, Position(x: x, y: y), ownerID: owner);
  Unit u(UnitType type, int x, int y, [String owner = 'player']) =>
      UnitFactory.createUnit(type, Position(x: x, y: y), ownerID: owner);
  return GameState(
    map: map,
    buildings: [
      b(BuildingType.cityCenter, 11, 12, 'player'),
      b(BuildingType.airfield, 14, 13, 'player'),
      b(BuildingType.airfield, 15, 13, 'player'),
      b(BuildingType.airfield, 18, 10, 'player'),
      b(BuildingType.airfield, 17, 15, 'ai_player'),
    ],
    units: [
      for (var i = 0; i < 4; i++) u(UnitType.fighter, 14, 13),
      for (var i = 0; i < 2; i++) u(UnitType.bomber, 14, 13).copyWith(actionsLeft: 0),
      for (var i = 0; i < 6; i++) u(UnitType.fighter, 15, 13).copyWith(actionsLeft: 0),
      u(UnitType.soldierTroop, 14, 14),
      u(UnitType.soldierTroop, 14, 13),
      u(UnitType.carrier, 12, 18),
      u(UnitType.fighter, 12, 18),
      u(UnitType.fighter, 17, 15, 'ai_player'),
    ],
    resources: ResourcesCollection.initial(),
    cameraPosition: home,
    turn: 3,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'player',
    fogOfWar: false,
  ).withEveryoneAtWar();
}

void main() {
  setUpAll(() async {
    if (!enabled) return;
    await loadFonts();
    // The numbers on the map name no family: without this they are boxes in a test.
    for (final family in ['FlutterTest', 'Ahem']) {
      await (FontLoader(family)
            ..addFont(Future.value(ByteData.sublistView(
                File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Bold.ttf')
                    .readAsBytesSync()))))
          .load();
    }
  });

  const shots = [
    ('map', Size(390, 844), 1.0),
    ('map', Size(844, 390), 1.0),
    ('hangar', Size(390, 844), 1.0),
    ('hangar', Size(844, 390), 1.0),
    ('hangar', Size(360, 640), 1.3),
    ('hangar', Size(360, 640), 2.0),
    ('hangar', Size(800, 330), 2.0),
    ('pick', Size(390, 844), 1.0),
    ('pick', Size(844, 390), 1.0),
    ('confirm', Size(390, 844), 1.0),
    ('confirm', Size(360, 640), 1.3),
    ('carrier', Size(390, 844), 1.0),
    ('hint', Size(390, 844), 1.0),
    ('empty', Size(390, 844), 1.0),
    ('empty', Size(844, 390), 1.0),
  ];
  for (final (what, size, scale) in shots) {
    final shot = 'air_${what}_${size.width.toInt()}x${size.height.toInt()}${scale == 2.0 && size.width < 400 ? '_large' : ''}';
    testWidgets(shot, skip: !enabled, (tester) async {
      SharedPreferences.setMockInitialValues({});
      await SettingsService.saveEraCoachSeen(true);
      await SettingsService.saveCoachSeen('victory');
      if (what != 'hint') await SettingsService.saveCoachSeen('air');
      useSize(tester, size);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      tester.platformDispatcher.localesTestValue = [const Locale('de')];
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final state = _world();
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
      controller.setZoom?.call(1.0);
      controller.jumpToPosition?.call(home);
      await settle(tester, frames: 20, realMs: 40);
      final game = container.read(gameControllerProvider);
      if (what == 'hangar' || what == 'pick' || what == 'confirm') {
        game.selectBuilding(state.buildings[1].id);
        await settle(tester, frames: 10, realMs: 40);
        await tester.tap(find.byKey(const ValueKey('air-type-fighter')));
        await settle(tester, frames: 5, realMs: 40);
      }
      if (what == 'empty') game.selectBuilding(state.buildings[3].id);
      if (what == 'carrier') game.selectUnit(state.units[state.units.length - 3].id);
      if (what == 'pick' || what == 'confirm') {
        await tester.ensureVisible(find.byKey(const ValueKey('air-relocate')));
        await tester.tap(find.byKey(const ValueKey('air-relocate')));
        await settle(tester, frames: 10, realMs: 40);
      }
      if (what == 'confirm') {
        final draft = container.read(airDraftProvider)!;
        container.read(airDraftProvider.notifier).state = draft.aimedAt(draft.targets(state).first);
      }
      // Long enough for a message to leave.
      await tester.pump(const Duration(seconds: 6));
      await settle(tester, frames: 20, realMs: 40);
      await shoot(tester, shot);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
