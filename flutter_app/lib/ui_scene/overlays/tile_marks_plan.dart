import 'dart:typed_data';

import 'package:game_core/game_core.dart' show Position;

/// The pure part of the tile marks: which tiles get which mark, when the marks
/// have to be rebuilt, and the vertices and indices of the quads that lie on the
/// ground. No GPU here; [TileMarksLayer] turns the result into scene nodes.

/// The kinds of marks. Each kind is one mesh and one material.
enum TileMarkKind {
  /// Tiles a selected unit can move to (green).
  move,

  /// The rim of the tiles a selected unit can move to, as on the classic map.
  moveEdge,

  /// Tiles that can be attacked (red).
  attack,

  /// The selected tile: a ring (yellow).
  selection,

  /// The outline round the plan frame (pale).
  frame,
}

/// The height of the ground at a world point. The layer passes
/// `TerrainHeight.at` bound to the map; tests pass a plain function.
typedef GroundHeight = double Function(double x, double z);

/// An inclusive rectangle of tiles, as plain numbers.
class MarkRect {
  final int minX, minY, maxX, maxY;

  const MarkRect(this.minX, this.minY, this.maxX, this.maxY);

  @override
  bool operator ==(Object other) =>
      other is MarkRect && other.minX == minX && other.minY == minY && other.maxX == maxX && other.maxY == maxY;

  @override
  int get hashCode => Object.hash(minX, minY, maxX, maxY);

  @override
  String toString() => 'MarkRect($minX, $minY .. $maxX, $maxY)';
}

/// Vertices (three floats each) and triangle indices of one mesh. Empty when
/// there is nothing to draw.
class TileMarkMesh {
  final Float32List positions;
  final Float32List normals;
  final List<int> indices;

  const TileMarkMesh(this.positions, this.normals, this.indices);

  static final TileMarkMesh empty = TileMarkMesh(Float32List(0), Float32List(0), const []);

  bool get isEmpty => indices.isEmpty;

  int get vertexCount => positions.length ~/ 3;
}

/// What is to be drawn this frame, reduced to the tiles within the view. Two
/// snapshots are equal when the meshes built from them would be equal, so the
/// layer rebuilds only when a snapshot differs from the one shown.
class TileMarkSnapshot {
  final Set<Position> moves;
  final Set<Position> attacks;

  /// The selected tile, or null (also when it is outside the view).
  final Position? selection;

  /// The other tiles of a gathered group, each with a ring like the selection.
  final Set<Position> grouped;

  /// The frame rectangle, or null (also when it does not touch the view).
  final MarkRect? frame;

  /// Identifies the ground: the same tiles with another seed or scenario have
  /// other heights, so a change of this key rebuilds the marks.
  final Object? groundKey;

  const TileMarkSnapshot._({
    required this.moves,
    required this.attacks,
    required this.selection,
    required this.grouped,
    required this.frame,
    required this.groundKey,
  });

  /// Keeps the marks within [viewRadius] (Euclidean, in tiles) of [centre]. The
  /// frame is kept when its rectangle touches the square of the view.
  factory TileMarkSnapshot.of({
    required Iterable<Position> moves,
    Iterable<Position>? attacks,
    Position? selection,
    Iterable<Position>? grouped,
    MarkRect? frame,
    required Position centre,
    required double viewRadius,
    Object? groundKey,
  }) {
    final cx = centre.x.toDouble();
    final cy = centre.y.toDouble();
    final keptFrame = frame == null || !_touchesSquare(frame, cx, cy, viewRadius) ? null : frame;
    return TileMarkSnapshot._(
      moves: _inView(moves, centre, viewRadius),
      attacks: _inView(attacks ?? const <Position>[], centre, viewRadius),
      selection: selection != null && inView(selection, centre, viewRadius) ? selection : null,
      grouped: _inView(grouped ?? const <Position>[], centre, viewRadius),
      frame: keptFrame,
      groundKey: groundKey,
    );
  }

  /// Whether [p] lies within [radius] tiles of [centre].
  static bool inView(Position p, Position centre, double radius) {
    final dx = (p.x - centre.x).toDouble();
    final dy = (p.y - centre.y).toDouble();
    return dx * dx + dy * dy <= radius * radius;
  }

  static Set<Position> _inView(Iterable<Position> tiles, Position centre, double radius) {
    final out = <Position>{};
    for (final p in tiles) {
      if (inView(p, centre, radius)) out.add(p);
    }
    return out;
  }

  static bool _touchesSquare(MarkRect r, double cx, double cy, double radius) =>
      r.minX <= cx + radius && r.maxX >= cx - radius && r.minY <= cy + radius && r.maxY >= cy - radius;

  @override
  bool operator ==(Object other) =>
      other is TileMarkSnapshot &&
      _sameTiles(moves, other.moves) &&
      _sameTiles(attacks, other.attacks) &&
      selection == other.selection &&
      _sameTiles(grouped, other.grouped) &&
      frame == other.frame &&
      groundKey == other.groundKey;

  @override
  int get hashCode => Object.hash(moves.length, attacks.length, selection, grouped.length, frame, groundKey);

  static bool _sameTiles(Set<Position> a, Set<Position> b) => a.length == b.length && a.every(b.contains);
}

/// Builds the meshes of the marks. Heights come from [GroundHeight] and each
/// vertex is lifted by [TileMarksPlan.lift] so the marks do not z-fight with the
/// ground.
class TileMarksPlan {
  TileMarksPlan._();

