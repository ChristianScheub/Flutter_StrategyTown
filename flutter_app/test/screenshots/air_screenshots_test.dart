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
import 'package:flutter_city_frontend/ui3d/army/army_overview.dart';
import 'package:flutter_city_frontend/ui3d/army/army_reminders.dart';
import 'package:flutter_city_frontend/ui3d/hud/air_flights_overlay.dart';
import 'package:flutter_city_frontend/ui3d/hud/foreign_card_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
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
  final plane = u(UnitType.transportPlane, 10, 13), heli = u(UnitType.transportHelicopter, 10, 13),
      para = u(UnitType.paratrooper, 10, 13);
  return GameState(
    map: map,
    buildings: [
      b(BuildingType.cityCenter, 11, 12, 'player'),
      b(BuildingType.airfield, 10, 13, 'player'),
      b(BuildingType.airfield, 14, 13, 'player').copyWith(level: 8),
      b(BuildingType.airfield, 15, 13, 'player'),
      b(BuildingType.airfield, 18, 10, 'player'),
      b(BuildingType.airfield, 17, 15, 'ai_player'),
      b(BuildingType.flakTower, 17, 13, 'ai_player'),
    ],
    units: [
      for (var i = 0; i < 4; i++) u(UnitType.fighter, 14, 13),
      for (var i = 0; i < 2; i++) u(UnitType.bomber, 14, 13).copyWith(actionsLeft: 0),
      for (var i = 0; i < 6; i++) u(UnitType.fighter, 15, 13).copyWith(actionsLeft: 0),
      u(UnitType.soldierTroop, 14, 14),
      u(UnitType.soldierTroop, 14, 13),
      u(UnitType.carrier, 12, 18),
      u(UnitType.fighter, 12, 18),
      u(UnitType.awacs, 18, 10),
      u(UnitType.fighter, 17, 15, 'ai_player'),
      plane,
      heli,
      para,
      u(UnitType.archer, 10, 15),
      u(UnitType.soldierTroop, 10, 15),
      u(UnitType.soldierTroop, 18, 13, 'ai_player'),
    ],
    resources: ResourcesCollection.initial(),
    cameraPosition: home,
    turn: 3,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'player',
    cargo: {plane.id: [para.id]},
    fogOfWar: false,
  ).withEveryoneAtWar();
}

const _flights = [
  AirFlightRecord(
      round: 3,
      owner: 'player',
      order: AirOrder.scout,
      unitType: UnitType.airship,
      count: 1,
      from: Position(x: 14, y: 13),
      to: Position(x: 10, y: 14)),
  AirFlightRecord(
      round: 3,
      owner: 'player',
      order: AirOrder.attack,
      unitType: UnitType.jetFighter,
      count: 1,
      from: Position(x: 14, y: 13),
      to: Position(x: 19, y: 13),
      hits: [
        AirHit(
            shooterId: 's',
            shooterOwner: 'ai_player',
            shooterType: 'flakTower',
            targetId: 't',
            targetOwner: 'player',
            targetType: UnitType.jetFighter,
            at: Position(x: 16, y: 13),
            damage: 18,
            killed: false)
      ]),
  AirFlightRecord(
      round: 3,
      owner: 'player',
      order: AirOrder.airlift,
      unitType: UnitType.transportHelicopter,
      count: 1,
      from: Position(x: 14, y: 13),
      to: Position(x: 15, y: 20)),
  AirFlightRecord(
      round: 3,
      owner: 'ai_player',
      order: AirOrder.attack,
      unitType: UnitType.stealthBomber,
      count: 1,
      from: Position(x: 19, y: 16),
      to: Position(x: 12, y: 16)),
  AirFlightRecord(
      round: 3,
      owner: 'ai_player',
      order: AirOrder.attack,
      unitType: UnitType.heavyBomber,
      count: 1,
      from: Position(x: 19, y: 19),
      to: Position(x: 9, y: 19)),
];

