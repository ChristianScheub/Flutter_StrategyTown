import 'dart:math' as math;

import 'package:game_core/game_core.dart';

import '../models/objects/objects_plan.dart';

/// Pure logic of the walls layer (no engine): which wall pieces a wall tile is
/// built from, given the walls next to it.
///
/// A piece model runs along +x of its own frame. `quarterTurns` turns it about
/// the vertical axis in steps of 90 degrees (counter-clockwise seen from above:
/// 0 = towards east, +x; 1 = north, -y; 2 = west; 3 = south, +y).
enum WallPieceKind {
  /// A full straight segment, tile edge to tile edge.
  straight('wall'),

  /// A half segment from the tile centre to one edge.
  arm('wallArm'),

  /// A squat tower on the tile centre where walls meet.
  post('wallPost'),

  /// The end of a wall: a half segment ending in a small tower on the centre.
  end('wallEnd'),

  /// A gate; chosen by the caller, never by the neighbour pattern.
  gate('wallGate');

  const WallPieceKind(this.modelKind);

  /// The kind the model table is asked for.
  final String modelKind;
}

/// One piece of a wall tile.
class WallPiece {
  final WallPieceKind kind;
  final int quarterTurns;
  const WallPiece(this.kind, [this.quarterTurns = 0]);

  /// The turn about the vertical axis in radians.
  double get angle => quarterTurns * math.pi / 2;

  @override
  bool operator ==(Object other) => other is WallPiece && other.kind == kind && other.quarterTurns == quarterTurns;

  @override
  int get hashCode => Object.hash(kind, quarterTurns);

  @override
  String toString() => '${kind.name}@$quarterTurns';
}

/// A wall tile as the layer needs it.
class WallTile {
  final String id;
  final int x;
  final int y;
  final String ownerId;
  final bool own;
  final bool dimmed;

  /// The sides with a wall of the same owner (bits of [WallPlan]).
  final int mask;

  const WallTile({
    required this.id,
    required this.x,
    required this.y,
    required this.ownerId,
    required this.own,
    required this.dimmed,
    required this.mask,
  });
}

class WallPlan {
  const WallPlan._();

  /// Bits of a neighbour mask. Tile `y` grows towards the viewer (south).
  static const int east = 1, north = 2, west = 4, south = 8;

  /// The neighbour offsets in the order of the bits (and of the quarter turns).
  static const List<(int, int)> sides = [(1, 0), (0, -1), (-1, 0), (0, 1)];

  /// The pieces of a wall tile with the neighbour [mask] (bits [east], [north],
  /// [west], [south]):
  /// - no neighbour: a post;
  /// - one: an end piece pointing to it;
  /// - two on opposite sides: one straight segment (no post);
  /// - any other: a post and an arm towards each neighbour.
  static List<WallPiece> piecesFor(int mask) {
    final m = mask & 15;
    final turns = [for (var i = 0; i < 4; i++) if (m & (1 << i) != 0) i];
    switch (turns.length) {
      case 0:
        return const [WallPiece(WallPieceKind.post)];
      case 1:
        return [WallPiece(WallPieceKind.end, turns.first)];
      case 2:
        if (m == east + west) return const [WallPiece(WallPieceKind.straight, 0)];
        if (m == north + south) return const [WallPiece(WallPieceKind.straight, 1)];
    }
    return [const WallPiece(WallPieceKind.post), for (final t in turns) WallPiece(WallPieceKind.arm, t)];
  }

  /// The neighbour mask of the wall at ([x], [y]) of [owner]; [ownerAt] says
  /// who owns the wall on a tile (null: none).
  static int maskAt(int x, int y, String owner, String? Function(int x, int y) ownerAt) {
    var mask = 0;
    for (var i = 0; i < 4; i++) {
      final (dx, dy) = sides[i];
      if (ownerAt(x + dx, y + dy) == owner) mask |= 1 << i;
    }
    return mask;
  }

  /// The walls the map shows now: the fog rules of [ObjectsSelection] (own walls
  /// and every known opponent wall; an opponent wall out of sight is dimmed),
  /// within [radius] tiles of [center]. A wall joins the walls of its own owner
  /// on the four sides, wherever they are (also outside the view).
  static List<WallTile> select({
    required Iterable<Building> buildings,
    required Iterable<Building> enemyBuildings,
    required Position center,
    required double radius,
    bool Function(Position p)? inSight,
    bool Function(Position p)? explored,
  }) {
    final walls = [
      for (final b in buildings)
        if (b.type == BuildingType.wall) b,
    ];
    final enemyWalls = [
      for (final b in enemyBuildings)
        if (b.type == BuildingType.wall) b,
    ];
    final owners = <(int, int), String>{
      for (final b in [...walls, ...enemyWalls]) (b.position.x, b.position.y): b.ownerID,
    };
    final sel = ObjectsSelection.select(
      buildings: walls,
      enemyBuildings: enemyWalls,
      units: const [],
      enemyUnits: const [],
      center: center,
      radius: radius,
      inSight: inSight,
      explored: explored,
    );
    return [
      for (final v in sel.buildings)
        WallTile(
          id: v.id,
          x: v.x,
          y: v.y,
          ownerId: v.ownerId,
          own: v.own,
          dimmed: v.dimmed,
          mask: maskAt(v.x, v.y, v.ownerId, (x, y) => owners[(x, y)]),
        ),
    ];
  }
}
