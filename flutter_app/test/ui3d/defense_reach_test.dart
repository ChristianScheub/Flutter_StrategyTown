import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/reach_legend.dart';
import 'package:flutter_city_frontend/ui3d/render/defense_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

Position p(int x, int y) => Position(x: x, y: y);

Building building(BuildingType t, int x, int y, String owner) => Building.create(t, p(x, y), ownerID: owner);
Unit unit(UnitType t, int x, int y, String owner) => UnitFactory.createUnit(t, p(x, y), ownerID: owner);

GameState world({bool war = true}) {
  final state = GameState(
    map: TileMap(),
    buildings: [
      building(BuildingType.flakTower, 0, 0, 'player'),
      building(BuildingType.airfield, 30, 0, 'player'),
      building(BuildingType.defensiveTower, 0, 30, 'ai_player'),
    ],
    units: [
      unit(UnitType.mobileFlak, 10, 10, 'player'),
      unit(UnitType.mobileRadar, 20, 20, 'ai_player'),
      unit(UnitType.soldierTroop, 5, 5, 'player'),
    ],
    resources: ResourcesCollection.initial(),
    cameraPosition: p(0, 0),
    turn: 3,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'player',
  );
  return war ? state.withEveryoneAtWar() : state;
}

Set<(ReachKind, bool)> looks(DefenseView v) => {for (final a in v.areas) (a.kind, a.enemy)};

void main() {
  test('the view shows own reaches and those of who one is at war with', () {
    final view = DefenseView.of(world(), 'player', all: true);
    expect(looks(view), {
      (ReachKind.air, false),
      (ReachKind.radar, false),
      (ReachKind.ground, true),
      (ReachKind.radar, true),
    });
  });

  test('nothing of a player at peace is shown, also on a tap', () {
    final s = world(war: false);
    expect(DefenseView.of(s, 'player', all: true).areas.where((a) => a.enemy), isEmpty);
    expect(DefenseView.of(s, 'player', tile: p(0, 30)).isEmpty, isTrue);
  });

  test('a tapped enemy tile shows what stands there', () {
    final view = DefenseView.of(world(), 'player', tile: p(0, 30));
    expect(looks(view), {(ReachKind.ground, true)});
  });

  test('an airfield has no shot, only its radar', () {
    final s = world();
    expect([for (final r in DefenseView.reachesOf(s, s.buildings[1])) r.kind], [ReachKind.radar]);
  });

  test('a soldier is neither air defence nor radar', () {
    final s = world();
    expect(DefenseView.reachesOfUnit(s, s.units[2]), isEmpty);
    expect(DefenseView.ownSources(s, 'player'), 3);
  });

  test('air defence on board a ship reaches nothing and is not told', () {
    final base = world();
    final sam = unit(UnitType.samLauncher, 40, 40, 'ai_player'), ship = unit(UnitType.carrier, 40, 40, 'ai_player');
    final own = unit(UnitType.mobileFlak, 50, 50, 'player'), boat = unit(UnitType.carrier, 50, 50, 'player');
    final s = base.copyWith(units: [...base.units, ship, sam, boat, own], cargo: {
      ship.id: [sam.id],
      boat.id: [own.id],
    });
    expect(DefenseView.of(s, 'player', tile: p(40, 40)).isEmpty, isTrue);
    expect(DefenseView.of(s, 'player', unit: own).rings, isEmpty);
    expect(DefenseView.ownSources(s, 'player'), DefenseView.ownSources(base, 'player'));
  });

  test('with an own unit chosen the enemy keeps only its edges', () {
    final s = world();
    expect(DefenseView.of(s, 'player', all: true, unit: s.units[2]).enemyOutlineOnly, isTrue);
    expect(DefenseView.of(s, 'player', all: true).enemyOutlineOnly, isFalse);
  });

  testWidgets('the legend names what is on the map and stays folded', (tester) async {
    SharedPreferences.setMockInitialValues({});
    ReachLegend.folded = null;
    addTearDown(() => ReachLegend.folded = null);
    final areas = DefenseView.of(world(), 'player', all: true).areas.where((a) => !a.enemy).toList();
    await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData()), home: Scaffold(body: Center(child: ReachLegend(areas: areas, fog: true)))));
    await tester.pumpAndSettle();
    expect(find.text('Hits aircraft'), findsOneWidget);
    expect(find.text('Hits ground troops'), findsNothing);
    expect(find.text('Enemy'), findsNothing);
    expect(find.byKey(const ValueKey('reachKnownOnly')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('reachLegend')));
    await tester.pumpAndSettle();
    expect(find.text('Legend'), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('reachLegendOpen'))).height, greaterThanOrEqualTo(48));
    expect((await SharedPreferences.getInstance()).getBool(ReachLegend.prefsKey), isTrue);
  });
}
