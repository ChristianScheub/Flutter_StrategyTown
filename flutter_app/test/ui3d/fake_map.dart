import 'package:flutter_city_frontend/ui3d/render/terrain_field.dart';
import 'package:game_core/game_core.dart';
// The capability types only appear in Unit.copyWith's signature; the
// public API does not export them.
// ignore: implementation_imports
import 'package:game_core/src/models/units/capabilities/building_capability.dart';
// ignore: implementation_imports
import 'package:game_core/src/models/units/capabilities/combat_capability.dart';
// ignore: implementation_imports
import 'package:game_core/src/models/units/capabilities/harvesting_capability.dart';

/// A small hand made map for tests: everything is grass unless set.
class FakeMap {
  final Map<(int, int), TileType> types = {};
  final Map<(int, int), ResourceType> resources = {};
  TileType fill;

  FakeMap({this.fill = TileType.grass});

  void set(int x, int y, TileType t) => types[(x, y)] = t;

  Tile tileAt(int x, int y) => Tile(
        position: Position(x: x, y: y),
        type: types[(x, y)] ?? fill,
        resourceType: resources[(x, y)],
      );

  TerrainField get field => TerrainField(tileAt);
}

/// A plain unit for tests (made without the game's factories and ids).
class TestUnit extends Unit {
  const TestUnit({
    required super.id,
    required super.position,
    required super.ownerID,
    super.type = UnitType.settler,
    super.maxActions = 2,
    super.actionsLeft = 2,
    super.halfPoint,
    this.hp,
  });

  /// Health for tests (null: full).
  final int? hp;

  @override
  int get currentHealth => hp ?? maxHealth;

  @override
  Unit copyWith({
    String? id,
    Position? position,
    int? actionsLeft,
    bool? halfPoint,
    bool? isSelected,
    CombatCapability? combatCapability,
    HarvestingCapability? harvestingCapability,
    BuildingCapability? buildingCapability,
    String? ownerID,
    int? creationTurn,
    bool? hasBuiltSomething,
  }) =>
      TestUnit(
        id: id ?? this.id,
        position: position ?? this.position,
        ownerID: ownerID ?? this.ownerID,
        type: type,
        actionsLeft: actionsLeft ?? this.actionsLeft,
        halfPoint: halfPoint ?? this.halfPoint,
        hp: hp,
      );
}
