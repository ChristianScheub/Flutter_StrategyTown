// Pictures of the border display (design A) on the real map: run with --dart-define=SCREENSHOTS=true.
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/territory_layer.dart' show landNamesProvider, landTintProvider;
import 'package:flutter_city_frontend/ui3d/render/claim_preview.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart' show PlacementGhost;
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'scenario.dart';
import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

void main() {
  late GameState game;

  setUpAll(() async {
    await loadFonts();
    game = withHuman(diplomacyGame(seed: 1, rounds: 100, opponents: 3), 'ai_player_1');
    final t = Territory.of(game);
    // ignore: avoid_print
    print('owners: ${t.owners} sources: ${t.sources.length}');
    final me = game.playerManager.players['ai_player_1']!;
    for (final o in t.owners) {
      // ignore: avoid_print
      print('  $o status=${DiplomacyRules.statusOf(game, 'ai_player_1', o)}');
    }
    // ignore: avoid_print
    print('player ${me.id} cities: ${game.buildings.where((b) => b.ownerID == me.id && b.type == BuildingType.cityCenter).length}');
  });

  ThemeData theme() {
    final t = AppTheme.lightTheme;
    const emoji = ['NotoColorEmoji', 'DejaVuSans'];
    return t.copyWith(
      textTheme: t.textTheme.apply(fontFamilyFallback: emoji),
      primaryTextTheme: t.primaryTextTheme.apply(fontFamilyFallback: emoji),
    );
  }


  const me = 'ai_player_1';

  /// The tile of my land that touches land of [others] (null: any other owner), nearest to my first city.
  Position borderTile({Set<String>? others}) {
    final t = Territory.of(game);
    final home = game.buildings.firstWhere((b) => b.ownerID == me && b.type == BuildingType.cityCenter).position;
    Position? at;
    var best = 1 << 30;
    t.forEachClaimed((x, y, o) {
      if (o != me) return;
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final r = t.ownerIdAt(x + dx, y + dy);
        if (r == null || r == me || (others != null && !others.contains(r))) continue;
        final d = (x - home.x).abs() + (y - home.y).abs();
        if (d < best) {
          best = d;
          at = Position(x: x, y: y);
        }
      }
    });
    return at!;
  }

  Future<ProviderContainer> open(WidgetTester tester, GameState state, Position at, double zoom) async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(state.copyWith(cameraPosition: at));
    useSize(tester, desktop);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: shootable(MaterialApp(theme: theme(), home: const GameScreen(), debugShowCheckedModeBanner: false)),
    ));
    await settle(tester, frames: 8);
    final tip = find.text('Understood');
    if (tip.evaluate().isNotEmpty) {
      await tester.tap(tip);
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

  void shotTest(String name, Future<void> Function(WidgetTester tester) body) {
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      try {
        await body(tester);
      } finally {
        FlutterError.onError = onError;
        debugDefaultTargetPlatformOverride = null;
      }
    }, skip: !enabled);
  }

  shotTest('A1 tint and name signs', (tester) async {
    final at = borderTile(others: {'ai_player_2', 'ai_player_3', 'ai_player_4'});
    // ignore: avoid_print
    print('border at $at');
    await open(tester, game, at, 0.4);
    await shoot(tester, 'a1-tint-names-border');
  });

  shotTest('A0 before (main today)', (tester) async {
    final at = borderTile(others: {'ai_player_2', 'ai_player_3', 'ai_player_4'});
    final c = await open(tester, game, at, 0.4);
    c.read(landTintProvider.notifier).state = false;
    c.read(landNamesProvider.notifier).state = false;
    await settle(tester, frames: 4);
    await shoot(tester, 'a0-before');
  });

  shotTest('A1 far', (tester) async {
    final at = borderTile(others: {'ai_player_2', 'ai_player_3', 'ai_player_4'});
    await open(tester, game, at, 0.22);
    await shoot(tester, 'a1-tint-names-far');
  });

  shotTest('A2 legend', (tester) async {
    final at = borderTile(others: {'ai_player_2', 'ai_player_3', 'ai_player_4'});
    await open(tester, game, at, 0.3);
    await tester.tap(find.byKey(const ValueKey('territory-layer')));
    await settle(tester, frames: 4);
    await shoot(tester, 'a2-legend');
  });

  shotTest('A3 tower preview', (tester) async {
    final at = borderTile(others: {'ai_player_2', 'ai_player_3', 'ai_player_4'});
    final t = Territory.of(game);
    Position? site;
    ClaimPreview? best;
    var bestScore = -1;
    for (var x = at.x - 22; x <= at.x + 22; x++) {
      for (var y = at.y - 22; y <= at.y + 22; y++) {
        final o = t.ownerIdAt(x, y);
        if (o != null && o != me) continue;
        if (game.map.getTileAt(x, y).type == TileType.water) continue;
        final p = Position(x: x, y: y);
        if (game.buildings.any((b) => b.position == p)) continue;
        // Near my own land, so that the place is known and lit.
        var near = false;
        for (var dx = -3; dx <= 3 && !near; dx++) {
          for (var dy = -3; dy <= 3 && !near; dy++) {
            near = t.ownerIdAt(x + dx, y + dy) == me;
          }
        }
        if (!near) continue;
        final c = ClaimPreview.of(game, BuildingType.defensiveTower, p, me);
        if (c == null) continue;
        final score = c.fresh.length >= 4 && c.kept.length >= 2 && c.kept.length <= 6 ? 10 * c.fresh.length + c.kept.length : -1;
        if (score > bestScore) {
          bestScore = score;
          best = c;
          site = p;
        }
      }
    }
    // ignore: avoid_print
    print('tower site $site fresh ${best?.fresh.length} mine ${best?.mine.length} kept ${best?.kept.length} ${best?.keeperName}');
    final tower = site!;
    await open(tester, game, tower, 0.5);
    final map = tester.widget<GameMap3D>(find.byType(GameMap3D));
    (map.ghost as ValueNotifier<PlacementGhost?>).value = PlacementGhost(BuildingType.defensiveTower, tower, ok: true, claim: best);
    await settle(tester, frames: 4);
    await shoot(tester, 'a3-tower-preview');
  });

  shotTest('A4 march into closed land', (tester) async {
    final closed = {'ai_player_2', 'ai_player_3', 'ai_player_4'}
        .where((o) => TerritoryRules.isClosed(game, me, o))
        .toSet();
    final t = Territory.of(game);
    final home = game.buildings.firstWhere((b) => b.ownerID == me && b.type == BuildingType.cityCenter).position;
    bool empty(Position p) => !game.buildings.any((b) => b.position == p) && !game.units.any((u) => u.position == p);
    Position? from, to;
    var best = 1 << 30;
    t.forEachClaimed((x, y, o) {
      if (o != me) return;
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final p = Position(x: x + dx, y: y + dy);
        final r = t.ownerAt(p);
        if (r == null || !closed.contains(r) || !empty(p) || game.map.getTileAt(p.x, p.y).type == TileType.water) continue;
        final d = (x - home.x).abs() + (y - home.y).abs();
        if (d < best) {
          best = d;
          from = Position(x: x, y: y);
          to = p;
        }
      }
    });
    final rider = UnitFactory.createUnit(UnitType.rider, from!, ownerID: me).copyWith(id: 'march-rider');
    final state = game.copyWith(units: [...game.units, rider]);
    // ignore: avoid_print
    print('march from $from to $to owner ${t.ownerAt(to!)}');
    final c = await open(tester, state, from!, 0.5);
    final map = tester.widget<GameMap3D>(find.byType(GameMap3D));
    map.onUnitTap('march-rider');
    await settle(tester, frames: 4);
    map.onTileTap(to!);
    await settle(tester, frames: 6);
    await shoot(tester, 'a4-march-question');
    expect(c, isNotNull);
  });
}
