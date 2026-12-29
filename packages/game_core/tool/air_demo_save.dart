import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:game_ai/internals.dart';

/// Builds a save for trying out the air units by hand: takes tool/saves/benchmark_unbesiegbar.json,
/// gives the human player every technology, an airfield with a fighter, a bomber and a
/// transport plane, and puts an enemy flak tower and fighter nearby.
/// Usage: dart run tool/air_demo_save.dart > tool/saves/air_demo.json
void main() {
  CentralAi.install();
  final json = jsonDecode(File('tool/saves/benchmark_unbesiegbar.json').readAsStringSync());
  var s = GameState.fromJson(json as Map<String, dynamic>);
  const me = 'human_player_1';
  const them = 'ai_player_1';
  final city = s.buildings.firstWhere((b) => b.ownerID == me && b.type == BuildingType.cityCenter).position;

  Position free(int from) {
    for (var d = from; d < 12; d++) {
      for (var dx = -d; dx <= d; dx++) {
        for (final dy in {d - dx.abs(), -(d - dx.abs())}) {
          final p = Position(x: city.x + dx, y: city.y + dy);
          final t = s.map.getTile(p);
          if (t.canBuildOn && !s.buildings.any((b) => b.position == p)) return p;
        }
      }
    }
    throw StateError('no free tile');
  }

  final field = free(2);
  final playerBuildings = [...s.buildings, Building.create(BuildingType.airfield, field, ownerID: me)];
  s = s.copyWith(buildings: playerBuildings);
  final flakAt = Position(x: field.x + 5, y: field.y - 3);
  final enemyAt = Position(x: field.x + 4, y: field.y + 1);
  s = s.copyWith(
    buildings: [
      ...s.buildings,
      Building.create(BuildingType.flakTower, flakAt, ownerID: them),
    ],
    units: [
      ...s.units,
      UnitFactory.createUnit(UnitType.fighter, field, ownerID: me),
      UnitFactory.createUnit(UnitType.bomber, field, ownerID: me),
      UnitFactory.createUnit(UnitType.transportPlane, field, ownerID: me),
      UnitFactory.createUnit(UnitType.scoutPlane, field, ownerID: me),
      UnitFactory.createUnit(UnitType.paratrooper, Position(x: field.x + 1, y: field.y), ownerID: me),
      UnitFactory.createUnit(UnitType.fighter, enemyAt, ownerID: them),
      UnitFactory.createUnit(UnitType.musketeer, Position(x: field.x + 3, y: field.y + 2), ownerID: them),
    ],
    research: {
      ...s.research,
      me: PlayerResearch(completed: TechTree.standard.technologies.map((t) => t.id).toSet()),
    },
  );
  print(jsonEncode(s.toJson()));
}
