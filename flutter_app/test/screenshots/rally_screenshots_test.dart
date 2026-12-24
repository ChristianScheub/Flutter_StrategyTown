// Pictures of the rally point on a phone: runs only with --dart-define=SCREENSHOTS=true (see docs/pr-screenshots/README.md).
@Tags(['screenshots'])
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/services/rally/rally_provider.dart';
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
const cityAt = Position(x: 3, y: 11);
const harbourAt = Position(x: 7, y: 11);
const point = Position(x: 4, y: 7);

void main() {
  late GameState base;

  setUpAll(() async {
    await loadFonts();
    // Texts that name no family (the snack bars) would be drawn as squares.
    for (final family in ['FlutterTest', 'Ahem']) {
    final plain = FontLoader(family)
      ..addFont(Future.value(ByteData.sublistView(
          File('/opt/fl/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf').readAsBytesSync())));
    await plain.load();
    }
    GameRng.seed(5);
    var s = withHuman(playedGame(seed: 5, rounds: 45), me);
    s = s.copyWith(buildings: [...s.buildings, Building.create(BuildingType.harbour, harbourAt, ownerID: me)]);
    s = s.updatePlayerResources(
        me, ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: 5000)}));
    base = s;
  });

  for (final (suffix, size, scale) in const [('', phone, 1.0), ('-narrow-large-text', Size(360, 740), 1.3)]) {
    testWidgets('rally$suffix', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      SharedPreferences.setMockInitialValues({'setting_coach_slot': true, 'setting_coach_rank': true});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(gameStateProvider.notifier).loadGameState(base.copyWith(cameraPosition: barracksAt));
      useSize(tester, size);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final t = AppTheme.lightTheme;
      const emoji = ['NotoColorEmoji', 'DejaVuSans'];
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: shootable(MaterialApp(
            theme: t.copyWith(textTheme: t.textTheme.apply(fontFamilyFallback: emoji)),
            debugShowCheckedModeBanner: false,
            home: const GameScreen())),
      ));
      await settle(tester, frames: 8);
      for (final text in ['Understood']) {
        if (find.text(text).evaluate().isNotEmpty) await tester.tap(find.text(text).first);
        await settle(tester, frames: 6);
      }
      final map = c.read(gameMapControllerProvider)!;
      final harvest = c.read(autoHarvestProvider);
      final barracks = base.getBuildingAt(barracksAt)!.id;
      Future<void> look(Position p, double lift) async {
        map.flyToView!(p, zoom: 0.6, lift: lift);
        await settle(tester, frames: 25);
      }

      Future<void> picture(String name) async {
        await settle(tester, frames: 8);
        await shoot(tester, '$name$suffix', ratio: 2);
      }

      Future<void> tapKey(String key) async {
        final f = find.byKey(ValueKey(key));
        await tester.ensureVisible(f);
        await settle(tester, frames: 3);
        await tester.tap(f);
        await settle(tester, frames: 8);
      }

      Future<void> noSnack() async {
        ScaffoldMessenger.of(tester.element(find.byType(GameScreen))).removeCurrentSnackBar();
        await settle(tester, frames: 8);
      }

      c.read(gameControllerProvider).selectBuilding(barracks);
      await look(const Position(x: 3, y: 9), 150);
      await picture('01-card-none');
      await tapKey('rallySet');
      await look(const Position(x: 3, y: 9), 90);
      await tester.tapAt(map.screenOf!(point)!);
      await picture('02-pick');
      await tapKey('rallySetHere');
      await noSnack();
      await look(const Position(x: 3, y: 9), 150);
      await picture('03-card-set');

      expect(c.read(gameControllerProvider).trainUnit(UnitType.soldierTroop, barracks), isTrue);
      c.read(gameControllerProvider).clearSelection();
      await look(const Position(x: 3, y: 9), 40);
      await picture('04-new-unit');
      await noSnack();

      c.read(gameControllerProvider).selectBuilding(barracks);
      await look(const Position(x: 3, y: 9), 150);
      await tapKey('rallyOpen');
      await picture('03b-menu');
      await tapKey('rallyRemove');
      await picture('05-remove-walking');
      await tester.tap(find.text('Keep rally point'));
      await settle(tester, frames: 8);
      await tapKey('rallyOpen');
      await tapKey('rallyHelp');
      await picture('06-how-it-works');
      Navigator.of(tester.element(find.byKey(const ValueKey('rallyHelpSheet')))).pop();
      await settle(tester, frames: 10);

      // Rounds until it has arrived.
      c.read(gameControllerProvider).clearSelection();
      final id = c.read(gameStateProvider).units.lastWhere((u) => u.ownerID == me && u.type == UnitType.soldierTroop).id;
      for (var i = 0; i < 8 && !harvest.isWaitingAtRally(id); i++) {
        c.read(gameControllerProvider).endTurn();
        await settle(tester, frames: 30, realMs: 20);
      }
      debugPrint('waiting: ${harvest.waitingAtRally}');
      await look(const Position(x: 3, y: 9), 60);
      // (the age may bring its gift in the same round)
      if (find.text('Later').evaluate().isNotEmpty) {
        await tester.tap(find.text('Later').first);
        await settle(tester, frames: 10);
      }
      await noSnack();
      final chip = find.byKey(const ValueKey('roundReportChip'));
      if (chip.evaluate().isNotEmpty) {
        await tester.tap(chip);
        await settle(tester, frames: 10);
      }
      await picture('07-arrived-report');
      final close = find.byIcon(Icons.close);
      if (close.evaluate().isNotEmpty) await tester.tap(close.first);
      await settle(tester, frames: 8);

      // Three of them waiting: the unit, the troop.
      final more = [
        for (var i = 0; i < 2; i++)
          UnitFactory.createUnit(UnitType.soldierTroop, point, ownerID: me).copyWith(id: 'w$i'),
      ];
      var s = c.read(gameStateProvider);
      s = s.copyWith(units: [...s.units, ...more]);
      c.read(gameStateProvider.notifier).updateState(s);
      harvest.restoreWaiting([...harvest.waitingAtRally, 'w0', 'w1'], s);
      c.read(gameControllerProvider).selectUnit(id);
      await look(point, 190);
      await picture('08-waiting');

      c.read(gameControllerProvider).selectBuilding(barracks);
      await look(const Position(x: 3, y: 9), 150);
      await tapKey('rallyOpen');
      await tapKey('rallyRemove');
      await picture('09-removed-undo');
      await noSnack();

      final harbour = c.read(gameStateProvider).getBuildingAt(harbourAt)!.id;
      c.read(gameControllerProvider).selectBuilding(harbour);
      await look(const Position(x: 8, y: 10), 150);
      await tapKey('rallySet');
      await look(const Position(x: 8, y: 10), 60);
      await tester.tapAt(map.screenOf!(const Position(x: 7, y: 9))!);
      await picture('10-harbour-land');
      await noSnack();
      await tapKey('rallyCancel');

      // The city centre and the barracks with points of their own.
      final city = c.read(gameStateProvider).getBuildingAt(cityAt)!.id;
      c.read(rallyProvider).set(barracks, point);
      c.read(rallyProvider).set(city, const Position(x: 6, y: 8));
      c.read(gameControllerProvider).selectBuilding(barracks);
      await look(const Position(x: 3, y: 9), 150);
      await picture('11-buildings-differ');
      await tapKey('rallyOpen');
      await picture('12-menu-differ');

      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    }, skip: !enabled);
  }
}
