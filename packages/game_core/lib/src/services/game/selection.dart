import 'package:equatable/equatable.dart';
import 'package:riverpod/riverpod.dart';
import 'package:game_core/src/models/buildings/building.dart';
import 'package:game_core/src/models/game/game_state.dart';
import 'package:game_core/src/models/map/position.dart';
import 'package:game_core/src/models/map/tile.dart';
import 'package:game_core/src/models/units/unit.dart';
import 'package:game_core/src/services/game/game_state_notifier.dart';

/// What the player currently has selected. This is interaction state, not
/// game state: it is not saved, not part of rule evaluation, and different
/// clients of the same game can have different selections.
class Selection extends Equatable {
  final String? unitId;
  final String? buildingId;
  final Position? tile;
  final BuildingType? buildingToBuild;
  final UnitType? unitToTrain;

  const Selection({
    this.unitId,
    this.buildingId,
    this.tile,
    this.buildingToBuild,
    this.unitToTrain,
  });

  static const Selection none = Selection();

  Selection withUnit(String id) => Selection(unitId: id);
  Selection withBuilding(String id) => Selection(buildingId: id);
  Selection withTile(Position position) => Selection(tile: position);

  /// Choosing what to build keeps the selected unit.
  Selection withBuildingToBuild(BuildingType type) =>
      Selection(unitId: unitId, buildingToBuild: type);

  /// Choosing what to train keeps the selected building.
  Selection withUnitToTrain(UnitType type) =>
      Selection(buildingId: buildingId, unitToTrain: type);

  Selection withoutBuildingToBuild() => Selection(
        unitId: unitId,
        buildingId: buildingId,
        tile: tile,
        unitToTrain: unitToTrain,
      );

  Selection withoutUnitToTrain() => Selection(
        unitId: unitId,
        buildingId: buildingId,
        tile: tile,
        buildingToBuild: buildingToBuild,
      );

  /// Drops references to units or buildings that no longer exist.
  Selection prunedFor(GameState state) {
    final unitExists = unitId != null && state.units.any((u) => u.id == unitId);
    final buildingExists =
        buildingId != null && state.buildings.any((b) => b.id == buildingId);
    if ((unitId == null || unitExists) && (buildingId == null || buildingExists)) {
      return this;
    }
    return Selection(
      unitId: unitExists ? unitId : null,
      buildingId: buildingExists ? buildingId : null,
      tile: tile,
      buildingToBuild: buildingToBuild,
      unitToTrain: unitToTrain,
    );
  }

  @override
  List<Object?> get props => [unitId, buildingId, tile, buildingToBuild, unitToTrain];
}

class SelectionNotifier extends StateNotifier<Selection> {
  SelectionNotifier() : super(Selection.none);

  void set(Selection selection) => state = selection;
}

final selectionProvider =
    StateNotifierProvider<SelectionNotifier, Selection>((ref) => SelectionNotifier());

/// A [Selection] resolved against a [GameState], for UI code that needs the
/// selected objects themselves rather than only their ids.
class ResolvedSelection {
  final Selection selection;
  final GameState state;

  const ResolvedSelection(this.selection, this.state);

  String? get selectedUnitId => selection.unitId;
  String? get selectedBuildingId => selection.buildingId;
  Position? get selectedTilePosition => selection.tile;
  BuildingType? get buildingToBuild => selection.buildingToBuild;
  UnitType? get unitToTrain => selection.unitToTrain;

  // (with nothing selected there is nothing to look for: the screen asks many times, and a big game has
  // thousands of units and buildings)
  Unit? get selectedUnit =>
      selection.unitId == null ? null : state.units.where((u) => u.id == selection.unitId).firstOrNull;
  Building? get selectedBuilding => selection.buildingId == null
      ? null
      : state.buildings.where((b) => b.id == selection.buildingId).firstOrNull;
  Tile? get selectedTile =>
      selection.tile == null ? null : state.map.getTile(selection.tile!);
}

final resolvedSelectionProvider = Provider<ResolvedSelection>(
  (ref) => ResolvedSelection(ref.watch(selectionProvider), ref.watch(gameStateProvider)),
);
