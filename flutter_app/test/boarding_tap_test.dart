// Real taps on the game screen: a stack and a single unit boarding their own ship, and what they are told.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/ui3d/hud/troop_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'auto_harvest/test_world.dart';
import 'screenshots/shot_tools.dart';
import 'screenshots/unit_bar_scene.dart';

/// Land up to x = 11, water from 12 on; a galley with one archer aboard (two places left) and soldiers at ([x], 12).
VideoScene _scene(int soldiers, {int x = 11, int archers = 1, List<Unit> others = const []}) {
  final map = testMap(tiles: [for (var i = 12; i < 24; i++) for (var y = 0; y < 24; y++) water(i, y)]);
  final s = world(map, [
    unitAt(UnitType.galley, 12, 12, id: 'boat'),
    for (var i = 0; i < archers; i++) unitAt(UnitType.archer, 12, 12, id: 'archer$i'),
    for (var i = 0; i < soldiers; i++) unitAt(UnitType.soldierTroop, x, 12, id: 's$i'),
    ...others,
  ], buildings: [
    Building.create(BuildingType.cityCenter, const Position(x: 4, y: 4), ownerID: 'player'),
    Building.create(BuildingType.cityCenter, const Position(x: 4, y: 20), ownerID: 'ai_player'),
  ]);
  return VideoScene(s.copyWith(cargo: {'boat': [for (var i = 0; i < archers; i++) 'archer$i']}), Position(x: x, y: 12),
      const Position(x: 12, y: 12), const Position(x: 12, y: 12));
}

const _sea = Position(x: 12, y: 12);

Future<void> _tap(WidgetTester tester, Position p) async {
  await tester.tapAt(tileOnScreen(tester, p));
  await settle(tester, frames: 8);
}

/// Selects the soldiers on the scene's tile as a stack.
Future<ProviderContainer> _stack(WidgetTester tester, VideoScene scene) async {
  final c = await openGame(tester, scene, size: const Size(390, 844), select: false, zoom: 0.6);
  tester.widget<GameMap3D>(find.byType(GameMap3D)).onTroopTap!(scene.unit, UnitType.soldierTroop);
  await settle(tester, frames: 6);
  return c;
}

List<String> _aboard(ProviderContainer c) => c.read(gameStateProvider).cargo['boat'] ?? const [];

/// What the notice on the screen says.
String _notice(WidgetTester tester) =>
    tester.widgetList<Text>(find.descendant(of: find.byType(SnackBar), matching: find.byType(Text))).map((t) => t.data).join(' ');