  /// How far a mark lies above the ground (world units).
  static const double lift = 0.03;

  /// How far a filled mark is kept inside its tile (per side).
  static const double markInset = 0.12;

  /// Width of the selection ring and of the frame outline (world units).
  static const double ringWidth = 0.08;
  static const double moveEdgeWidth = 0.04;
  static const double frameWidth = 0.1;

  /// Longest piece of a quad edge: the ground is sampled at least this often.
  static const double sampleStep = 1.0;

  /// The mesh of [kind] for [snapshot].
  static TileMarkMesh meshFor(TileMarkKind kind, TileMarkSnapshot snapshot, GroundHeight ground) {
    switch (kind) {
      case TileMarkKind.move:
        return fillTiles(snapshot.moves, ground);
      case TileMarkKind.moveEdge:
        // (a tile that can also be attacked shows the attack alone: a green rim would flash out under it)
        return rings(snapshot.moves.difference(snapshot.attacks), moveEdgeWidth, ground);
      case TileMarkKind.attack:
        return fillTiles(snapshot.attacks, ground);
      case TileMarkKind.selection:
        final tiles = {?snapshot.selection, ...snapshot.grouped};
        return tiles.isEmpty ? TileMarkMesh.empty : selectionRings(tiles, ground);
      case TileMarkKind.frame:
        final f = snapshot.frame;
        return f == null ? TileMarkMesh.empty : frameOutline(f, ground);
    }
  }

  /// A filled quad on each tile of [tiles].
  static TileMarkMesh fillTiles(Iterable<Position> tiles, GroundHeight ground) {
    final b = _MeshBuilder(ground);
    final h = 0.5 - markInset;
    for (final p in tiles) {
      b.fillRect(p.x - h, p.y - h, p.x + h, p.y + h);
    }
    return b.build();
  }

  /// A band of width [width] just inside the edges of the mark on each tile of [tiles].
  static TileMarkMesh rings(Iterable<Position> tiles, double width, GroundHeight ground) {
    final b = _MeshBuilder(ground);
    final h = 0.5 - markInset;
    for (final p in tiles) {
      b.ring(p.x - h, p.y - h, p.x + h, p.y + h, width);
    }
    return b.build();
  }

  /// A ring just inside the edges of the tile [p].
  static TileMarkMesh selectionRing(Position p, GroundHeight ground) => selectionRings([p], ground);

  /// A ring just inside the edges of each tile of [tiles].
  static TileMarkMesh selectionRings(Iterable<Position> tiles, GroundHeight ground) {
    final b = _MeshBuilder(ground);
    final h = 0.5 - markInset;
    for (final p in tiles) {
      b.ring(p.x - h, p.y - h, p.x + h, p.y + h, ringWidth);
    }
    return b.build();
  }

  /// A ring just inside the outer edges of the tiles of [rect].
  static TileMarkMesh frameOutline(MarkRect rect, GroundHeight ground) {
    final b = _MeshBuilder(ground);
    b.ring(rect.minX - 0.5, rect.minY - 0.5, rect.maxX + 0.5, rect.maxY + 0.5, frameWidth);
    return b.build();
  }
}

/// Collects the quads of one mesh. Each rectangle is cut into cells of at most
/// [TileMarksPlan.sampleStep] so that the ground is sampled along it.
class _MeshBuilder {
  final GroundHeight ground;
  final List<double> _pos = [];
  final List<int> _indices = [];
  int _vertices = 0;

  _MeshBuilder(this.ground);

  /// A flat (upward-facing) rectangle on the ground.
  void fillRect(double x0, double z0, double x1, double z1) {
    if (x1 <= x0 || z1 <= z0) return;
    final xs = _steps(x0, x1);
    final zs = _steps(z0, z1);
    final base = _vertices;
    for (final z in zs) {
      for (final x in xs) {
        _pos
          ..add(x)
          ..add(ground(x, z) + TileMarksPlan.lift)
          ..add(z);
        _vertices++;
      }
    }
    final nx = xs.length;
    for (var j = 0; j < zs.length - 1; j++) {
      for (var i = 0; i < nx - 1; i++) {
        final a = base + j * nx + i;
        final c = a + nx;
        // Counter-clockwise seen from above (normal +y).
        _indices
          ..add(a)
          ..add(c)
          ..add(a + 1)
          ..add(a + 1)
          ..add(c)
          ..add(c + 1);
      }
    }
  }

  /// A rectangular band of width [w] just inside the edges of the rectangle.
  void ring(double x0, double z0, double x1, double z1, double w) {
    fillRect(x0, z0, x1, z0 + w);
    fillRect(x0, z1 - w, x1, z1);
    fillRect(x0, z0 + w, x0 + w, z1 - w);
    fillRect(x1 - w, z0 + w, x1, z1 - w);
  }

  TileMarkMesh build() {
    if (_indices.isEmpty) return TileMarkMesh.empty;
    final positions = Float32List.fromList(_pos);
    final normals = Float32List(_vertices * 3);
    for (var i = 1; i < normals.length; i += 3) {
      normals[i] = 1;
    }
    return TileMarkMesh(positions, normals, List<int>.of(_indices));
  }

  /// Positions from [a] to [b] with at most one sample step between them.
  static List<double> _steps(double a, double b) {
    final n = ((b - a) / TileMarksPlan.sampleStep).ceil().clamp(1, 1 << 20);
    return [for (var i = 0; i <= n; i++) a + (b - a) * i / n];
  }
}
