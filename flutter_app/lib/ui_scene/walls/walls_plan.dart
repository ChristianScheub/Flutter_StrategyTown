import 'dart:math' as math;

import 'package:game_core/game_core.dart';

import '../models/objects/objects_plan.dart';

/// Pure logic of the walls layer (no engine): which wall pieces a wall tile is
/// built from, given the walls next to it.
///
/// A piece model runs along +x of its own frame. `quarterTurns` turns it about
/// the vertical axis in steps of 90 degrees (counter-clockwise seen from above:
/// 0 = towards east, +x; 1 = north, -y; 2 = west; 3 = south, +y). A diagonal
/// piece is turned by 45 degrees more. `reach` is how far the piece runs from
/// the tile centre (a model is half a tile long; the layer stretches it).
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
  final bool diagonal;
  final double reach;
  const WallPiece(this.kind, [this.quarterTurns = 0, this.diagonal = false, this.reach = half]);

  static const double half = 0.5;

  /// The turn about the vertical axis in radians.
  double get angle => quarterTurns * math.pi / 2 + (diagonal ? math.pi / 4 : 0);

  @override
  bool operator ==(Object other) =>
      other is WallPiece &&
      other.kind == kind &&
      other.quarterTurns == quarterTurns &&
      other.diagonal == diagonal &&
      other.reach == reach;

  @override
  int get hashCode => Object.hash(kind, quarterTurns, diagonal, reach);

  @override
  String toString() => '${kind.name}@$quarterTurns${diagonal ? 'd' : ''}';
}

/// A wall tile as the layer needs it.
class WallTile {
  final String id;
  final int x;
  final int y;
  final String ownerId;
  final bool own;
  final bool dimmed;

  /// The sides and corners where the wall goes on (bits of [WallPlan]).
  final int mask;

  /// Those of [mask] that lead to a tower (or city centre, fortress), not to a wall.
  final int towers;

  /// The era the wall is drawn in (see `BuildingEras`); null: unknown, the base model.
  final int? era;

  const WallTile({
    required this.id,
    required this.x,
    required this.y,
    required this.ownerId,
    required this.own,
    required this.dimmed,
    required this.mask,
    this.towers = 0,
    this.era,
  });
}

class WallPlan {
  const WallPlan._();

  /// Bits of a neighbour mask. Tile `y` grows towards the viewer (south).
  static const int east = 1, north = 2, west = 4, south = 8;
  static const int northEast = 16, northWest = 32, southWest = 64, southEast = 128;

  /// The neighbour offsets in the order of the bits: the four sides (in the order
  /// of the quarter turns), then the four corners (45 degrees further).
  static const List<(int, int)> sides = [(1, 0), (0, -1), (-1, 0), (0, 1), (1, -1), (-1, -1), (-1, 1), (1, 1)];

  /// What a wall is joined to besides walls (as the classic 3D map does).
  static bool joinsTower(BuildingType t) =>
      t == BuildingType.defensiveTower ||
      t == BuildingType.flakTower ||
      t == BuildingType.fortress ||
      t == BuildingType.cityCenter;

  /// How far an arm runs: to the tile edge or corner it shares with the next
  /// wall, or on into the body of a tower on the neighbour tile.
  static double reachOf(int bit, {bool tower = false}) {
    final diagonal = bit >= 4;
    if (tower) return diagonal ? 1.14 : 0.75;
    return diagonal ? math.sqrt2 / 2 : WallPiece.half;
  }

  /// The pieces of a wall tile with the neighbour [mask] (the bits above), of
  /// which [towers] lead to a tower:
  /// - no neighbour: a post;
  /// - one wall on a side: an end piece pointing to it;
  /// - two walls on opposite sides: one straight segment (no post);
  /// - any other: a post and an arm towards each neighbour.
  static List<WallPiece> piecesFor(int mask, {int towers = 0}) {
    final bits = [for (var i = 0; i < 8; i++) if (mask & (1 << i) != 0) i];
    if (bits.isEmpty) return const [WallPiece(WallPieceKind.post)];
    if (towers == 0) {
      if (bits.length == 1 && bits.first < 4) return [WallPiece(WallPieceKind.end, bits.first)];
      if (mask == east + west) return const [WallPiece(WallPieceKind.straight, 0)];
      if (mask == north + south) return const [WallPiece(WallPieceKind.straight, 1)];
    }
    return [
      const WallPiece(WallPieceKind.post),
      for (final i in bits)
        WallPiece(WallPieceKind.arm, i % 4, i >= 4, reachOf(i, tower: towers & (1 << i) != 0)),
    ];
  }

  /// The neighbour mask of the wall at ([x], [y]) of [owner]; [ownerAt] says
  /// who owns the wall or tower on a tile (null: none). A corner only counts if
  /// the two tiles beside it do not join already.
  static int maskAt(int x, int y, String owner, String? Function(int x, int y) ownerAt) {
    bool at(int dx, int dy) => ownerAt(x + dx, y + dy) == owner;
    var mask = 0;
    for (var i = 0; i < 8; i++) {
      final (dx, dy) = sides[i];
      if (!at(dx, dy)) continue;
      if (i >= 4 && (at(dx, 0) || at(0, dy))) continue;
      mask |= 1 << i;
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
    int Function(Building b)? eraOf,
  }) {
    final walls = [
      for (final b in buildings)
        if (b.type == BuildingType.wall) b,
    ];
    final enemyWalls = [
      for (final b in enemyBuildings)
        if (b.type == BuildingType.wall) b,
    ];
    final owners = <(int, int), String>{};
    final towerAt = <(int, int)>{};
    for (final b in [...buildings, ...enemyBuildings]) {
      final tower = joinsTower(b.type);
      if (!tower && b.type != BuildingType.wall) continue;
      owners[(b.position.x, b.position.y)] = b.ownerID;
      if (tower) towerAt.add((b.position.x, b.position.y));
    }
    final sel = ObjectsSelection.select(
      buildings: walls,
      enemyBuildings: enemyWalls,
      units: const [],
      enemyUnits: const [],
      center: center,
      radius: radius,
      inSight: inSight,
      explored: explored,
      eraOf: eraOf,
    );
    return [
      for (final v in sel.buildings)
        _tile(v, maskAt(v.x, v.y, v.ownerId, (x, y) => owners[(x, y)]), towerAt),
    ];
  }

  static WallTile _tile(BuildingView v, int mask, Set<(int, int)> towerAt) {
    var towers = 0;
    for (var i = 0; i < 8; i++) {
      final (dx, dy) = sides[i];
      if (mask & (1 << i) != 0 && towerAt.contains((v.x + dx, v.y + dy))) towers |= 1 << i;
    }
    return WallTile(
      id: v.id,
      x: v.x,
      y: v.y,
      ownerId: v.ownerId,
      own: v.own,
      dimmed: v.dimmed,
      mask: mask,
      towers: towers,
      era: v.era,
    );
  }
}
