// Pictures of the screen while a tile is chosen on the map: runs only with --dart-define=SCREENSHOTS=true.
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'scenario.dart';
import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');
const me = 'ai_player_1';
const barracksAt = Position(x: 1, y: 11);

void main() {
  late GameState base;

  setUpAll(() async {
    await loadFonts();
    GameRng.seed(5);
    base = withHuman(playedGame(seed: 5, rounds: 45), me);
  });

  for (final (label, size) in const [('sideways', Size(800, 330)), ('upright', Size(390, 800))]) {
    testWidgets('map pick $label', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final onError = FlutterError.onError;
      // (the preview and the card of a fighter overflow sideways today: not what these pictures are about)
      FlutterError.onError = (d) => debugPrint('FLUTTER ERROR $label: ${d.exceptionAsString()}');
      try {
        SharedPreferences.setMockInitialValues({'setting_coach_slot': true, 'setting_coach_rank': true});
        final c = ProviderContainer();
        addTearDown(c.dispose);
        c.read(gameStateProvider.notifier).loadGameState(base.copyWith(cameraPosition: barracksAt));
        useSize(tester, size);
        await tester.pumpWidget(UncontrolledProviderScope(
            container: c,
            child: shootable(MaterialApp(theme: AppTheme.lightTheme, debugShowCheckedModeBanner: false, home: const GameScreen()))));
        await settle(tester, frames: 8);
        for (final text in ['Understood']) {
          if (find.text(text).evaluate().isNotEmpty) await tester.tap(find.text(text).first);
          await settle(tester, frames: 6);
        }
        Future<void> look() async {
          c.read(gameMapControllerProvider)!.flyToView!(const Position(x: 3, y: 10), zoom: 0.7, lift: size.height * 0.05);
          await settle(tester, frames: 20);
        }

        Future<void> picture(String name) async {
          await settle(tester, frames: 8);
          await shoot(tester, '$name-$label', ratio: 2);
        }

        Future<void> tapKey(String key) async {
          final f = find.byKey(ValueKey(key));
          await tester.ensureVisible(f);
          await settle(tester, frames: 3);
          await tester.tap(f);
          await settle(tester, frames: 8);
        }

        final unit = base.units.firstWhere((u) => u.ownerID == me && u.type == UnitType.soldierTroop);
        c.read(gameControllerProvider).selectUnit(unit.id);
        await look();
        await picture('01-unit-selected');
        await tapKey('travel');
        await look();
        await picture('02-send-to');
        await tapKey('mapPickCancel');
        final ids = [for (final u in base.units) if (u.ownerID == me && u.isCombatUnit) u.id].take(3).toList();
        c.read(autoHarvestProvider).setMarch(ids, const Position(x: 6, y: 6));
        c.read(gameControllerProvider).selectUnit(ids.first);
        await settle(tester, frames: 8);
        if (find.byKey(const Key('marchNewTarget')).evaluate().isNotEmpty) {
          await tester.ensureVisible(find.byKey(const Key('marchNewTarget')));
          await tester.tap(find.byKey(const Key('marchNewTarget')));
          await look();
          await picture('03-march-target');
          await tapKey('mapPickCancel');
        }
        c.read(gameControllerProvider).selectBuilding(base.getBuildingAt(barracksAt)!.id);
        await settle(tester, frames: 8);
        await tapKey('rallySet');
        await look();
        await picture('04-rally-point');
        await tester.pumpWidget(const SizedBox());
      } finally {
        FlutterError.onError = onError;
        debugDefaultTargetPlatformOverride = null;
      }
    }, skip: !enabled);
  }
}
