// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/building_info.dart';
import 'package:flutter_city_frontend/ui3d/render/city_zones.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

Building city(int x, int y, {String owner = 'player', int level = 1}) =>
    Building.create(BuildingType.cityCenter, Position(x: x, y: y), ownerID: owner).copyWith(level: level);

Building bld(BuildingType t, int x, int y, {String owner = 'player'}) =>
    Building.create(t, Position(x: x, y: y), ownerID: owner);

void main() {
  final picked = <BuildingType>[];
  ActionPanel3D panel(GameState s) => ActionPanel3D(
        gameState: s,
        selection: ResolvedSelection(Selection.none, s),
        details: const SizedBox(),
        onFoundCity: () {},
        onHarvest: () {},
        onBuild: (_) {},
        onTrain: (_) {},
        onUpgrade: () {},
        onRepairWall: () {},
        onLayMine: () {},
        onClose: () {},
        onPickSpot: picked.add,
      );
  List<PanelAction> actions(GameState s, Selection sel) => ActionPanel3D.actionsFor(s, ResolvedSelection(sel, s), panel(s));

  group('build buttons', () {
    test('a city building away from the city: "pick a spot", and a tap picks a city tile for it', () {
      final s = world(testMap(), [unitAt(UnitType.architect, 12, 12, id: 'a')], buildings: [city(5, 5)]);
      final library = actions(s, Selection(unitId: 'a')).firstWhere((a) => a.builds == BuildingType.library);
      expect(library.enabled, isFalse);
      expect(library.blocked, 'Only in a city · pick a spot');
      library.fix!();
      expect(picked, [BuildingType.library]);
    });

    test('on a city tile it can be built; landmarks only show once a city is big enough', () {
      final s = world(testMap(), [unitAt(UnitType.architect, 6, 5, id: 'a')], buildings: [city(5, 5)]);
      final list = actions(s, Selection(unitId: 'a'));
      expect(list.firstWhere((a) => a.builds == BuildingType.library).blocked, isNull);
      expect(list.any((a) => a.builds == BuildingType.granary), isFalse);
      final big = world(testMap(), [unitAt(UnitType.architect, 6, 5, id: 'a')], buildings: [city(5, 5, level: 5)]);
      expect(actions(big, Selection(unitId: 'a')).any((a) => a.builds == BuildingType.granary), isTrue);
    });

    test('a city without the people for its next level says how many it needs', () {
      final c = city(5, 5, level: 2);
      final s = world(testMap(), [], buildings: [c]);
      final up = actions(s, Selection(buildingId: c.id)).firstWhere((a) => a.id == 'upgrade');
      expect(up.blocked, 'Needs 10 people (4)');
    });
  });

  group('what the panel says', () {
    test('a city: rank, free city tiles, people and the bonus of its countryside', () {
      final c = city(5, 5, level: 2) as CityCenter;
      final s = world(testMap(), [], buildings: [c, bld(BuildingType.library, 6, 5)]);
      expect(CityFacts.lines(s, c), [
        'Village · Lv 2',
        'City tiles: 11 free of 13',
        'People 4 · Town needs 10',
        'Countryside +5 % (max 20 %)',
      ]);
    });

    test('a farm says whose countryside it is, an old one off its place that it is legacy', () {
      final out = bld(BuildingType.farm, 9, 5), legacy = bld(BuildingType.farm, 6, 5);
      final s = world(testMap(), [], buildings: [city(5, 5, level: 3), out, legacy]);
      final name = CityArea.of(s).nameOf(s.buildings.first.id);
      expect(BuildingInfo.placeNote(s, out), 'Countryside of $name: +10 %');
      expect(BuildingInfo.placeNote(s, legacy), startsWith('Legacy'));
    });

    test('a plain tile says to which city it belongs', () {
      final s = world(testMap(), [], buildings: [city(5, 5), city(16, 16, owner: 'ai_player')]);
      final area = CityArea.of(s);
      expect(ActionPanel3D.zoneLine(s, const Position(x: 6, y: 5)), contains('City tile of ${area.nameOf(s.buildings.first.id)}'));
      expect(ActionPanel3D.zoneLine(s, const Position(x: 16, y: 15)), contains("another player's city"));
      expect(ActionPanel3D.zoneLine(s, const Position(x: 9, y: 5)), startsWith('Countryside of'));
      expect(ActionPanel3D.zoneLine(s, const Position(x: 11, y: 11)), isNull);
    });
  });

  group('the city tiles on the map', () {
    test('shown for a builder or a city, with the free tiles; not for a soldier', () {
      final architect = unitAt(UnitType.architect, 12, 12, id: 'a');
      final soldier = unitAt(UnitType.soldierTroop, 12, 12, id: 's');
      final s = world(testMap(), [architect, soldier], buildings: [city(5, 5), city(16, 16, owner: 'ai_player')]);
      final z = CityZoneView.of(s, 'player', unit: architect)!;
      expect(z.own.length, 13);
      expect(z.spots.length, 12);
      expect(z.foreign.length, 13);
      expect(z.countryside.contains(const Position(x: 9, y: 5)), isTrue);
      expect(CityZoneView.of(s, 'player', unit: soldier), isNull);
    });

    test('while a tile is picked for a building, only the tiles it may stand on', () {
      final s = world(testMap(), [], buildings: [city(5, 5), bld(BuildingType.university, 6, 5)]);
      // The village has its university: no tile for a second.
      expect(CityZoneView.of(s, 'player', pickFor: BuildingType.university)!.spots, isEmpty);
      expect(CityZoneView.of(s, 'player', pickFor: BuildingType.library)!.spots, isNotEmpty);
    });
  });
}