/// A round in which an enemy's aircraft struck: a tower hurt, a second lost.
RoundReport _struck(GameState state) {
  const hit = Position(x: 16, y: 16), gone = Position(x: 17, y: 16);
  final towers = [
    Building.create(BuildingType.flakTower, hit, ownerID: 'player'),
    Building.create(BuildingType.defensiveTower, gone, ownerID: 'player'),
  ];
  final before = state.copyWith(buildings: [...state.buildings, ...towers]);
  final after = before.copyWith(turn: before.turn + 1, buildings: [
    ...state.buildings,
    towers.first.copyWith(currentHealth: towers.first.currentHealth - 38),
  ]);
  return RoundReport.between(before, after, 'player', flights: [
    for (final at in [hit, gone])
      AirFlightRecord(
          round: before.turn,
          owner: 'ai_player',
          order: AirOrder.attack,
          unitType: UnitType.bomber,
          count: 2,
          from: const Position(x: 0, y: 0),
          to: at),
  ]);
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
    ('aim', Size(390, 844), 1.0),
    ('aim', Size(844, 390), 1.0),
    ('attack', Size(390, 844), 1.0),
    ('attack', Size(844, 390), 1.0),
    ('attack', Size(360, 640), 1.3),
    ('attack', Size(800, 330), 2.0),
    ('patrol', Size(390, 844), 1.0),
    ('patrol', Size(844, 390), 1.0),
    ('patrolling', Size(390, 844), 1.0),
    ('jump', Size(390, 844), 1.0),
    ('jump', Size(360, 640), 1.3),
    ('troops', Size(390, 844), 1.0),
    ('troops', Size(844, 390), 1.0),
    ('airlift', Size(390, 844), 1.0),
    ('flying', Size(390, 844), 1.0),
    ('flying', Size(844, 390), 1.0),
    ('airfield', Size(390, 844), 1.0),
    ('airfield', Size(844, 390), 1.0),
    ('airfield', Size(360, 640), 1.3),
    ('airfield', Size(800, 330), 2.0),
    ('defense', Size(390, 844), 1.0),
    ('defense', Size(844, 390), 1.0),
    ('defense', Size(360, 640), 1.3),
    ('defense', Size(800, 330), 2.0),
    ('scout', Size(390, 844), 1.0),
    ('scout', Size(844, 390), 1.0),
    ('carrier', Size(844, 390), 1.0),
    ('carrier', Size(360, 640), 1.3),
    ('army', Size(390, 844), 1.0),
    ('army', Size(844, 390), 1.0),
    ('army', Size(360, 640), 1.3),
    ('army', Size(800, 330), 2.0),
    ('armyneed', Size(390, 844), 1.0),
    ('armyneed', Size(844, 390), 1.0),
    ('armyneed', Size(360, 640), 1.3),
    ('armyneed', Size(800, 330), 2.0),
    ('watch', Size(390, 844), 1.0),
    ('watch', Size(844, 390), 1.0),
    ('watch', Size(360, 640), 1.3),
    ('watch', Size(800, 330), 2.0),
    ('flights', Size(390, 844), 1.0),
    ('flights', Size(844, 390), 1.0),
    ('flights', Size(360, 640), 1.0),
    ('report', Size(390, 844), 1.0),
    ('report', Size(844, 390), 1.0),
    ('report', Size(360, 640), 1.3),
    ('report', Size(800, 330), 2.0),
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
      final inAir = ValueNotifier<Offset? Function(Position)?>(null);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      var state = _world();
      // (no enemy near: an aircraft in danger is told as part of a front)
      if (what.startsWith('army')) state = state.copyWith(units: [for (final u in state.units) u.ownerID == 'player' ? u : u.copyWith(position: const Position(x: 2, y: 2))]);
      if (what == 'report') {
        await tester.pumpWidget(shootable(UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.lightTheme,
                localizationsDelegates: AppTexts.delegates,
                supportedLocales: AppTexts.locales,
                home: Builder(
                    builder: (context) => Scaffold(
                        backgroundColor: const Color(0xFF24303A),
                        body: SafeArea(
                            child: Align(
                                alignment: Alignment.bottomCenter,
                                child: RoundReportView(
                                    report: _struck(state), onLookAt: (_) {}, onClose: () {})))))))));
        await settle(tester, frames: 20, realMs: 40);
        await shoot(tester, shot);
        await tester.pumpWidget(const SizedBox());
        return;
      }
      if (what == 'armyneed') await SettingsService.saveCoachSeen('victory');
      container.read(gameStateProvider.notifier).loadGameState(state);
      await tester.pumpWidget(shootable(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              localizationsDelegates: AppTexts.delegates,
              supportedLocales: AppTexts.locales,
              home: Stack(fit: StackFit.expand, children: [
                const GameScreen(),
                ValueListenableBuilder(
                    valueListenable: inAir,
                    builder: (_, pointOf, _) => pointOf == null
                        ? const SizedBox()
                        : DefaultTextStyle(
                            style: const TextStyle(fontFamily: 'Roboto'),
                            child: AirFlightsOverlay(
                                flights: _flights,
                                me: 'player',
                                colorOf: (owner) => ForeignCard3D.colorOf(state, owner),
                                pointOf: pointOf,
                                onDone: () {}))),
              ])))));
      await settle(tester, frames: 30, realMs: 40);
      final controller = container.read(gameMapControllerProvider)!;
      controller.setZoom?.call(1.0);
      controller.jumpToPosition?.call(home);
      await settle(tester, frames: 20, realMs: 40);
      final game = container.read(gameControllerProvider);
      if (what == 'hangar' || what == 'pick' || what == 'confirm') {
        game.selectBuilding(state.buildings.firstWhere((b) => b.position == const Position(x: 14, y: 13)).id);
        await settle(tester, frames: 10, realMs: 40);
        await tester.tap(find.byKey(const ValueKey('air-type-fighter')));
        await settle(tester, frames: 5, realMs: 40);
      }
      if (const ['aim', 'attack', 'patrol', 'flying'].contains(what)) {
        game.selectBuilding(state.buildings.firstWhere((b) => b.position == const Position(x: 14, y: 13)).id);
        await settle(tester, frames: 10, realMs: 40);
        await tester.tap(find.byKey(const ValueKey('air-type-fighter')));
        await settle(tester, frames: 5, realMs: 40);
        final key = find.byKey(ValueKey(what == 'patrol' ? 'air-patrol' : 'air-attack'));
        await tester.ensureVisible(key);
        await tester.tap(key);
        await settle(tester, frames: 10, realMs: 40);
        if (what != 'aim') {
          final draft = container.read(airDraftProvider)!;
          final at = what == 'patrol' ? const Position(x: 16, y: 13) : draft.targets(state).first;
          container.read(airDraftProvider.notifier).state = draft.aimedAt(at);
        }
      }
      if (what == 'airfield') {
        game.selectBuilding(state.buildings.firstWhere((b) => b.position == const Position(x: 14, y: 13)).id);
      }
      if (what == 'defense') {
        final awacs = state.units.firstWhere((u) => u.type == UnitType.awacs);
        game.dispatch(AirPatrol('player', [awacs.id], const Position(x: 14, y: 8)));
        await settle(tester, frames: 10, realMs: 40);
        controller.setZoom?.call(0.55);
        controller.jumpToPosition?.call(const Position(x: 15, y: 12));
        await settle(tester, frames: 10, realMs: 40);
        await tester.tap(find.byKey(const ValueKey('defenseView')));
      }
      if (what == 'scout') {
        final awacs = state.units.firstWhere((u) => u.type == UnitType.awacs);
        final draft = AirDraft(playerId: 'player', order: AirOrder.scout, unitIds: [awacs.id], base: awacs.position);
        container.read(airDraftProvider.notifier).state = draft.aimedAt(const Position(x: 13, y: 12));
      }
      if (what == 'watch') {
        final awacs = state.units.firstWhere((u) => u.type == UnitType.awacs);
        game.dispatch(AirPatrol('player', [awacs.id], const Position(x: 14, y: 12)));
        controller.setZoom?.call(0.55);
        controller.jumpToPosition?.call(const Position(x: 14, y: 12));
      }
      if (what == 'armyneed') {
        await container
            .read(armyRemindersProvider.notifier)
            .set(const ArmyReminders(idleWorkers: false, readyField: true));
      }
      if (what == 'army' || what == 'armyneed') {
        await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
        await settle(tester, frames: 10, realMs: 40);
        final air = find.byKey(const ValueKey('air'));
        await tester.ensureVisible(air);
        await tester.tap(air);
      }
      if (const ['jump', 'troops', 'airlift'].contains(what)) {
        final plane = state.units.firstWhere(
            (u) => u.type == (what == 'jump' ? UnitType.transportPlane : UnitType.transportHelicopter));
        var draft = AirDraft(
            playerId: 'player',
            order: what == 'jump' ? AirOrder.jump : AirOrder.airlift,
            unitIds: [plane.id],
            base: plane.position);
        // (the choice of troops looks at a tile the view shows)
        final troops = what == 'troops' ? const Position(x: 14, y: 14) : const Position(x: 10, y: 15);
        final there = [for (final u in state.units) if (u.position == troops && !u.isAir) u.id];
        draft = switch (what) {
          'jump' => draft.aimedAt(const Position(x: 12, y: 15)),
          'troops' => draft.lookingAt(troops).withPassengers([there.first]),
          _ => draft.withPassengers(there).withAllAboard().aimedAt(const Position(x: 14, y: 15)),
        };
        container.read(airDraftProvider.notifier).state = draft;
      }
      if (what == 'empty') game.selectBuilding(state.buildings.firstWhere((b) => b.position == const Position(x: 18, y: 10)).id);
      if (what == 'carrier') game.selectUnit(state.units.firstWhere((u) => u.type == UnitType.carrier).id);
      if (what == 'pick' || what == 'confirm') {
        await tester.ensureVisible(find.byKey(const ValueKey('air-relocate')));
        await tester.tap(find.byKey(const ValueKey('air-relocate')));
        await settle(tester, frames: 10, realMs: 40);
      }
      if (what == 'confirm') {
        final draft = container.read(airDraftProvider)!;
        container.read(airDraftProvider.notifier).state = draft.aimedAt(draft.targets(state).first);
      }
      if (what == 'patrolling') {
        game.dispatch(AirPatrol('player', [for (final u in state.units.take(3)) u.id], const Position(x: 14, y: 15)));
        controller.setZoom?.call(0.7);
      }
      // Long enough for a message to leave.
      await tester.pump(const Duration(seconds: 6));
      await settle(tester, frames: 20, realMs: 40);
      if (what == 'flights') {
        // Own and foreign flights over land and water, held in mid air.
        inAir.value = container.read(gameMapControllerProvider)!.pointOf;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 420));
      }
      if (what == 'flying') {
        // Shot on the way out, after the tile under fire.
        await tester.tap(find.byKey(const ValueKey('airConfirm')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      }
      await shoot(tester, shot);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
