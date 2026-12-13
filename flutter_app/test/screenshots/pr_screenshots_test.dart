// Pictures of the real screens for the pull request: `tool/pr_screenshots.sh`
// runs this file. Plain `flutter test` skips it (it needs --dart-define=SCREENSHOTS=true).
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/screens/start/new_game_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/world_overview.dart' show WorldOverviewButton;
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/widgets/auto_explore_button.dart';
import 'package:flutter_city_frontend/widgets/founding_view.dart';
import 'package:flutter_city_frontend/widgets/game_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'scenario.dart';
import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

void main() {
  late GameState base;
  late List<Building> mine;
  late List<Building> rivals;

  setUpAll(() async {
    await loadFonts();
    GameRng.seed(5);
    base = withHuman(playedGame(), 'ai_player_1');
    final cities = base.buildings.where((b) => b.type == BuildingType.cityCenter);
    mine = cities.where((b) => b.ownerID == 'ai_player_1').toList();
    rivals = cities.where((b) => b.ownerID != 'ai_player_1').toList();
  });

  /// A test with the desktop platform (the touch layout is chosen by the
  /// screen width, not by the platform).
  void shotTest(String name, Future<void> Function(WidgetTester tester) body) {
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      // The 2D screen overflows some of its tiles by a fraction of a pixel in
      // the test engine; that is not what the pictures are about.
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
    // The emoji of the 2D screen come from the system on a device.
    const emoji = ['NotoColorEmoji'];
    return t.copyWith(
      textTheme: t.textTheme.apply(fontFamilyFallback: emoji),
      primaryTextTheme: t.primaryTextTheme.apply(fontFamilyFallback: emoji),
    );
  }

  Unit unit(UnitType type, int x, int y, {String id = ''}) {
    final u = UnitFactory.createUnit(type, Position(x: x, y: y), ownerID: 'ai_player_1');
    return id.isEmpty ? u : u.copyWith(id: id);
  }

  /// The game with [extra] units of the player's, and none of the player's
  /// own settlers, riders or dragoons that the scenes would mix up.
  GameState scene(List<Unit> extra, {Position? camera}) {
    final others = base.units.where((u) => !(u.ownerID == 'ai_player_1' && {UnitType.settler, UnitType.rider}.contains(u.type)));
    return base.copyWith(units: [...others, ...extra], cameraPosition: camera ?? base.cameraPosition);
  }

  /// Opens the game screen on [state] (3D or 2D map) and returns the game.
  Future<ProviderContainer> open(WidgetTester tester, GameState state,
      {required bool map3d, Size size = desktop, double zoom = 0.5, Position? at}) async {
    SharedPreferences.setMockInitialValues({'setting_3d_map': map3d});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(state);
    useSize(tester, size);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: shootable(MaterialApp(
        theme: theme(),
        home: const GameScreen(),
        debugShowCheckedModeBanner: false,
      )),
    ));
    await settle(tester, frames: 6);
    final controller = c.read(gameMapControllerProvider)!;
    controller.setZoom?.call(zoom);
    if (at != null) controller.jumpToPosition?.call(at);
    await settle(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
    });
    return c;
  }

  Future<void> select(WidgetTester tester, ProviderContainer c, String unitId) async {
    c.read(gameControllerProvider).selectUnit(unitId);
    await settle(tester, frames: 8);
  }

  /// Where tile [p] is on the screen of the map now ([at] is the tile in the
  /// middle of the 2D map, [zoom] its zoom).
  Offset tileOnScreen(WidgetTester tester, Position p, {required bool map3d, Position? at, double zoom = 1}) {
    if (map3d) {
      final s = tester.state<GameMap3DState>(find.byType(GameMap3D));
      return tester.getTopLeft(find.byType(GameMap3D)) + s.camera.worldToScreen(p.x + 0.5, p.y + 0.5);
    }
    final rect = tester.getRect(find.byType(GameMap));
    final size = 60.0 * zoom;
    return rect.center + Offset((p.x - at!.x) * size, (p.y - at.y) * size);
  }

  /// A settler standing too close to a city of the player, with free ground
  /// within its reach (the one with the most sites), and an empty tile
  /// between that city and the settler to tap on.
  ({Unit settler, Position tap, Position view}) foundingSpot() {
    final settler = unit(UnitType.settler, 0, 0, id: 'scene-settler');
    (Unit, int)? best;
    for (final c in mine) {
      for (var dx = -14; dx <= 14; dx++) {
        for (var dy = -14; dy <= 14; dy++) {
          final p = Position(x: c.position.x + dx, y: c.position.y + dy);
          if (!base.map.getTile(p).canBuildOn || BuildRules.cityGapKept(base, p)) continue;
          if (base.units.any((u) => u.position == p) || base.buildings.any((b) => b.position == p)) continue;
          final u = settler.copyWith(position: p, actionsLeft: 2);
          final t = base.copyWith(units: [...base.units, u]);
          final v = FoundingView.of(t, t, u, reach: MovementRules.validMoves(t, u));
          if (v != null && (best == null || v.sites.length > best.$2)) best = (u, v.sites.length);
        }
      }
    }
    final u = best!.$1;
    final city = mine.reduce((a, b) =>
        a.position.manhattanDistance(u.position) <= b.position.manhattanDistance(u.position) ? a : b);
    // The tile to tap: empty land 6 to 8 tiles from the city, on the way to the settler.
    Position? tap;
    for (var d = 6; d <= 8 && tap == null; d++) {
      for (var dx = -d; dx <= d && tap == null; dx++) {
        for (final dy in {d - dx.abs(), -(d - dx.abs())}) {
          final p = Position(x: city.position.x + dx, y: city.position.y + dy);
          if (!base.map.getTile(p).canBuildOn) continue;
          if (base.units.any((x) => x.position == p) || base.buildings.any((b) => b.position == p)) continue;
          if (p.manhattanDistance(u.position) < 3) continue;
          if (tap == null || p.manhattanDistance(u.position) < tap.manhattanDistance(u.position)) tap = p;
        }
      }
    }
    final view = Position(x: (city.position.x + u.position.x) ~/ 2, y: (city.position.y + u.position.y) ~/ 2 + 2);
    return (settler: u, tap: tap!, view: view);
  }

  group('founding view with a city gap of 12', () {
    for (final (label, map3d, size) in [
      ('3d-desktop', true, desktop),
      ('2d-desktop', false, desktop),
      ('3d-phone', true, phone),
    ]) {
      shotTest('settler selected, then a closed tile tapped ($label)', (tester) async {
        final spot = foundingSpot();
        final zoom = size == phone ? 0.3 : (map3d ? 0.5 : 0.7);
        final c = await open(tester, scene([spot.settler], camera: spot.view),
            map3d: map3d, size: size, zoom: zoom, at: spot.view);
        await select(tester, c, spot.settler.id);
        await shoot(tester, '02a-founding-rings-and-sites-$label');
        await tester.tapAt(tileOnScreen(tester, spot.tap, map3d: map3d, at: spot.view, zoom: zoom));
        await settle(tester, frames: 4);
        expect(find.textContaining('Too close to'), findsWidgets);
        await shoot(tester, '02b-founding-too-close-note-$label');
        await tester.pump(const Duration(seconds: 4));
      });
    }
  });

  group('new game', () {
    for (final (name, size) in [('desktop', desktop), ('phone', phone)]) {
      shotTest('huge start distance and wide city spacing ($name)', (tester) async {
        SharedPreferences.setMockInitialValues({});
        useSize(tester, size);
        await tester.pumpWidget(shootable(MaterialApp(
          theme: theme(),
          home: const NewGameScreen(initial: GameSetup(levels: ['medium', 'medium'])),
          debugShowCheckedModeBanner: false,
        )));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const ValueKey('distance-Huge')));
        await tester.tap(find.byKey(const ValueKey('distance-Huge')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const ValueKey('spacing-Wide')));
        await tester.tap(find.byKey(const ValueKey('spacing-Wide')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const ValueKey('distance-Huge')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Two cities need at least 12 tiles'), findsOneWidget);
        await shoot(tester, '01-new-game-huge-wide-$name');
      });
    }
  });

  /// Riders next to every rival city, so that the player has seen them.
  List<Unit> scouts() {
    int near(Building r) => mine.map((m) => m.position.manhattanDistance(r.position)).reduce((a, b) => a < b ? a : b);
    final sorted = [...rivals]..sort((a, b) => near(a).compareTo(near(b)));
    // The nearest city of each rival.
    final known = <Building>[];
    for (final r in sorted) {
      if (known.every((k) => k.ownerID != r.ownerID)) known.add(r);
    }
    return [
      for (var i = 0; i < known.length; i++)
        unit(UnitType.rider, known[i].position.x + 1, known[i].position.y + 1, id: 'seen-$i'),
    ];
  }

  group('world overview', () {
    // The overview is the same on the 2D and the 3D map; it is opened from the 3D one.
    for (final (label, map3d, size) in [
      ('desktop', true, desktop),
      ('phone', true, phone),
    ]) {
      shotTest('opened from the map ($label)', (tester) async {
        final centre = mine[1].position;
        final c = await open(tester, scene(scouts()), map3d: map3d, size: size, zoom: 0.5, at: centre);
        // The scouts go home: what they saw stays known.
        c.read(gameStateProvider.notifier).loadGameState(scene(const []));
        await settle(tester, frames: 4);
        await tester.tap(find.byType(WorldOverviewButton));
        await settle(tester, frames: 8);
        expect(find.text('World overview'), findsOneWidget);
        await shoot(tester, '03-world-overview-$label');
      });
    }
  });

  group('auto-explore', () {
    // A rider and a dragoon at the edge of the known land, south of the southern city.
    Position edgeOf() {
      final south = mine.reduce((a, b) => a.position.y >= b.position.y ? a : b).position;
      return Position(x: south.x + 4, y: south.y + 5);
    }

    for (final (label, map3d, size) in [
      ('3d-desktop', true, desktop),
      ('2d-desktop', false, desktop),
      ('3d-phone', true, phone),
    ]) {
      shotTest('action bar, mode menu and the way marked on the map ($label)', (tester) async {
        final edge = edgeOf();
        final rider = unit(UnitType.rider, edge.x, edge.y, id: 'scene-rider');
        final zoom = map3d ? 0.7 : 0.6;
        final c = await open(tester, scene([rider], camera: edge), map3d: map3d, size: size, zoom: zoom, at: edge);
        await select(tester, c, rider.id);
        expect(find.text('Auto-explore'), findsOneWidget);
        await shoot(tester, '05a-rider-action-bar-auto-explore-$label');
        await tester.tap(find.byKey(const ValueKey('explore')));
        await settle(tester, frames: 6);
        expect(find.text(ExploreMode.outward.label), findsOneWidget);
        await shoot(tester, '04a-auto-explore-modes-menu-$label');
        await tester.tap(find.byKey(const ValueKey('explore:outward')));
        await settle(tester, frames: 10);
        final runner = c.read(autoHarvestProvider);
        expect(runner.orderOf(rider.id)?.explore, ExploreMode.outward);
        expect(runner.exploreTargets, contains(rider.id));
        // The notices of the first step fade out; look at the way it chose.
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(seconds: 1));
        }
        final goal = runner.exploreTargets[rider.id]!;
        final now = GameState.unitById(c.read(gameStateProvider).units, rider.id)!.position;
        final middle = Position(x: (goal.x + now.x) ~/ 2, y: (goal.y + now.y) ~/ 2);
        final jump = c.read(gameMapControllerProvider)!.jumpToPosition!;
        jump(middle);
        await settle(tester, frames: 4);
        if (!map3d) {
          // The 2D map's middle is not the middle of the screen: move it until
          // the line between the rider and its goal is in the middle of the map.
          var cam = middle;
          for (var i = 0; i < 3; i++) {
            final flag = tester.getCenter(find.byKey(ValueKey('explore-flag-${rider.id}')));
            final at = Offset(flag.dx - (goal.x - now.x) * 60 * zoom / 2, flag.dy - (goal.y - now.y) * 60 * zoom / 2);
            final want = tester.getCenter(find.byType(GameMap));
            final d = (at - want) / (60 * zoom);
            cam = Position(x: cam.x + d.dx.round(), y: cam.y + d.dy.round());
            jump(cam);
            await settle(tester, frames: 4);
          }
        }
        await settle(tester, frames: 8);
        await shoot(tester, '04b-auto-explore-flag-and-line-$label');
      });

      shotTest('a dragoon asks before it leaves the army ($label)', (tester) async {
        final edge = edgeOf();
        final dragoon = unit(UnitType.dragoon, edge.x, edge.y, id: 'scene-dragoon');
        final c = await open(tester, scene([dragoon], camera: edge), map3d: map3d, size: size, zoom: map3d ? 0.7 : 0.6, at: edge);
        await select(tester, c, dragoon.id);
        await tester.tap(find.byKey(const ValueKey('explore')));
        await settle(tester, frames: 6);
        expect(find.text(AutoExploreButton.askText), findsOneWidget);
        await shoot(tester, '05b-dragoon-explore-anyway-question-$label');
      });
    }
  });
}
