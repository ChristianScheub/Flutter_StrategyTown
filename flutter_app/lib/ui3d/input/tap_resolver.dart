import 'package:game_core/game_core.dart';

/// What a tap on the map asks for.
sealed class MapTap {
  const MapTap();
}

/// Select the tile (also: move or attack there with the selected unit).
class TapTile extends MapTap {
  final Position position;
  const TapTile(this.position);

  @override
  bool operator ==(Object other) => other is TapTile && other.position == position;
  @override
  int get hashCode => position.hashCode;
  @override
  String toString() => 'TapTile($position)';
}

class TapUnit extends MapTap {
  final String id;
  const TapUnit(this.id);

  @override
  bool operator ==(Object other) => other is TapUnit && other.id == id;
  @override
  int get hashCode => id.hashCode;
  @override
  String toString() => 'TapUnit($id)';
}

class TapBuilding extends MapTap {
  final String id;
  const TapBuilding(this.id);

  @override
  bool operator ==(Object other) => other is TapBuilding && other.id == id;
  @override
  int get hashCode => id.hashCode;
  @override
  String toString() => 'TapBuilding($id)';
}

/// Several of my things stand here: let the player choose.
class ChooseAt extends MapTap {
  final Position position;
  const ChooseAt(this.position);

  @override
  bool operator ==(Object other) => other is ChooseAt && other.position == position;
  @override
  int get hashCode => position.hashCode;
  @override
  String toString() => 'ChooseAt($position)';
}

enum PickedKind { ownUnit, enemyUnit, ownBuilding, enemyBuilding }

/// A model on the map the tap landed on.
class PickedObject {
  final PickedKind kind;
  final String id;
  final Position position;

  const PickedObject(this.kind, this.id, this.position);

  @override
  String toString() => 'PickedObject($kind, $id, $position)';
}

/// Turns a tap into one of the commands of the map: my things are selected, the opponent's are targets (a tile tap),
/// a selected unit that can move onto my building or boat goes there, and
/// several of my things on one tile ask which one is meant.
class TapResolver {
  final List<Unit> units;
  final List<Building> buildings;
  final List<Unit> enemyUnits;
  final List<Building> enemyBuildings;
  final String? selectedUnitId;
  final List<Position> validMoves;

  /// A destination is being picked ("Send to…"): every tap means its tile, and nothing asks which thing there is meant.
  final bool picksTile;

  /// Whether a tap on an own thing there is meant for the selected troop: an own ship it can be sent to board, farther than it
  /// moves. Asked only for a tap.
  final bool Function(Position at)? boards;

  /// Whether a tap on the own things there adds them to a group (or takes them out): then nothing asks which of them is
  /// meant, all of its fighters are.
  final bool Function(Position at)? gathers;

  const TapResolver({
    required this.units,
    required this.buildings,
    this.enemyUnits = const [],
    this.enemyBuildings = const [],
    this.selectedUnitId,
    this.validMoves = const [],
    this.picksTile = false,
    this.boards,
    this.gathers,
  });

  /// My buildings and units on [p] (what the choice dialog lists).
  int ownObjectsAt(Position p) =>
      buildings.where((b) => b.position == p).length + units.where((u) => u.position == p).length;

  /// Several own things on [p]: the choice between them, unless a tap there gathers.
  MapTap _several(Position p) => (gathers?.call(p) ?? false) ? TapTile(p) : ChooseAt(p);

  /// [object] is the model hit (if any), [tile] the tile below the tap.
  MapTap resolve({PickedObject? object, required Position tile}) {
    if (picksTile) return TapTile(object?.position ?? tile);
    if (object == null) {
      // A unit or building covers its whole tile: a tap anywhere on that
      // tile reaches it.
      final mine = units.where((u) => u.position == tile).toList();
      if (mine.isNotEmpty) {
        final top = mine.firstWhere((u) => !u.isAir, orElse: () => mine.first);
        object = PickedObject(PickedKind.ownUnit, top.id, tile);
      } else if (enemyUnits.any((u) => u.position == tile)) {
        object = PickedObject(PickedKind.enemyUnit, '', tile);
      } else {
        final b = buildings.where((b) => b.position == tile).firstOrNull;
        if (b != null) {
          object = PickedObject(PickedKind.ownBuilding, b.id, tile);
        } else if (enemyBuildings.any((b) => b.position == tile)) {
          object = PickedObject(PickedKind.enemyBuilding, '', tile);
        }
      }
    }
    if (object == null) {
      return ownObjectsAt(tile) > 1 ? _several(tile) : TapTile(tile);
    }
    final p = object.position;
    // A tall model (a tower, a house, a unit in front) covers the tiles
    // behind it. With a unit selected, the ground under the finger is what
    // counts when the unit can go there; the opponent's things stay targets.
    if (selectedUnitId != null &&
        p != tile &&
        object.kind != PickedKind.enemyUnit &&
        object.kind != PickedKind.enemyBuilding &&
        object.id != selectedUnitId &&
        validMoves.contains(tile)) {
      return TapTile(tile);
    }
    switch (object.kind) {
      case PickedKind.enemyUnit:
      case PickedKind.enemyBuilding:
        return TapTile(p);
      case PickedKind.ownUnit:
        // A selected land unit next to my boat boards it.
        if (selectedUnitId != null && selectedUnitId != object.id && (validMoves.contains(p) || (boards?.call(p) ?? false))) {
          return TapTile(p);
        }
        return ownObjectsAt(p) > 1 ? _several(p) : TapUnit(object.id);
      case PickedKind.ownBuilding:
        // A selected unit that can walk here moves onto the building.
        if (selectedUnitId != null && validMoves.contains(p)) return TapTile(p);
        return ownObjectsAt(p) > 1 ? _several(p) : TapBuilding(object.id);
    }
  }
}
