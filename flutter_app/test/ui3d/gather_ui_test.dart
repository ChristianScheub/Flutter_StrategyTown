// Gathering units from several tiles on the real game screen, and the one order given to them.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/ui3d/hud/border_prompt.dart';
import 'package:flutter_city_frontend/ui3d/hud/gather_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/troop_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/input/tap_resolver.dart';
import 'package:flutter_city_frontend/ui3d/render/gather_marks.dart';
import 'package:flutter_city_frontend/ui3d/render/terrain_field.dart';
import 'package:flutter_city_frontend/ui3d/troops/gather.dart';
import 'package:flutter_city_frontend/ui3d/troops/troop.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';
import '../screenshots/shot_tools.dart';
import '../screenshots/unit_bar_scene.dart';

const _solo = Position(x: 12, y: 12);
const _archers = Position(x: 11, y: 12);
const _troops = Position(x: 12, y: 11);
const _knights = Position(x: 11, y: 13);
const _foe = Position(x: 13, y: 12);

/// A soldier, and beside it 2 Archers, 3 Soldier Troops and 2 Knights; 4 enemy Soldier Troops on the other side.
VideoScene gatherScene(
    {Position foe = _foe, Position knights = _knights, List<Unit> more = const [], List<Position> cities = const [], bool war = true}) {
  Unit u(UnitType t, Position at, String id, {String owner = 'player'}) => unitAt(t, at.x, at.y, id: id, owner: owner);
  final s = world(testMap(), [
    u(UnitType.soldierTroop, _solo, 'solo'),
    for (var i = 0; i < 2; i++) u(UnitType.archer, _archers, 'b$i'),
    for (var i = 0; i < 3; i++) u(UnitType.soldierTroop, _troops, 'c$i'),
    for (var i = 0; i < 2; i++) u(UnitType.knight, knights, 'd$i'),
    for (var i = 0; i < 4; i++) u(UnitType.soldierTroop, foe, 'foe$i', owner: 'ai_player'),
    ...more,
  ], buildings: [
    Building.create(BuildingType.cityCenter, const Position(x: 7, y: 8), ownerID: 'player'),
    Building.create(BuildingType.cityCenter, const Position(x: 19, y: 17), ownerID: 'ai_player'),
    for (final p in cities) Building.create(BuildingType.cityCenter, p, ownerID: 'player'),
  ], war: war);
  return VideoScene(s, _solo, foe, foe);
}

GameMap3D _map(WidgetTester tester) => tester.widget<GameMap3D>(find.byType(GameMap3D));

Future<void> _tapTile(WidgetTester tester, Position p) async {
  _map(tester).onTileTap(p);
  await settle(tester, frames: 8);
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(ValueKey(key)));
  await settle(tester, frames: 8);
}

Future<ProviderContainer> _open(WidgetTester tester, {Size size = portrait, double scale = 1.0, VideoScene? on}) async {
  final c = await openGame(tester, on ?? gatherScene(), size: size, scale: scale, zoom: 0.8, select: false);
  _map(tester).onUnitTap('solo');
  await settle(tester, frames: 10);
  return c;
}

/// Where on the screen the ground of [p] is drawn (a figure stands a little above it), and where its "+" or tick.
Offset _ground(WidgetTester tester, Position p) {
  final camera = tester.state<GameMap3DState>(find.byType(GameMap3D)).camera;
  final height = TerrainField(_map(tester).map.getTileAt).standHeight(p.x, p.y);
  return tester.getTopLeft(find.byType(GameMap3D)) + camera.worldToScreen(p.x + 0.5, p.y + 0.5, height);
}

Offset _mark(WidgetTester tester, Position p) {
  final zoom = tester.state<GameMap3DState>(find.byType(GameMap3D)).camera.zoom;
  return _ground(tester, p) + GatherMarks.centre(Offset.zero, zoom) * zoom;
}

/// A tap with the finger on the drawn map, the way the player gives it.
Future<void> _tapScreen(WidgetTester tester, Offset at) async {
  await tester.tapAt(at);
  await settle(tester, frames: 8);
}

String _title(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('gatherTitle'))).data!;

