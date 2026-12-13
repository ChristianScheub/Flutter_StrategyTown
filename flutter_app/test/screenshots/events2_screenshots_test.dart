// Pictures of floods, receding water, meteorites and fog for the pull request:
// runs only with --dart-define=SCREENSHOTS=true (see docs/pr-screenshots/README.md).
@Tags(['screenshots'])
library;

import 'dart:math';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/screens/start/new_game_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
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
    // Events on (every event, the sky too), the buildings the remedies need.
    base = withBuildings(played, mine.first.position, [BuildingType.library, BuildingType.housing, BuildingType.market])
        .copyWith(eventFrequency: EventFrequency.wild, skyFrequency: EventFrequency.wild);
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
    }, skip: !enabled, timeout: const Timeout(Duration(minutes: 5)));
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

  Future<void> openReport(WidgetTester tester) async {
    final chip = find.byKey(const ValueKey('roundReportChip'));
    if (chip.evaluate().isNotEmpty) {
      await tester.tap(chip);
      await settle(tester, frames: 6);
    }
  }

  Future<void> laterDecision(WidgetTester tester) async {
    if (find.byKey(const ValueKey('droughtDecision')).evaluate().isNotEmpty) {
      await tester.tap(find.text('Decide later'));
      await settle(tester, frames: 4);
    }
  }

  /// A round in which [pick] likes the forecast of the player (wild events).
  int roundFor(GameState s, bool Function(List<EventForecast> f) pick, {int from = 62}) {
    for (var t = from; t < 800; t++) {
      if (pick(EventRules.upcoming(s.copyWith(turn: t), me))) return t;
    }
    throw StateError('no such round');
  }

  /// The tile of [tiles] with the most buildings of the player round it.
  Position busiest(GameState s, Iterable<Position> tiles, {int reach = 9}) {
    Position? best;
    var most = -1;
    for (final p in tiles) {
      var n = 0;
      for (final b in s.buildings) {
        if (b.ownerID == me && b.position.manhattanDistance(p) <= reach) n++;
      }
      if (n > most) {
        most = n;
        best = p;
      }
    }
    return best!;
  }

  // ---- the flood ---------------------------------------------------------------

  /// A flood scene: a flood starts in [start], the player has a dam by the river,
  /// units and a farm in the way. Returns the states of the three phases and the camera.
  late int floodStart;
  late Position floodAt;
  late GameState floodWarn, floodRising, floodFalling;
  late FloodPlan floodPlan;

  GameState floodScene() {
    // The first round in which the flood is sure to come next round (the report says so).
    floodStart = roundFor(base, (f) => f.any((x) => x.kind == EventKind.flood && x.certain && x.happens && x.affected)) + 1;
    // The world one round before the start, with what the scene needs.
    var s = base.copyWith(turn: floodStart - 1, skyFrequency: EventFrequency.off);
    final plan = TerrainEvents.planFor(s, me, floodStart);
    floodAt = busiest(s, [for (final t in plan.tiles) t.$1]);
    // A dam on the river close to the middle of the flood, so that land beside it stays dry.
    final near = plan.sources.where((p) => p.manhattanDistance(floodAt) <= 10).toList()
      ..sort((a, b) => a.manhattanDistance(floodAt).compareTo(b.manhattanDistance(floodAt)));
    final damAt = near.isEmpty ? plan.sources.first : near[min(3, near.length - 1)];
    final dam = Building.create(BuildingType.dam, damAt, ownerID: me);
    s = s.copyWith(buildings: [...s.buildings, dam], map: s.map.withTile(s.map.getTile(damAt).copyWith(hasBuilding: true)));
    final replan = TerrainEvents.planFor(s, me, floodStart);
    floodPlan = replan;
    // A farm and three units on the land that will flood (ring 1 and 2, away from the dam).
    final spots = [for (final t in replan.tiles) if (t.$1.manhattanDistance(floodAt) <= 6 && s.map.getTile(t.$1).type == TileType.grass) t];
    final ring1 = spots.where((t) => t.$2 == 1).map((t) => t.$1).toList();
    final ring2 = spots.where((t) => t.$2 == 2).map((t) => t.$1).toList();
    final farmAt = ring1.isNotEmpty ? ring1.first : spots.first.$1;
    final farm = Building.create(BuildingType.farm, farmAt, ownerID: me);
    final units = <Unit>[];
    final taken = {farmAt, damAt};
    for (final p in [...ring1.skip(2), ...ring2]) {
      if (units.length >= 4) break;
      if (taken.contains(p) || s.units.any((u) => u.position == p) || s.buildings.any((b) => b.position == p)) continue;
      taken.add(p);
      units.add(unitOf(units.length.isEven ? UnitType.soldierTroop : UnitType.archer, p));
    }
    s = s.copyWith(
        buildings: [...s.buildings, farm],
        map: s.map.withTile(s.map.getTile(farmAt).copyWith(hasBuilding: true)),
        units: [...s.units, ...units]);
    floodWarn = s;
    // The rounds go by: the flood begins, the water stands high, it falls back.
    var r = s;
    final states = <GameState>[];
    for (var i = 0; i < 2 * replan.peak + 1; i++) {
      r = r.nextTurn();
      states.add(r);
    }
    floodRising = states[1]; // two rings under water
    floodFalling = states[replan.peak]; // the last ring has fallen back: mud
    return s;
  }

  group('flood', () {
    shotTest('three phases on the real river (3D), two rings in 2D', (tester) async {
      floodScene();
      expect(floodPlan.isEmpty, isFalse);
      for (final (name, state, zoom) in [
        ('01-flood-1-warning', floodWarn, 0.42),
        ('02-flood-2-water-rises', floodRising, 0.42),
        ('03-flood-3-water-falls-mud', floodFalling, 0.42),
      ]) {
        // The report stands on the right: the camera looks a little to the east then.
        final warn = name.startsWith('01');
        await open(tester, state, map3d: true, zoom: zoom, at: warn ? Position(x: floodAt.x + 5, y: floodAt.y) : floodAt);
        if (warn) await openReport(tester);
        await shoot(tester, name);
        await tester.pumpWidget(const SizedBox());
      }
      await open(tester, floodRising, map3d: false, zoom: 0.8, at: floodAt);
      await shoot(tester, '02-flood-2-water-rises-2d');
    });

    shotTest('the weather report of a coming flood (desktop and phone)', (tester) async {
      final t = roundFor(base, (f) => f.length == 1 && f.first.kind == EventKind.flood && !f.first.certain && f.first.affected);
      final plan = TerrainEvents.planFor(base.copyWith(turn: t), me, t + 3);
      var s = base.copyWith(turn: t, skyFrequency: EventFrequency.off);
      // A unit in the way, and the technology for the dam.
      final inWay = plan.tiles.firstWhere((x) => s.map.getTile(x.$1).isWalkable && !s.buildings.any((b) => b.position == x.$1)).$1;
      final done = {...s.researchOf(me).completed, 'hydraulics'};
      s = s.copyWith(units: [...s.units, unitOf(UnitType.soldierTroop, inWay)], research: {...s.research, me: PlayerResearch(completed: done)});
      for (final (label, size) in [('desktop', desktop), ('phone', phone)]) {
        await open(tester, s, map3d: true, size: size, zoom: 0.4, at: floodAt);
        await laterDecision(tester);
        await openReport(tester);
        expect(find.textContaining('Flood'), findsWidgets);
        await shoot(tester, '04-weather-flood-$label');
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  // ---- the drought pulls the water back ----------------------------------------------

  group('drought', () {
    shotTest('the water falls back: a land bridge and a boat on the seabed (3D and 2D)', (tester) async {
      var s = base.copyWith(turn: 70, skyFrequency: EventFrequency.off);
      final home = EventRules.homeCity(s, me)!.position;
      final probe = EventRules.forceStart(s, EventKind.drought);
      final dry = [for (final c in probe.events.terrain) if (c.kind == TerrainKind.dry) Position(x: c.x, y: c.y)];
      expect(dry, isNotEmpty);
      // Where the seabed lies near the player's land, a boat on it and a rider beside it.
      final at = busiest(s, dry, reach: 12);
      final boatAt = dry.where((p) => p.manhattanDistance(at) <= 2).first;
      final land = freeNear(s, boatAt, minDistance: 2);
      s = s.copyWith(
          units: [...s.units, unitOf(UnitType.fishingBoat, boatAt), unitOf(UnitType.rider, land)],
          cameraPosition: at);
      s = EventRules.forceStart(s, EventKind.drought);
      expect(TerrainEvents.stranded(s, s.units.firstWhere((u) => u.isNaval && u.position == boatAt)), isTrue);
      for (final (label, map3d, zoom) in [('3d', true, 0.55), ('2d', false, 0.8)]) {
        await open(tester, s, map3d: map3d, zoom: zoom, at: map3d ? Position(x: at.x + 4, y: at.y) : at);
        await laterDecision(tester);
        if (map3d) await openReport(tester);
        await shoot(tester, '05-drought-water-falls-back-$label');
        await tester.pumpWidget(const SizedBox());
      }
      expect(home, isNotNull);
    });
  });

  // ---- meteorites -----------------------------------------------------------------

  group('meteorites', () {
    shotTest('rings two rounds ahead, then the craters with iron (3D and 2D)', (tester) async {
      final calm = roundFor(base, (f) => f.isEmpty);
      var s = base.copyWith(turn: calm);
      final probe = EventRules.forceStart(s, EventKind.meteor);
      final mineStrike = probe.events.effects.firstWhere((e) => e.player == me);
      final centre = Position(x: mineStrike.x, y: mineStrike.y);
      final inRing = [
        unitOf(UnitType.soldierTroop, Position(x: centre.x + 1, y: centre.y)),
        unitOf(UnitType.archer, Position(x: centre.x, y: centre.y + 1)),
      ].where((u) => s.map.getTile(u.position).isWalkable).toList();
      final farmAt = Position(x: centre.x - 1, y: centre.y);
      final extra = <Building>[];
      if (s.map.getTile(farmAt).type == TileType.grass && !s.buildings.any((b) => b.position == farmAt)) {
        extra.add(Building.create(BuildingType.farm, farmAt, ownerID: me));
      }
      s = s.copyWith(
          units: [...s.units, ...inRing, unitOf(UnitType.soldierTroop, Position(x: centre.x + 3, y: centre.y))],
          buildings: [...s.buildings, ...extra],
          map: extra.isEmpty ? s.map : s.map.withTile(s.map.getTile(farmAt).copyWith(hasBuilding: true)));
      s = EventRules.forceStart(s, EventKind.meteor).copyWith(cameraPosition: centre);
      expect(TerrainEvents.coming(s).length, 4);
      for (final (label, map3d, zoom) in [('3d', true, 0.95), ('2d', false, 0.85)]) {
        await open(tester, s, map3d: map3d, zoom: zoom, at: centre);
        await shoot(tester, '06-meteorites-rings-before-$label');
        await tester.pumpWidget(const SizedBox());
      }
      // The report of the coming strike.
      await open(tester, s, map3d: true, zoom: 0.35, at: centre);
      await openReport(tester);
      expect(find.textContaining('Meteorites'), findsWidgets);
      await shoot(tester, '07-weather-meteorites-desktop');
      await tester.pumpWidget(const SizedBox());
      await open(tester, s, map3d: true, size: phone, zoom: 0.35, at: centre);
      await openReport(tester);
      await shoot(tester, '07-weather-meteorites-phone');
      await tester.pumpWidget(const SizedBox());
      // Two rounds later.
      final after = s.nextTurn().nextTurn();
      final crater = after.map.getTile(centre);
      expect(crater.resourceType, ResourceType.iron);
      expect(crater.resourceAmount, TerrainEvents.craterIron);
      for (final (label, map3d, zoom) in [('3d', true, 0.95), ('2d', false, 0.85)]) {
        await open(tester, after, map3d: map3d, zoom: zoom, at: centre);
        await shoot(tester, '08-meteorites-craters-after-$label');
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  // ---- fog ------------------------------------------------------------------------

  group('fog', () {
    shotTest('sight halved: the same place with and without the fog', (tester) async {
      final calm = roundFor(base.copyWith(fogOfWar: true), (f) => f.isEmpty);
      var s = base.copyWith(turn: calm, fogOfWar: true, skyFrequency: EventFrequency.off);
      final home = mine.first.position;
      s = s.copyWith(cameraPosition: home);
      await open(tester, s, map3d: true, zoom: 0.3, at: home);
      await shoot(tester, '09-fog-before-sight-12');
      await tester.pumpWidget(const SizedBox());
      final foggy = EventRules.forceStart(s, EventKind.fog);
      expect(Vision.sightOf(foggy), 6);
      await open(tester, foggy, map3d: true, zoom: 0.3, at: home);
      await openReport(tester);
      await shoot(tester, '10-fog-during-sight-6');
      await tester.pumpWidget(const SizedBox());
    });

    shotTest('the weather report with a coming fog (desktop and phone)', (tester) async {
      final fogBase = base.copyWith(fogOfWar: true, skyFrequency: EventFrequency.off);
      final t = roundFor(fogBase, (f) => f.any((x) => x.kind == EventKind.fog && x.affected));
      final s = fogBase.copyWith(turn: t);
      for (final (label, size) in [('desktop', desktop), ('phone', phone)]) {
        await open(tester, s, map3d: true, size: size, zoom: 0.35, at: mine.first.position);
        await laterDecision(tester);
        await openReport(tester);
        expect(find.text('Fog'), findsWidgets);
        await shoot(tester, '11-weather-fog-$label');
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  // ---- the new game option -----------------------------------------------------------

  group('new game option', () {
    for (final (name, size) in [('desktop', desktop), ('phone', phone)]) {
      shotTest('sky events on Rare ($name)', (tester) async {
        SharedPreferences.setMockInitialValues({});
        useSize(tester, size);
        await tester.pumpWidget(shootable(MaterialApp(
          theme: theme(),
          home: const NewGameScreen(initial: GameSetup(levels: ['medium', 'medium'], events: EventFrequency.normal)),
          debugShowCheckedModeBanner: false,
        )));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const ValueKey('sky-Rare')));
        await tester.tap(find.byKey(const ValueKey('sky-Rare')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const ValueKey('sky-help')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Meteorites: four rings'), findsOneWidget);
        await shoot(tester, '12-new-game-sky-events-$name');
      });
    }
  });
}
