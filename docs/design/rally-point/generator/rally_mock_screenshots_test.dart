// MOCK ONLY: pictures of three rally point designs (docs/design/rally-point). Needs the temporary hooks of mock.patch.
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_travel_service.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/rally_mock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'rally_mock_kit.dart';
import 'scenario.dart';
import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');
const me = 'ai_player_1';
const barracksAt = Position(x: 1, y: 11);
const cityAt = Position(x: 3, y: 11);
const rally = Position(x: 4, y: 7);
const harbourAt = Position(x: 7, y: 11);
const fleetSpot = Position(x: 9, y: 9);

void main() {
  late GameState base;
  late String city;

  setUpAll(() async {
    await loadFonts();
    GameRng.seed(5);
    var s = withHuman(playedGame(seed: 5, rounds: 45), me);
    s = s.copyWith(buildings: [...s.buildings, Building.create(BuildingType.harbour, harbourAt, ownerID: me)]);
    base = s;
    city = CityArea.of(s).nameOf(s.buildings.firstWhere((b) => b.position == cityAt).id);
  });

  List<Position> way(Position from, Position to) {
    final u = UnitFactory.createUnit(UnitType.soldierTroop, from, ownerID: me).copyWith(id: 'way');
    final r = AutoTravelService.plannedRoute(base.copyWith(units: [...base.units, u]), u, to, TravelRoutes());
    return [from, ...?r?.tiles];
  }

  Unit unit(UnitType t, Position p, String id, [String owner = me]) =>
      UnitFactory.createUnit(t, p, ownerID: owner).copyWith(id: id);

  /// One picture. [panel] is put into the card of the selected building, [marks] onto the map, [over] above the screen.
  void shot(
    String name, {
    BuildingType? select,
    Position? selectAt,
    List<Unit> Function()? extra,
    Widget Function(Building b)? panel,
    Position focus = const Position(x: 3, y: 9),
    double lift = 150,
    double zoom = 0.6,
    List<(Position, String?, Color)> Function()? flags,
    List<(List<Position>, Color)> Function()? paths,
    List<Position> Function()? tiles,
    Color tileColor = good,
    List<Widget> Function(Offset Function(Position) at)? over,
  }) {
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final onError = FlutterError.onError;
      FlutterError.onError = (d) => debugPrint('FLUTTER ERROR in $name: ${d.exceptionAsString()}');
      try {
        SharedPreferences.setMockInitialValues({'setting_coach_slot': true, 'setting_coach_rank': true});
        final c = ProviderContainer();
        addTearDown(c.dispose);
        final s = base.copyWith(units: [...base.units, ...?extra?.call()], cameraPosition: focus);
        c.read(gameStateProvider.notifier).loadGameState(s);
        mockPanelBlock = panel == null ? null : (context, b) => panel(b);
        mockMapLayer.value = null;
        final top = ValueNotifier<Widget?>(null);
        useSize(tester, phone);
        final t = AppTheme.lightTheme;
        await tester.pumpWidget(UncontrolledProviderScope(
          container: c,
          child: shootable(MaterialApp(
            theme: t,
            debugShowCheckedModeBanner: false,
            builder: (context, child) => Stack(children: [
              child!,
              Positioned.fill(
                child: ValueListenableBuilder<Widget?>(
                  valueListenable: top,
                  builder: (context, w, _) => w == null
                      ? const SizedBox.shrink()
                      : Theme(data: HudStyle.theme(Theme.of(context)), child: Material(type: MaterialType.transparency, child: w)),
                ),
              ),
            ]),
            home: const GameScreen(),
          )),
        ));
        await settle(tester, frames: 6);
        final ctl = c.read(gameMapControllerProvider)!;
        if (find.text('Understood').evaluate().isNotEmpty) {
          await tester.tap(find.text('Understood').first);
          await settle(tester, frames: 6);
        }
        final hint = find.text('How to win? Open Empire');
        if (hint.evaluate().isNotEmpty) {
          final x = find.descendant(of: find.ancestor(of: hint, matching: find.byType(Row)).first, matching: find.byIcon(Icons.close));
          if (x.evaluate().isNotEmpty) await tester.tap(x.first);
          await settle(tester, frames: 6);
        }
        if (select != null) {
          c.read(gameControllerProvider).selectBuilding(s.buildings.firstWhere((b) => b.position == selectAt && b.type == select).id);
          await settle(tester, frames: 10);
        }
        ctl.flyToView!(focus, zoom: zoom, lift: lift);
        await settle(tester, frames: 30);
        final at = (Position p) => ctl.screenOf!(p)!;
        final o = at(focus);
        final tx = at(Position(x: focus.x + 1, y: focus.y)) - o, ty = at(Position(x: focus.x, y: focus.y + 1)) - o;
        mockMapLayer.value = CustomPaint(
          size: Size.infinite,
          painter: MapMarks(
            tx: tx,
            ty: ty,
            flags: [for (final (p, l, col) in flags?.call() ?? const <(Position, String?, Color)>[]) MapFlag(at(p), label: l, color: col)],
            paths: [for (final (w, col) in paths?.call() ?? const <(List<Position>, Color)>[]) ([for (final p in w) at(p)], col)],
            tiles: [for (final p in tiles?.call() ?? const <Position>[]) (at(p), tileColor)],
          ),
        );
        top.value = over == null ? null : Stack(children: over(at));
        await settle(tester, frames: 8);
        await shoot(tester, name, ratio: 2);
        await tester.pumpWidget(const SizedBox());
      } finally {
        mockPanelBlock = null;
        FlutterError.onError = onError;
        debugDefaultTargetPlatformOverride = null;
      }
    }, skip: !enabled);
  }

  Widget row(String label, String value, List<Widget> buttons, {Color border = HudStyle.rim, String? note}) => box(
        border: border,
        pad: const EdgeInsets.fromLTRB(10, 4, 4, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.flag_rounded, size: 18, color: gold),
            const SizedBox(width: 8),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: ts(13, w: FontWeight.w700)),
              Text(value, style: ts(11.5, c: muted)),
            ])),
            for (final b in buttons) ...[const SizedBox(width: 6), b],
          ]),
          if (note != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(note, style: ts(11.5, c: muted))),
        ]),
      );

  List<Unit> walkers([int n = 2]) {
    final w = way(barracksAt, rally);
    return [for (var i = 0; i < n; i++) unit(UnitType.soldierTroop, w[(i * 2 + 2).clamp(0, w.length - 1)], 'walk$i')];
  }

  List<Position> water() => [
        for (var x = 6; x <= 11; x++)
          for (var y = 7; y <= 13; y++)
            if (base.map.getTile(Position(x: x, y: y)).type == TileType.water) Position(x: x, y: y)
      ];

  const knightAt = Position(x: 2, y: 6);

  // ===================== A: a flag per building ============================
  shot('a1-building-panel', select: BuildingType.barracks, selectAt: barracksAt,
      panel: (b) => row('Rally point', 'None: new units stay here', [btn('Set', icon: Icons.add, small: true)]));
  shot('a2-pick-on-map', focus: const Position(x: 3, y: 9), lift: 60,
      flags: () => [(rally, null, gold)],
      paths: () => [(way(barracksAt, rally), gold)],
      over: (at) => [
            pickBar('Rally point for Barracks, $city', 'Tap a tile. Chosen: 4 tiles north, about 4 turns for a Soldier Troop.',
                [btn('Cancel'), btn('Set here', primary: true)])
          ]);
  shot('a3-set', select: BuildingType.barracks, selectAt: barracksAt,
      panel: (b) => row('Rally point: 4 tiles north', 'New units walk there (~4 turns)',
          [btn('Move', small: true), btn('✕', small: true, color: bad)]),
      flags: () => [(rally, null, gold)],
      paths: () => [(way(barracksAt, rally), gold)]);
  shot('a4-new-unit', extra: () => walkers(1), focus: const Position(x: 3, y: 9), lift: 40,
      flags: () => [(rally, null, gold)],
      paths: () => [(way(barracksAt, rally).sublist(2), gold)],
      over: (at) => [notice('Soldier Troop trained. Walking to the rally point (~4 turns).', action: 'Stop')]);
  shot('a5-tap-flag', extra: () => walkers(), focus: const Position(x: 3, y: 9), lift: 40,
      flags: () => [(rally, null, gold)],
      paths: () => [(way(barracksAt, rally), gold)],
      over: (at) => [
            pickBar('Rally point of Barracks, $city', '2 units on the way, 3 waiting there.', [btn('Move'), btn('Remove', color: bad), btn('Close')])
          ]);
  shot('a6-remove', extra: () => walkers(), focus: const Position(x: 3, y: 9), lift: 40,
      flags: () => [(rally, null, gold)],
      over: (at) => [
            sheet('Remove rally point?', [
              Text('2 units are still walking there.', style: ts(14)),
              const SizedBox(height: 12),
              btn('Let them arrive', primary: true),
              const SizedBox(height: 8),
              btn('Stop them where they are'),
              const SizedBox(height: 8),
              btn('Keep rally point'),
            ], sub: 'Barracks, $city')
          ]);
  shot('a7-arrived', extra: () => [for (var i = 0; i < 3; i++) unit(UnitType.soldierTroop, rally, 'arr$i')],
      focus: rally, lift: 190,
      flags: () => [(rally, null, gold)],
      over: (at) => [
            sheet('Round 47', [
              head('DONE', c: good),
              line('3 units reached the rally point', 'Barracks, $city. 6 units wait there now.',
                  leading: icon(UnitType.soldierTroop), buttons: [btn('Show', small: true)]),
              Text('There they are free again: move them, or let the Combat AI take them.', style: ts(12, c: muted)),
            ], dim: 0.2)
          ]);
  shot('a8-enemy', extra: () => [...walkers(1), unit(UnitType.knight, knightAt, 'foe', 'ai_player_2')],
      focus: const Position(x: 3, y: 9), lift: 120,
      flags: () => [(rally, null, gold)],
      paths: () => [(way(barracksAt, rally).sublist(2), gold)],
      over: (at) => [
            sheet('Round 47', [
              head('NEEDS YOU', c: bad),
              line('Soldier Troop waits: enemy Knight in reach', 'On the way to the rally point of $city. It goes on by itself once the enemy is gone.',
                  leading: icon(UnitType.soldierTroop),
                  buttons: [btn('Go anyway', small: true), btn('Show', small: true), btn('Move point', small: true)],
                  mark: bad),
            ], dim: 0.15)
          ]);
  shot('a9-ships', focus: const Position(x: 8, y: 10), lift: 60, zoom: 0.65,
      tiles: water, tileColor: blue,
      over: (at) => [
            pickBar('Rally point for Harbour, $city', 'Boats need water: tap a blue tile. That tile is land.',
                [btn('Cancel'), btn('Set here', primary: true, off: true)], border: bad)
          ]);
  shot('a10-city-autopilots', select: BuildingType.cityCenter, selectAt: cityAt,
      panel: (b) => row('Rally point: 4 tiles north', 'For Mercenary, Spy, Commander', [btn('Move', small: true), btn('✕', small: true, color: bad)],
          note: 'Settlers, workers and architects stay with their autopilot while it is on.'),
      flags: () => [(rally, null, gold)],
      paths: () => [(way(cityAt, rally), gold)]);

  // ===================== B: muster points of the realm ============================
  const north = (rally, 'North front', gold);
  const fleet = (fleetSpot, 'Home fleet', teal);
  shot('b1-long-press', focus: const Position(x: 3, y: 9), lift: 40,
      tiles: () => [rally], tileColor: gold,
      over: (at) => [
            pickBar('Grassland (4, 7)', 'Long press on the map', [btn('Muster point here', primary: true, icon: Icons.flag_rounded), btn('Close')])
          ]);
  Widget who(List<(String, bool, bool)> c) =>
      Wrap(spacing: 8, runSpacing: 8, children: [for (final (l, on, off) in c) chip(l, on: on, off: off)]);
  shot('b2-new-point', focus: rally, lift: 270,
      flags: () => [(rally, null, gold)],
      over: (at) => [
            sheet('New muster point', [
              box(child: Text('North front', style: ts(15))),
              const SizedBox(height: 10),
              head('WHO GATHERS HERE'),
              who([('Infantry', true, false), ('Ranged', true, false), ('Cavalry', true, false), ('Siege', false, false), ('Civilians', false, false), ('Boats: land', false, true)]),
              const SizedBox(height: 10),
              head('FROM'),
              who([('All cities', true, false), ('Choose cities', false, false)]),
              const SizedBox(height: 10),
              Text('Planes and missiles stay at their base.', style: ts(12, c: muted)),
              const SizedBox(height: 10),
              btn('Create muster point', primary: true),
            ], sub: 'Grassland (4, 7)', dim: 0.15)
          ]);
  shot('b3-map', focus: const Position(x: 6, y: 9), lift: 20, zoom: 0.55,
      flags: () => [north, fleet],
      over: (at) => [
            Positioned(
                right: 10,
                bottom: 96,
                child: btn('Muster (2)', icon: Icons.flag_rounded)),
          ]);
  shot('b4-new-unit', extra: () => walkers(1), focus: const Position(x: 3, y: 9), lift: 40,
      flags: () => [north],
      paths: () => [(way(barracksAt, rally).sublist(2), gold)],
      over: (at) => [notice('Soldier Troop from $city goes to North front (~4 turns).', action: 'Keep here')]);
  shot('b5-list', flags: () => [north, fleet],
      over: (at) => [
            sheet('Muster points', [
              line('North front', 'Infantry, Ranged, Cavalry from all cities\n3 there, 2 on the way',
                  leading: const Icon(Icons.flag_rounded, color: gold),
                  buttons: [btn('Show', small: true), btn('Edit', small: true)]),
              line('Home fleet', 'Boats from all harbours\n1 there, 0 on the way',
                  leading: const Icon(Icons.flag_rounded, color: teal),
                  buttons: [btn('Show', small: true), btn('Edit', small: true)]),
              Text('No point: Civilians, Siege (they stay where trained).', style: ts(12, c: muted)),
              const SizedBox(height: 10),
              btn('New point: long press on the map', icon: Icons.add),
            ])
          ]);
  shot('b6-edit', flags: () => [north],
      over: (at) => [
            sheet('North front', [
              head('WHO GATHERS HERE'),
              who([('Infantry', true, false), ('Ranged', true, false), ('Cavalry', false, false), ('Siege', true, false), ('Civilians', false, false)]),
              const SizedBox(height: 8),
              Text('Siege now comes here (it had no point before).', style: ts(12, c: muted)),
              const SizedBox(height: 10),
              Row(children: [Expanded(child: btn('Move on map')), const SizedBox(width: 8), Expanded(child: btn('Delete point', color: bad))]),
              const SizedBox(height: 8),
              btn('Save', primary: true),
            ], sub: '2 units on the way, 3 there')
          ]);
  shot('b7-arrived', extra: () => [for (var i = 0; i < 3; i++) unit(UnitType.soldierTroop, rally, 'arr$i')], focus: rally, lift: 190,
      flags: () => [north],
      over: (at) => [
            sheet('Round 47', [
              head('DONE', c: good),
              line('North front: 3 units arrived', '6 gather there now (from $city).',
                  leading: const Icon(Icons.flag_rounded, color: gold), buttons: [btn('Show', small: true), btn('March all on…', small: true)]),
            ], dim: 0.2)
          ]);
  shot('b8-threat', extra: () => [unit(UnitType.knight, const Position(x: 5, y: 6), 'foe', 'ai_player_2')], focus: const Position(x: 3, y: 9), lift: 90,
      flags: () => [(rally, 'North front !', bad)],
      over: (at) => [
            sheet('North front is under threat', [
              Text('An enemy Knight is next to it. New units wait in their city until it is safe.', style: ts(14)),
              const SizedBox(height: 12),
              btn('Move the point', primary: true),
              const SizedBox(height: 8),
              btn('Send them anyway'),
              const SizedBox(height: 8),
              btn('Keep waiting'),
            ], sub: '1 Soldier Troop waits in $city', dim: 0.15)
          ]);
  shot('b9-boats', focus: fleetSpot, lift: 230, zoom: 0.65,
      flags: () => [fleet],
      over: (at) => [
            sheet('New muster point', [
              box(child: Text('Home fleet', style: ts(15))),
              const SizedBox(height: 10),
              head('WHO GATHERS HERE'),
              who([('Boats', true, false), ('Infantry: water', false, true), ('Cavalry: water', false, true)]),
              const SizedBox(height: 10),
              Text('A point on water is for boats only. Land units need a point on land.', style: ts(12, c: muted)),
              const SizedBox(height: 10),
              btn('Create muster point', primary: true),
            ], sub: 'Water (9, 9)', dim: 0.15)
          ]);

  // ===================== C: new units go to a target ============================
  const armyAt = rally;
  List<Unit> army([Position p = armyAt, int n = 8]) =>
      [for (var i = 0; i < n; i++) unit(UnitType.soldierTroop, p, 'army$i')];
  Widget goes(String where, String detail, {Color border = HudStyle.rim, String b = 'Change'}) =>
      row('New units → $where', detail, [btn(b, small: true)], border: border);
  shot('c1-city-chip', select: BuildingType.barracks, selectAt: barracksAt, extra: army,
      panel: (b) => goes('stay here', 'All buildings of $city'));
  Widget dest(Widget lead, String name, String detail, {bool on = false, bool off = false}) => Opacity(
        opacity: off ? 0.45 : 1,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: box(
            border: on ? gold : HudStyle.rim,
            fill: on ? const Color(0x33E3C27E) : null,
            child: Row(children: [
              SizedBox(width: 36, height: 36, child: Center(child: lead)),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: ts(14, w: FontWeight.w700)),
                Text(detail, style: ts(12, c: muted)),
              ])),
              if (on) const Icon(Icons.check_circle, color: gold),
            ]),
          ),
        ),
      );
  shot('c2-pick-target', extra: army,
      over: (at) => [
            sheet('New units go to…', [
              dest(const Icon(Icons.home_rounded, color: muted), 'Stay here', 'As today', on: true),
              dest(icon(UnitType.soldierTroop), 'Join: 8 Soldier Troops', '4 tiles north, ~4 turns. Follows the army.'),
              dest(const Icon(Icons.shield_rounded, color: gold), 'The front', 'Own city nearest to the enemy. Changes by itself.'),
              dest(const Icon(Icons.location_city_rounded, color: gold), 'A city…', 'Guard another of your cities'),
              dest(const Icon(Icons.map_rounded, color: gold), 'A tile on the map…', 'Then tap it'),
              Text('Settlers, workers and architects follow their autopilot while it is on.', style: ts(12, c: muted)),
            ], sub: city)
          ]);
  shot('c3-set', select: BuildingType.barracks, selectAt: barracksAt, extra: army,
      panel: (b) => goes('join army (8)', 'Follows it. ~4 turns now'),
      flags: () => [(rally, 'Joins here', violet)],
      paths: () => [(way(barracksAt, rally), violet)]);
  shot('c4-army-moved', extra: () => [...army(const Position(x: 7, y: 8)), ...walkers(1)], focus: const Position(x: 4, y: 9), lift: 40,
      flags: () => [(const Position(x: 7, y: 8), 'Joins here', violet)],
      paths: () => [(way(way(barracksAt, rally)[2], const Position(x: 7, y: 8)), violet)],
      over: (at) => [notice('Soldier Troop trained. Joins your army, which moved (~4 turns).', action: 'Keep here')]);
  shot('c5-army-card', extra: () => [...army(), ...walkers()], focus: const Position(x: 3, y: 9), lift: 40,
      paths: () => [(way(barracksAt, rally), violet)],
      flags: () => [(rally, null, violet)],
      over: (at) => [
            sheet('8 Soldier Troops', [
              box(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Reinforced by $city', style: ts(14, w: FontWeight.w700)),
                  Text('2 on the way, the next in ~1 turn', style: ts(12.5, c: muted)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [btn('Change target', small: true), btn('Stop reinforcing', small: true, color: bad)]),
                ]),
              ),
              const SizedBox(height: 10),
              Row(children: [Expanded(child: btn('March…')), const SizedBox(width: 8), Expanded(child: btn('Single unit'))]),
            ], sub: 'Your army', dim: 0.15)
          ]);
  shot('c6-arrived', extra: () => army(rally, 10), focus: rally, lift: 190,
      over: (at) => [
            sheet('Round 47', [
              head('DONE', c: good),
              line('2 units joined your army', 'Now 10 Soldier Troops. From $city.',
                  leading: icon(UnitType.soldierTroop), buttons: [btn('Show', small: true)]),
            ], dim: 0.2)
          ]);
  shot('c7-enemy', select: BuildingType.barracks, selectAt: barracksAt,
      extra: () => [...army(), unit(UnitType.knight, knightAt, 'foe', 'ai_player_2')],
      panel: (b) => goes('join army (8)', 'Enemy Knight: 1 unit waits here', border: bad),
      flags: () => [(rally, null, violet)],
      paths: () => [(way(barracksAt, rally), violet)]);
  shot('c8-army-gone', focus: const Position(x: 3, y: 9), lift: 90,
      over: (at) => [
            sheet('Round 52', [
              head('NEEDS YOU', c: bad),
              line('The army $city reinforces is gone', 'New units stay in the city until you pick a new target.',
                  leading: const Icon(Icons.flag_rounded, color: bad),
                  buttons: [btn('Pick target', small: true, primary: true), btn('Stay here', small: true)], mark: bad),
            ], dim: 0.25)
          ]);
  shot('c9-harbour', focus: const Position(x: 8, y: 10), lift: 280, extra: () => [unit(UnitType.warship, fleetSpot, 'ship1')],
      over: (at) => [
            sheet('New boats go to…', [
              dest(const Icon(Icons.home_rounded, color: muted), 'Stay here', 'Off the harbour', on: true),
              dest(icon(UnitType.warship), 'Join: 1 Warship', '4 tiles, ~1 turn. Follows the fleet.'),
              dest(const Icon(Icons.map_rounded, color: blue), 'A water tile on the map…', 'Then tap it'),
              dest(icon(UnitType.soldierTroop), 'Join: 8 Soldier Troops', 'No way by sea', off: true),
              Text('Set for the harbour alone: the barracks keep their own target.', style: ts(12, c: muted)),
            ], sub: 'Harbour, $city', dim: 0.3)
          ]);
}