void main() {
  setUpAll(loadFonts);

  testWidgets('one unit: the others standing with it show "+", tapping adds and takes out', (tester) async {
    await _open(tester);
    expect(_map(tester).gather, {_solo: true, _archers: false, _troops: false, _knights: false});
    expect(find.byKey(const ValueKey('gatherHint')), findsOneWidget);
    expect(find.text('Add all (+7)'), findsOneWidget);

    await _tapTile(tester, _archers);
    expect(_title(tester), '3 units selected');
    expect(_map(tester).gather[_archers], isTrue);
    expect(find.text('Add all (+5)'), findsOneWidget);
    expect(find.byKey(const ValueKey('gatherMove')), findsOneWidget);

    // The same tile again takes them out: the one soldier is selected as before.
    await _tapTile(tester, _archers);
    expect(find.byKey(const ValueKey('gatherBar')), findsNothing);
    expect(find.byKey(const ValueKey('gatherHint')), findsOneWidget);
  });

  testWidgets('"Add all" takes everyone who is free; the attack of them asks first and can be left', (tester) async {
    final c = await _open(tester);
    await _tapKey(tester, 'addAll');
    expect(_title(tester), '8 units selected');
    expect(find.byKey(const ValueKey('gatherMove')), findsNothing);
    expect(find.byKey(const ValueKey('addAll')), findsNothing);

    await _tapTile(tester, _foe);
    expect(find.byType(TroopAttackCard), findsOneWidget);

    // "Cancel" and Back go back to the group, which stays.
    await tester.tap(find.text('Cancel'));
    await settle(tester, frames: 6);
    expect(_title(tester), '8 units selected');
    await _tapTile(tester, _foe);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester, frames: 6);
    expect(find.byType(TroopAttackCard), findsNothing);
    expect(_title(tester), '8 units selected');

    int enemyHealth() => c
        .read(gameStateProvider)
        .units
        .where((u) => u.ownerID == 'ai_player')
        .fold(0, (sum, u) => sum + u.currentHealth);
    final before = enemyHealth();
    await _tapTile(tester, _foe);
    await tester.tap(find.textContaining('Attack ·'));
    await settle(tester, frames: 20);
    expect(enemyHealth(), lessThan(before));
    expect(find.byKey(const ValueKey('gatherBar')), findsNothing);
  });

  testWidgets('a tile they can all reach asks, then moves them there', (tester) async {
    final c = await _open(tester);
    await _tapTile(tester, _troops);
    expect(_title(tester), '4 units selected');
    const to = Position(x: 11, y: 11);
    await _tapTile(tester, to);
    expect(find.byType(TroopMoveCard), findsOneWidget);
    await tester.tap(find.text('Move (4)'));
    await settle(tester, frames: 12);
    final state = c.read(gameStateProvider);
    expect(state.units.where((u) => u.position == to).length, 4);
    expect(find.byKey(const ValueKey('gatherBar')), findsNothing);
  });

  testWidgets('a tile out of reach: a march of the whole group', (tester) async {
    final c = await _open(tester);
    await _tapKey(tester, 'addAll');
    await _tapTile(tester, const Position(x: 3, y: 3));
    expect(find.byKey(const Key('marchCard')), findsOneWidget);
    expect(find.text('March 8 units'), findsOneWidget);
    await tester.tap(find.byKey(const Key('marchGo')));
    await settle(tester, frames: 12);
    final runner = c.read(autoHarvestProvider);
    final marching = c.read(gameStateProvider).units.where((u) => u.ownerID == 'player' && runner.hasOrder(u.id));
    expect(marching.length, 8);
    expect(find.byKey(const ValueKey('gatherBar')), findsNothing);
  });

  testWidgets('a finger on the "+" adds; on a tile with several kinds nothing is asked', (tester) async {
    await _open(tester, on: gatherScene(knights: _archers));
    await _tapScreen(tester, _mark(tester, _troops));
    expect(_title(tester), '4 units selected');
    // On the figure itself: archers and knights stand there, all of them are fighters and are added without a question.
    await _tapScreen(tester, _ground(tester, _archers) + const Offset(0, -10));
    expect(find.text('What do you want to select?'), findsNothing);
    expect(_title(tester), '8 units selected');
  });

  testWidgets('a "+" never takes the tap off an enemy that it floats over', (tester) async {
    // The mark of a tile is drawn over the tile behind it, diagonally.
    const behind = Position(x: 10, y: 11);
    await _open(tester, on: gatherScene(foe: behind));
    await _tapKey(tester, 'addAll');
    final state = tester.state<GameMap3DState>(find.byType(GameMap3D));
    final at = _mark(tester, _archers);
    expect(state.tapAt(at - tester.getTopLeft(find.byType(GameMap3D))), const TapTile(behind),
        reason: 'the enemy is under the mark of the archers');
    await _tapScreen(tester, at);
    expect(find.byType(TroopAttackCard), findsOneWidget);
  });

  testWidgets('the middle of an empty tile behind a "+" or tick moves there, the disc still adds', (tester) async {
    // The tile the knights' mark floats over: empty, and the soldier can walk there.
    const behind = Position(x: 10, y: 12);
    await _open(tester);
    await _tapScreen(tester, _ground(tester, behind));
    expect(find.byKey(const ValueKey('gatherBar')), findsNothing);
    expect(_map(tester).selectedUnitId, 'solo');

    await _open(tester);
    await _tapKey(tester, 'addAll');
    // (behind a lone soldier: the figures of a stack reach over the middle of the tile behind them and keep their tap)
    await _tapScreen(tester, _ground(tester, const Position(x: 11, y: 11)));
    expect(find.byType(TroopMoveCard), findsOneWidget, reason: 'the group is asked to move, nobody is taken out');
    await tester.tap(find.text('Cancel'));
    await settle(tester, frames: 6);
    expect(_title(tester), '8 units selected');
    // On the disc itself the tick still takes the knights out.
    await _tapScreen(tester, _mark(tester, _knights));
    expect(_title(tester), '6 units selected');
  });

  testWidgets('back to the troop as it was: the number chosen stays', (tester) async {
    await openGame(tester, gatherScene(), size: portrait, zoom: 0.8, select: false);
    _map(tester).onTroopTap!(_troops, UnitType.soldierTroop);
    await settle(tester, frames: 8);
    await _tapKey(tester, 'troopLess');
    expect(tester.widget<TroopPanel3D>(find.byType(TroopPanel3D)).count, 2);
    await _tapTile(tester, _archers);
    expect(_title(tester), '4 units selected');
    await _tapTile(tester, _archers);
    expect(find.byKey(const ValueKey('gatherBar')), findsNothing);
    expect(tester.widget<TroopPanel3D>(find.byType(TroopPanel3D)).count, 2);
  });

  testWidgets('a target the player remembers but does not see: no card of the fight, a march there', (tester) async {
    final scene = gatherScene();
    // A thick fog (the event): everything sees one tile far, less than the group can walk and strike.
    final dim = scene.state.copyWith(
      fogOfWar: true,
      events: const GameEvents(effects: [
        ActiveEffect(id: 'fog', kind: EventKind.fog, player: 'player', start: 0, end: 99, x: 0, y: 0, radius: 99, value: 1),
      ]),
    );
    final vision = Vision.of(dim, 'player', reveal: true);
    // A tile out of sight that one of the group could walk up to and strike.
    Building? city;
    for (var y = 6; y <= 18 && city == null; y++) {
      for (var x = 6; x <= 18 && city == null; x++) {
        final p = Position(x: x, y: y);
        if (vision.sees(p)) continue;
        final b = Building.create(BuildingType.cityCenter, p, ownerID: 'ai_player');
        final with_ = dim.copyWith(buildings: [...dim.buildings, b]);
        final units = [for (final u in with_.units) if (u.ownerID == 'player' && u.isCombatUnit) u];
        if (TroopAttack.approach(with_, units, p).possible) city = b;
      }
    }
    expect(city, isNotNull, reason: 'the scene has such a tile');
    final state = dim.copyWith(
      buildings: [...dim.buildings, city!],
      fogMemory: {
        'player': FogMemory({city.id: RememberedBuilding(city, 1)}),
      },
    );
    await _open(tester, on: VideoScene(state, _solo, _foe, _foe));
    await _tapKey(tester, 'addAll');
    await _tapTile(tester, city.position);
    expect(find.byType(TroopAttackCard), findsNothing);
    expect(find.byKey(const Key('marchCard')), findsOneWidget);
  });

  testWidgets('the move card does not tell of an enemy the move would uncover', (tester) async {
    const to = Position(x: 12, y: 10);
    final spy = unitAt(UnitType.specialForces, 12, 9, id: 'spy', owner: 'ai_player');
    final scene = gatherScene(more: [spy]);
    expect(Perception.of(scene.state, 'player').units.any((u) => u.id == 'spy'), isFalse, reason: 'it is concealed now');
    await _open(tester, on: scene);
    await _tapTile(tester, _troops);
    await _tapTile(tester, to);
    expect(find.byType(TroopMoveCard), findsOneWidget);
    expect(find.textContaining('Next to the enemy'), findsNothing);
  });

  testWidgets('"Declare war and go" is the asking: the group then goes without a second card', (tester) async {
    final base = gatherScene(foe: const Position(x: 20, y: 5), war: false);
    // A city of a player at peace whose land begins just north of the group.
    final city = Building.create(BuildingType.cityCenter, const Position(x: 12, y: 7), ownerID: 'ai_player');
    final state = base.state.copyWith(buildings: [...base.state.buildings, city]);
    final group = [for (final u in state.units) if (u.id == 'solo' || u.position == _troops) u];
    Position? to;
    for (var y = 11; y >= 8 && to == null; y--) {
      for (var x = 9; x <= 15 && to == null; x++) {
        final p = Position(x: x, y: y);
        if (BorderPrompt.orderFor(state, group, p) == null) continue;
        final after = applyAll(state, [const DeclareWar('player', 'ai_player')]);
        final plan = GroupMove.plan(after, group, p);
        if (plan.movers.length == group.length && !plan.result.units.any((u) => u.ownerID != 'player' && u.position == p)) to = p;
      }
    }
    expect(to, isNotNull, reason: 'the scene has a tile over the border that all four reach');
    final c = await _open(tester, on: VideoScene(state, _solo, _foe, _foe));
    await _tapTile(tester, _troops);
    await _tapTile(tester, to!);
    await tester.tap(find.text('Declare war and go'));
    await settle(tester, frames: 20);
    expect(c.read(gameStateProvider).units.where((u) => u.position == to).length, 4);
  });

  testWidgets('a move that empties cities names them, and from three on counts them', (tester) async {
    const to = Position(x: 11, y: 11);
    for (final (cities, line) in const [
      ([_troops], 'is left unguarded.'),
      ([_solo, _archers, _troops], '3 cities are left unguarded.'),
    ]) {
      await _open(tester, on: gatherScene(cities: cities));
      await _tapTile(tester, _troops);
      await _tapTile(tester, _archers);
      await _tapTile(tester, to);
      expect(find.byType(TroopMoveCard), findsOneWidget);
      expect(find.textContaining(line), findsOneWidget);
    }
  });

  testWidgets('sideways and with large text "Add all" stands in the unit\'s own bar', (tester) async {
    await _open(tester, size: landscape);
    expect(find.byKey(const ValueKey('gatherHint')), findsNothing);
    expect(find.byKey(const ValueKey('addAll')), findsOneWidget);
  });

  for (final size in const [Size(360, 640), Size(800, 330)]) {
    for (final scale in const [1.0, 1.3, 2.0]) {
      testWidgets('nothing overflows at ${size.width.toInt()}×${size.height.toInt()}, text $scale', (tester) async {
        await _open(tester, size: size, scale: scale);
        expect(find.byType(GatherHintRow), size.height > size.width && scale <= 1.3 ? findsOneWidget : findsNothing);
        await _tapTile(tester, _archers);
        expect(find.byType(GatherBar), findsOneWidget);
        await _tapKey(tester, 'addAll');
        await _tapTile(tester, _foe);
        expect(find.byType(TroopAttackCard), findsOneWidget);
        // The button of the attack is on the screen.
        final go = tester.getRect(find.byIcon(Icons.gps_fixed).last);
        expect(go.bottom, lessThanOrEqualTo(size.height));
        await tester.tap(find.text('Cancel'));
        await settle(tester, frames: 6);
        await _tapTile(tester, const Position(x: 11, y: 11));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
