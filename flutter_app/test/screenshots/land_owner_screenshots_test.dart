// The line that says whose land a tile is, and the way from it into diplomacy, in the game itself (medieval Europe).
// The pictures are kept in docs/pr-screenshots/land-owner/.
//
//   flutter test test/screenshots/land_owner_screenshots_test.dart --dart-define=SCREENSHOTS=true
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/l10n/player_names.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/services/settings_service.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

enum Case { plain, city, thirdTroops, longName }

const shots = [
  // name, size, text size, language, case, relation, diplomacy opened
  ('plain', Size(390, 844), 1.0, 'de', Case.plain, null, true),
  ('plain', Size(390, 844), 1.0, 'en', Case.plain, null, false),
  ('plain', Size(390, 844), 1.3, 'de', Case.plain, null, false),
  ('plain', Size(844, 390), 1.0, 'de', Case.plain, null, true),
  ('plain', Size(844, 390), 1.0, 'en', Case.plain, null, false),
  ('plain', Size(800, 330), 1.0, 'de', Case.plain, null, false),
  ('plain', Size(360, 640), 2.0, 'de', Case.plain, null, false),
  ('city', Size(390, 844), 1.0, 'de', Case.city, null, false),
  ('city', Size(844, 390), 1.0, 'de', Case.city, null, false),
  ('peace', Size(390, 844), 1.0, 'de', Case.plain, DiplomaticStatus.peace, false),
  ('alliance', Size(390, 844), 1.0, 'de', Case.plain, DiplomaticStatus.alliance, false),
  ('war', Size(390, 844), 1.0, 'de', Case.plain, DiplomaticStatus.war, false),
  ('third-troops', Size(390, 844), 1.0, 'de', Case.thirdTroops, null, false),
  ('third-troops', Size(844, 390), 1.0, 'de', Case.thirdTroops, null, false),
  ('plain', Size(800, 330), 1.0, 'en', Case.plain, null, false),
  ('long-name', Size(844, 390), 1.0, 'de', Case.longName, null, false),
  ('long-name', Size(800, 330), 1.0, 'de', Case.longName, null, false),
];

void main() {
  setUpAll(() async {
    if (enabled) await loadFonts();
  });

  for (final (name, size, scale, language, what, relation, opens) in shots) {
    final shot = 'land-owner/${name}_${size.width.toInt()}x${size.height.toInt()}_${language}_${(scale * 10).round()}';
    testWidgets(shot, skip: !enabled, (tester) async {
      SharedPreferences.setMockInitialValues({});
      await SettingsService.saveEraCoachSeen(true);
      await SettingsService.saveCoachSeen('victory');
      useSize(tester, size);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      tester.platformDispatcher.localesTestValue = [Locale(language)];
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      var state = ScenarioStart.build(europeMedieval.resolve(const GameSetup()), worldSeed: 1).state;
      final me = state.currentPlayerId;
      // The Holy Roman Empire has the longest name of this map.
      // (the name is in the language of the test before: either will do)
      final starts = what == Case.longName ? ['Holy', 'Heilig'] : ['Pol'];
      final other =
          state.playerManager.playerIds.firstWhere((id) => starts.any((start) => playerNameIn(state, id).startsWith(start)));
      final land = Territory.of(state);
      final capital = state.buildings.whereType<CityCenter>().firstWhere((c) => c.ownerID == other).position;
      bool empty(Position p) =>
          !state.buildings.any((b) => b.position == p) && !state.units.any((u) => u.position == p);
      // An empty field of theirs near their capital.
      final field = [
        for (var d = 2; d < 12; d++)
          for (var dx = -d; dx <= d; dx++)
            for (final dy in [d - dx.abs(), dx.abs() - d]) Position(x: capital.x + dx, y: capital.y + dy),
      ].firstWhere((p) => land.ownerAt(p) == other && empty(p) && state.map.getTileAt(p.x, p.y).type == TileType.grass);
      if (relation != null) {
        state = state.copyWith(diplomacy: state.diplomacy.withRelation(me, other, Relation(relation, since: 1)));
      }
      if (what == Case.thirdTroops) {
        final third = state.playerManager.playerIds.firstWhere((id) => id != me && id != other);
        state = state.copyWith(units: [...state.units, UnitFactory.createUnit(UnitType.knight, field, ownerID: third)]);
      }
      final at = what == Case.city ? capital : field;
      container.read(gameStateProvider.notifier).loadGameState(state.copyWith(cameraPosition: at, fogOfWar: false));
      await tester.pumpWidget(shootable(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              localizationsDelegates: AppTexts.delegates,
              supportedLocales: AppTexts.locales,
              home: const GameScreen()))));
      await settle(tester, frames: 30, realMs: 40);
      container.read(gameControllerProvider).selectTile(at);
      container.read(gameMapControllerProvider)!.jumpToPosition?.call(at);
      await settle(tester, frames: 20, realMs: 40);
      await shoot(tester, shot);
      if (opens) {
        await tester.tap(find.byKey(ValueKey('ownerLine-$other')));
        await settle(tester, frames: 15, realMs: 40);
        await shoot(tester, '${shot}_diplomacy');
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