void main() {
  testWidgets('a stack beside the ship: tap, card, as many board as fit', (tester) async {
    final c = await _stack(tester, _scene(3));
    await _tap(tester, _sea);
    expect(find.byType(TroopMoveCard), findsOneWidget);
    expect(find.text('2 of 3 fit on the ship. 1 stays ashore.'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Board (2)'));
    await settle(tester, frames: 6);
    expect(_aboard(c), ['archer0', 's0', 's1']);
    expect(_notice(tester), '2 Soldier Troops aboard. 1 stays ashore: ship full.');
  });

  testWidgets('a stack taps a ship farther off: the card says how long, the stack goes', (tester) async {
    final c = await _stack(tester, _scene(2, x: 9));
    await _tap(tester, _sea);
    expect(find.byType(TroopMoveCard), findsOneWidget);
    expect(find.textContaining('Way to the ship: '), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Board (2)'));
    await settle(tester, frames: 6);
    expect(_notice(tester), startsWith('2 Soldier Troops are on the way to the ship: '));
    final runner = c.read(autoHarvestProvider);
    expect(runner.orderOf('s0')?.boat, 'boat');
    expect(runner.orderOf('s1')?.boat, 'boat');
  });

  testWidgets('a stack without a move left taps the ship: it is selected at once, with no word about boarding', (tester) async {
    final scene = _scene(2, x: 9, archers: 0);
    final state = scene.state.copyWith(
        units: [for (final u in scene.state.units) u.id.startsWith('s') && u.position == scene.unit ? u.copyWith(actionsLeft: 0) : u]);
    // Two tiles off, and then next to it.
    for (final at in const [Position(x: 9, y: 12), Position(x: 11, y: 12)]) {
      final moved = state.copyWith(units: [for (final u in state.units) u.id == 's0' || u.id == 's1' ? u.copyWith(position: at) : u]);
      final c = await _stack(tester, VideoScene(moved, at, scene.enemy, scene.goal));
      await _tap(tester, _sea);
      expect(c.read(resolvedSelectionProvider).selectedUnit?.id, 'boat', reason: '$at');
      expect(find.byType(SnackBar), findsNothing, reason: '$at');
    }
  });

  testWidgets('a stack taps a full ship: the choice as before, and why nobody boards', (tester) async {
    final c = await _stack(tester, _scene(2, x: 9, archers: 3));
    await _tap(tester, _sea);
    expect(find.byType(TroopMoveCard), findsNothing);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(_notice(tester), 'Ship full: nobody boards.');
    expect(_aboard(c), hasLength(3));
  });

  testWidgets('a stack taps a ship out of reach: the choice as before, and why nobody boards', (tester) async {
    final scene = _scene(2, x: 9);
    // The ship far out at sea: no land beside it.
    final state = scene.state.copyWith(
        units: [for (final u in scene.state.units) u.position == _sea ? u.copyWith(position: const Position(x: 13, y: 12)) : u]);
    final c = await _stack(tester, VideoScene(state, scene.unit, scene.enemy, scene.goal));
    await _tap(tester, const Position(x: 13, y: 12));
    expect(find.byType(TroopMoveCard), findsNothing);
    expect(_notice(tester), 'Ship out of reach: nobody boards.');
    expect(_aboard(c), hasLength(1));
  });

  Future<ProviderContainer> send(WidgetTester tester, VideoScene scene, Position to, {String unit = 's0'}) async {
    final c = await openGame(tester, scene, size: const Size(390, 844), select: false, zoom: 0.6);
    c.read(gameControllerProvider).selectUnit(unit);
    await settle(tester, frames: 8);
    await tester.tap(find.byKey(const ValueKey('travel')));
    await settle(tester, frames: 4);
    await _tap(tester, to);
    return c;
  }

  testWidgets('"Send to" the ship: no choice dialog, the unit boards and says so', (tester) async {
    final c = await send(tester, _scene(1), _sea);
    expect(find.byType(AlertDialog), findsNothing);
    expect(_aboard(c), contains('s0'));
    expect(_notice(tester), 'Soldier Troop is aboard.');
  });

  testWidgets('"Send to" a ship, arriving beside it without an action: a number of rounds, not "no route"', (tester) async {
    // Two actions, two tiles to walk: it stands beside the ship with none left.
    final c = await send(tester, _scene(1, x: 9), _sea);
    expect(c.read(autoHarvestProvider).hasOrder('s0'), isTrue);
    expect(_notice(tester), 'Soldier Troop is on the way to the ship: 1 round.');
  });

  testWidgets('"Send to" a ship out of reach: says so, and nothing about having arrived', (tester) async {
    final scene = _scene(1, x: 9);
    final state = scene.state.copyWith(
        units: [for (final u in scene.state.units) u.position == _sea ? u.copyWith(position: const Position(x: 13, y: 12)) : u]);
    final c = await send(tester, VideoScene(state, scene.unit, scene.enemy, scene.goal), const Position(x: 13, y: 12));
    expect(_notice(tester), 'Soldier Troop: ship out of reach, order ended.');
    expect(c.read(autoHarvestProvider).hasOrder('s0'), isFalse);
  });

  testWidgets('a worker with the "what to build" sheet open is sent to the ship: it boards, the sheet closes', (tester) async {
    final scene = _scene(0, others: [unitAt(UnitType.farmer, 11, 12, id: 'f')]);
    final c = await send(tester, scene, const Position(x: 8, y: 12), unit: 'f');
    await _tap(tester, _sea);
    expect(_aboard(c), contains('f'));
    expect(c.read(sendBuildDraftProvider), isNull);
    expect(_notice(tester), 'Farmer is aboard.');
  });

  List<Position> lit(WidgetTester tester) => tester.widget<GameMap3D>(find.byType(GameMap3D)).validMovePositions;

  testWidgets('"Send to" lights the ship the unit can board this turn, and only then', (tester) async {
    for (final (x, green) in [(11, true), (10, true), (9, false)]) {
      final c = await openGame(tester, _scene(1, x: x), size: const Size(390, 844), select: false, zoom: 0.6);
      c.read(gameControllerProvider).selectUnit('s0');
      await settle(tester, frames: 8);
      if (x < 11) expect(lit(tester), isNot(contains(_sea)), reason: 'not asked where to yet, x = $x');
      await tester.tap(find.byKey(const ValueKey('travel')));
      await settle(tester, frames: 4);
      expect(lit(tester).contains(_sea), green, reason: 'x = $x');
      await tester.pumpWidget(const SizedBox());
    }
  });

  /// A galley with two passengers; beside it only (11, 12), with own soldiers on it.
  Future<ProviderContainer> passenger(WidgetTester tester, {VideoScene? scene}) async {
    final c = await openGame(tester, scene ?? _scene(1, archers: 2), size: const Size(390, 844), select: false, zoom: 0.6);
    c.read(gameControllerProvider).selectUnit('archer0');
    await settle(tester, frames: 8);
    return c;
  }

  testWidgets('a passenger steps off onto the tile own soldiers stand on', (tester) async {
    final c = await passenger(tester);
    expect(lit(tester), [const Position(x: 11, y: 12)]);
    await _tap(tester, const Position(x: 11, y: 12));
    expect(_aboard(c), ['archer1']);
  });

  testWidgets('a passenger taps a tile it cannot step off to: why, and it stays selected', (tester) async {
    final c = await passenger(tester);
    for (final (at, why) in [
      (const Position(x: 8, y: 12), 'It must be on a neighbouring tile'),
      (const Position(x: 12, y: 13), 'No unit can walk there'),
    ]) {
      await _tap(tester, at);
      expect(_notice(tester), why, reason: '$at');
      expect(c.read(resolvedSelectionProvider).selectedUnit?.id, 'archer0');
      expect(_aboard(c), hasLength(2));
    }
  });

  testWidgets('a passenger taps the stranger on the only land beside the boat: the tile is taken', (tester) async {
    final c = await passenger(tester,
        scene: _scene(0, archers: 2, others: [unitAt(UnitType.archer, 11, 12, id: 'them', owner: 'ai_player')]));
    expect(lit(tester), isEmpty);
    await _tap(tester, const Position(x: 11, y: 12));
    expect(_notice(tester), 'The tile is taken');
    expect(_aboard(c), hasLength(2));
  });

  testWidgets('a passenger taps an own building it cannot step off to: that is selected, without a word', (tester) async {
    final scene = _scene(1, archers: 2);
    final house = Building.create(BuildingType.barracks, const Position(x: 9, y: 12), ownerID: 'player');
    final c = await passenger(tester,
        scene: VideoScene(scene.state.copyWith(buildings: [...scene.state.buildings, house]), scene.unit, scene.enemy, scene.goal));
    await _tap(tester, house.position);
    expect(find.byType(SnackBar), findsNothing);
    expect(c.read(resolvedSelectionProvider).selectedBuilding?.id, house.id);
  });

  test('an army march onto the ship\'s tile takes the ships, not the land units', () {
    final base = _scene(1, x: 9, others: [unitAt(UnitType.galley, 16, 12, id: 'other')]).state;
    // The land unit has no action left, so the ship sets the pace.
    final s = base.copyWith(units: [for (final u in base.units) u.id == 's0' ? u.copyWith(actionsLeft: 0) : u]);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(s);
    final start = c.read(autoHarvestProvider).setMarch(['other', 's0'], _sea);
    expect(c.read(autoHarvestProvider).orderOf('s0'), isNull);
    expect(start.units, 1);
  });
}
