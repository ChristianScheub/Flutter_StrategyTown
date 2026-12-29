import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/air/air_draft.dart';
import 'package:flutter_city_frontend/ui3d/input/tap_resolver.dart';
import 'package:flutter_city_frontend/ui3d/hud/hangar_section.dart';
import 'package:flutter_city_frontend/ui3d/render/air_bases_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

Position p(int x, int y) => Position(x: x, y: y);
Unit unit(UnitType t, int x, int y, String owner) => UnitFactory.createUnit(t, p(x, y), ownerID: owner);
Building airfield(int x, int y, String owner) => Building.create(BuildingType.airfield, p(x, y), ownerID: owner);

/// Two own airfields 6 apart, one with two fighters and a bomber that has flown; a fighter far from any base.
GameState world() => GameState(
      map: TileMap(),
      buildings: [airfield(0, 0, 'player'), airfield(6, 0, 'player'), airfield(40, 0, 'ai_player')],
      units: [
        unit(UnitType.fighter, 0, 0, 'player'),
        unit(UnitType.fighter, 0, 0, 'player'),
        unit(UnitType.bomber, 0, 0, 'player').copyWith(actionsLeft: 0),
        unit(UnitType.fighter, 20, 20, 'player'),
        unit(UnitType.fighter, 40, 0, 'ai_player'),
      ],
      resources: ResourcesCollection.initial(),
      cameraPosition: p(0, 0),
      turn: 3,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    ).withEveryoneAtWar();

void main() {
  test('aircraft on their base are no figures: the base carries their number', () {
    final s = world();
    final mine = [for (final u in s.units) if (u.ownerID == 'player') u];
    final (shown, bases) = AirBaseView.split(s, mine, own: true);
    expect(shown, [s.units[3]], reason: 'only the one away from any base keeps its figure');
    expect(bases.single.count, 3);
    expect(bases.single.ready, 2);
    expect(bases.single.at, p(0, 0));
  });

  test('a tap near a number means its base, the nearest of two', () {
    expect(AirBaseView.hit([(const Offset(20, 0), 'a'), (const Offset(-10, 5), 'b')]), 'b');
    expect(AirBaseView.hit([(const Offset(25, 0), 'a')]), isNull);
  });

  test('relocation offers the own bases in range with room, and nothing is sent without a target', () {
    final s = world();
    final squad = [s.units[0], s.units[1]];
    final draft = AirDraft(
        playerId: 'player', order: AirOrder.relocate, unitIds: [for (final u in squad) u.id], base: p(0, 0));
    expect(draft.targets(s), [p(6, 0)]);
    expect(draft.command(s), isNull);
    final aimed = draft.aimedAt(p(6, 0));
    expect(aimed.command(s), isA<AirRelocate>());
    expect(AirDraft(playerId: 'ai_player', order: draft.order, unitIds: draft.unitIds, base: draft.base).targets(s), isEmpty,
        reason: 'another player\'s turn ends the order');
  });

  test('a tap on a number: the base, its tile for another\'s or while a target is picked, the unit\'s tile first', () {
    final s = world();
    final mine = AirBaseView.split(s, [for (final u in s.units) if (u.ownerID == 'player') u], own: true).$2.single;
    final foe = AirBaseView.split(s, [s.units.last], own: false).$2.single;
    MapTap? tap(AirBaseBadge b, {bool picks = false, List<Position> moves = const [], String? building = 'f'}) =>
        AirBaseView.tap(b, under: p(9, 9), picksTile: picks, moves: moves, buildingId: building, carrierId: 'c');
    expect(tap(mine), const TapBuilding('f'));
    expect(tap(mine, building: null), const TapUnit('c'));
    expect(tap(mine, picks: true), TapTile(p(0, 0)));
    expect(tap(mine, moves: [p(9, 9)]), isNull);
    expect(tap(foe), TapTile(p(40, 0)));
  });

  testWidgets('the hangar sends the chosen number of one type', (tester) async {
    final s = world();
    final orders = <List<String>>[];
    final opened = <String>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: HangarSection(
                state: s, base: p(0, 0), onOrder: (order, ids) => orders.add(ids), onUnit: opened.add))));
    expect(find.byKey(const ValueKey('air-relocate')), findsNothing, reason: 'no type chosen yet');
    await tester.tap(find.byKey(const ValueKey('air-type-fighter')));
    await tester.pump();
    await tester.tap(find.byTooltip('One fewer'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('air-relocate')));
    expect(orders.single, [s.units[0].id]);
    await tester.tap(find.byKey(const ValueKey('air-type-fighter')));
    expect(opened, [s.units[0].id], reason: 'a second tap on the chosen type opens one of them');
    await tester.tap(find.byKey(const ValueKey('air-type-bomber')));
    await tester.pump();
    expect(find.text('Already flown'), findsOneWidget);
    expect(find.byKey(const ValueKey('air-relocate')), findsNothing);
  });
}
