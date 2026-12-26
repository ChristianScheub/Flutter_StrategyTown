// The scene of the owner's video (a Legionary with an enemy Soldier Troop beside it) and the real game screen, for the
// pictures of the selection bar (unit_bar_screenshots_test.dart).
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/combat_3d.dart' show CombatPreview;
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'scenario.dart';
import 'shot_tools.dart';

const landscape = Size(800, 330);
const portrait = Size(390, 800);
const unitId = 'video-legionary';

class VideoScene {
  final GameState state;
  final Position unit, enemy, goal;
  VideoScene(this.state, this.unit, this.enemy, this.goal);
}

VideoScene videoScene() {
  GameRng.seed(5);
  var base = withHuman(playedGame(), 'ai_player_1');
  final war = ProviderContainer();
  war.read(gameStateProvider.notifier).loadGameState(base);
  war.read(gameControllerProvider).dispatch(DeclareWar('ai_player_1', 'ai_player_2'));
  base = war.read(gameStateProvider);
  war.dispose();
  bool free(Position p) =>
      base.map.getTile(p).canBuildOn &&
      !base.units.any((u) => u.position == p) &&
      !base.buildings.any((b) => b.position == p);
  final cities = base.buildings.where((b) => b.type == BuildingType.cityCenter && b.ownerID == 'ai_player_1');
  for (final c in cities) {
    for (var dy = 4; dy <= 10; dy++) {
      for (var dx = -6; dx <= 6; dx++) {
        final p = Position(x: c.position.x + dx, y: c.position.y + dy);
        final e = Position(x: p.x + 1, y: p.y);
        final g = Position(x: p.x - 5, y: p.y - 2);
        if (!free(p) || !free(e) || !free(g)) continue;
        if (base.units.any((u) => u.ownerID != 'ai_player_1' && u.position.manhattanDistance(p) < 6)) continue;
        final me = UnitFactory.createUnit(UnitType.legionary, p, ownerID: 'ai_player_1').copyWith(id: unitId);
        final foe = UnitFactory.createUnit(UnitType.soldierTroop, e, ownerID: 'ai_player_2');
        final s = base.copyWith(units: [...base.units, me, foe], cameraPosition: p);
        if (CombatPreview.of(s, me).isEmpty) continue;
        return VideoScene(s, p, e, g);
      }
    }
  }
  throw StateError('no spot for the scene');
}

ThemeData shotTheme() {
  final t = AppTheme.lightTheme;
  const emoji = ['NotoColorEmoji', 'DejaVuSans'];
  return t.copyWith(
    textTheme: t.textTheme.apply(fontFamilyFallback: emoji),
    primaryTextTheme: t.primaryTextTheme.apply(fontFamilyFallback: emoji),
    snackBarTheme: t.snackBarTheme.copyWith(
        contentTextStyle: (t.snackBarTheme.contentTextStyle ?? const TextStyle()).copyWith(fontFamily: 'Roboto')),
  );
}

const barracksId = 'video-barracks';

/// The scene with more on the Legionary's tile: a barracks and three Soldier Troops of the player.
VideoScene multiScene(VideoScene v) => VideoScene(
  v.state.copyWith(
    units: [
      ...v.state.units,
      for (var i = 0; i < 3; i++)
        UnitFactory.createUnit(UnitType.soldierTroop, v.unit, ownerID: 'ai_player_1').copyWith(id: 'video-troop-$i'),
    ],
    buildings: [
      ...v.state.buildings,
      Building.create(BuildingType.barracks, v.unit, ownerID: 'ai_player_1').copyWith(id: barracksId),
    ],
  ),
  v.unit,
  v.enemy,
  v.goal,
);

/// An architect where the Legionary stood, and nobody to fight.
VideoScene civilScene(VideoScene v) => VideoScene(
  v.state.copyWith(
    units: [
      for (final u in v.state.units)
        if (u.id != unitId && u.position != v.enemy) u,
      UnitFactory.createUnit(UnitType.architect, v.unit, ownerID: 'ai_player_1').copyWith(id: unitId),
    ],
  ),
  v.unit,
  v.enemy,
  v.goal,
);

/// A barracks of the player on that tile, alone.
VideoScene buildingScene(VideoScene v) => VideoScene(
  v.state.copyWith(
    units: [
      for (final u in v.state.units)
        if (u.id != unitId && u.position != v.enemy) u,
    ],
    buildings: [
      ...v.state.buildings,
      Building.create(BuildingType.barracks, v.unit, ownerID: 'ai_player_1').copyWith(id: barracksId),
    ],
  ),
  v.unit,
  v.enemy,
  v.goal,
);

/// A second enemy next to the Legionary: two targets to choose from.
VideoScene targetsScene(VideoScene v) => VideoScene(
  v.state.copyWith(
    units: [
      ...v.state.units,
      UnitFactory.createUnit(
        UnitType.soldierTroop,
        Position(x: v.unit.x, y: v.unit.y + 1),
        ownerID: 'ai_player_2',
      ),
    ],
  ),
  v.unit,
  v.enemy,
  v.goal,
);

/// The real game screen on [scene]; [travel] sends the Legionary off first (it then waits for the enemy).
Future<ProviderContainer> openGame(
  WidgetTester tester,
  VideoScene scene, {
  required Size size,
  double scale = 1.0,
  double zoom = 0.5,
  bool travel = false,
  bool select = true,
  String? buildingId,
}) async {
  SharedPreferences.setMockInitialValues({
    'setting_coach_rank': true,
    'setting_coach_slot': true,
    'setting_coach_victory': true,
    'setting_era_coach_seen': true,
    'setting_era_stamp_seen': true,
  });
  final c = ProviderContainer();
  addTearDown(c.dispose);
  c.read(gameStateProvider.notifier).loadGameState(scene.state);
  useSize(tester, size);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: shootable(MaterialApp(
          theme: shotTheme(),
          localizationsDelegates: AppTexts.delegates,
          supportedLocales: AppTexts.locales,
          home: const GameScreen(),
          debugShowCheckedModeBanner: false)),
    ),
  );
  await settle(tester, frames: 6);
  final map = c.read(gameMapControllerProvider)!;
  map.setZoom?.call(zoom);
  map.jumpToPosition?.call(scene.unit);
  await settle(tester);
  for (var i = 0; i < 4 && find.text('Understood').evaluate().isNotEmpty; i++) {
    await tester.tap(find.text('Understood').first);
    await settle(tester, frames: 3);
  }
  addTearDown(() async => tester.pumpWidget(const SizedBox()));
  if (travel) c.read(autoHarvestProvider).setTravel(unitId, scene.goal);
  if (buildingId != null) {
    c.read(gameControllerProvider).selectBuilding(buildingId);
  } else if (select) {
    c.read(gameControllerProvider).selectUnit(unitId);
  }
  await settle(tester, frames: 10);
  return c;
}

/// Where tile [p] is on the screen.
Offset tileOnScreen(WidgetTester tester, Position p) {
  final s = tester.state<GameMap3DState>(find.byType(GameMap3D));
  return tester.getTopLeft(find.byType(GameMap3D)) + s.camera.worldToScreen(p.x + 0.5, p.y + 0.5);
}
