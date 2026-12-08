import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

/// The tiles a player has already seen: everything within [radius] of one of
/// its buildings or units, now or earlier. It only exists in the screen (the
/// game has no fog of war), and it starts again when a game is started or
/// loaded.
class ExploredArea {
  static const int radius = 12;

  final Set<int> _tiles = {};
  final Set<int> _anchors = {};
  int minX = 0, maxX = 0, minY = 0, maxY = 0;

  static int _key(int x, int y) => (x + 5000) * 10001 + (y + 5000);
  static Position _position(int key) => Position(x: key ~/ 10001 - 5000, y: key % 10001 - 5000);

  int get count => _tiles.length;
  bool contains(Position p) => _tiles.contains(_key(p.x, p.y));
  Iterable<Position> get tiles => _tiles.map(_position);

  void clear() {
    _tiles.clear();
    _anchors.clear();
    minX = maxX = minY = maxY = 0;
  }

  void _from(Position p) {
    if (!_anchors.add(_key(p.x, p.y))) return;
    for (var dx = -radius; dx <= radius; dx++) {
      final room = radius - dx.abs();
      for (var dy = -room; dy <= room; dy++) {
        final x = p.x + dx, y = p.y + dy;
        if (_tiles.isEmpty) {
          minX = maxX = x;
          minY = maxY = y;
        }
        _tiles.add(_key(x, y));
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }

  /// Adds what [player] sees from where its buildings and units stand now.
  void see(GameState state, String player) {
    for (final b in state.buildings) {
      if (b.ownerID == player) _from(b.position);
    }
    for (final u in state.units) {
      if (u.ownerID == player) _from(u.position);
    }
  }

  /// What has been seen, as the places it was seen from (small enough to save).
  List<int> toJson() => _anchors.toList();

  /// Takes the places saved by [toJson] and sees from them again.
  void restore(List<int> anchors) {
    for (final key in anchors) {
      _from(_position(key));
    }
  }
}

/// A small map in the corner: the known world, where my things stand, where
/// the opponents' known buildings are, and what the main view shows. Tap or
/// drag to move the view.
class MiniMap extends StatelessWidget {
  static const double size = 150;

  final TileMap map;
  final ExploredArea explored;
  final List<Building> myBuildings;
  final List<Unit> myUnits;
  final List<Building> enemyBuildings;
  final Position camera;

  /// How many tiles the main view shows across and down.
  final double viewTilesX, viewTilesY;
  final ValueChanged<Position> onJump;

  const MiniMap({
    super.key,
    required this.map,
    required this.explored,
    required this.myBuildings,
    required this.myUnits,
    required this.enemyBuildings,
    required this.camera,
    required this.viewTilesX,
    required this.viewTilesY,
    required this.onJump,
  });

  /// The part of the world the mini map shows: what is known, and the view.
  Rect get _world {
    var minX = explored.count == 0 ? camera.x - 15 : explored.minX.toDouble();
    var maxX = explored.count == 0 ? camera.x + 15 : explored.maxX.toDouble();
    var minY = explored.count == 0 ? camera.y - 15 : explored.minY.toDouble();
    var maxY = explored.count == 0 ? camera.y + 15 : explored.maxY.toDouble();
    minX = minX < camera.x - viewTilesX / 2 ? minX : camera.x - viewTilesX / 2;
    maxX = maxX > camera.x + viewTilesX / 2 ? maxX : camera.x + viewTilesX / 2;
    minY = minY < camera.y - viewTilesY / 2 ? minY : camera.y - viewTilesY / 2;
    maxY = maxY > camera.y + viewTilesY / 2 ? maxY : camera.y + viewTilesY / 2;
    return Rect.fromLTRB(minX - 1, minY - 1, maxX + 2, maxY + 2);
  }

  Position _at(Offset local, Rect world) {
    final scale = size / (world.width > world.height ? world.width : world.height);
    return Position(
      x: (world.left + local.dx / scale).round(),
      y: (world.top + local.dy / scale).round(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final world = _world;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.75),
        border: Border.all(color: Colors.white70, width: 1.5),
        borderRadius: BorderRadius.circular(6),
      ),
      clipBehavior: Clip.antiAlias,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => onJump(_at(d.localPosition, world)),
        onPanUpdate: (d) => onJump(_at(d.localPosition, world)),
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _MiniMapPainter(
              map: map,
              explored: explored,
              exploredCount: explored.count,
              world: world,
              myBuildings: myBuildings,
              myUnits: myUnits,
              enemyBuildings: enemyBuildings,
              camera: camera,
              viewTilesX: viewTilesX,
              viewTilesY: viewTilesY,
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniMapPainter extends CustomPainter {
  final TileMap map;
  final ExploredArea explored;
  final int exploredCount;
  final Rect world;
  final List<Building> myBuildings;
  final List<Unit> myUnits;
  final List<Building> enemyBuildings;
  final Position camera;
  final double viewTilesX, viewTilesY;

  _MiniMapPainter({
    required this.map,
    required this.explored,
    required this.exploredCount,
    required this.world,
    required this.myBuildings,
    required this.myUnits,
    required this.enemyBuildings,
    required this.camera,
    required this.viewTilesX,
    required this.viewTilesY,
  });

  static const _terrain = {
    TileType.grass: Color(0xFF81C784),
    TileType.forest: Color(0xFF2E7D32),
    TileType.water: Color(0xFF42A5F5),
    TileType.mountain: Color(0xFF757575),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final longest = world.width > world.height ? world.width : world.height;
    final scale = size.width / longest;
    final cell = scale < 1 ? 1.0 : scale; // never thinner than a pixel
    final paint = Paint();

    Rect rect(double x, double y, double w) =>
        Rect.fromLTWH((x - world.left) * scale, (y - world.top) * scale, w, w);

    for (final p in explored.tiles) {
      paint.color = _terrain[map.getTile(p).type] ?? Colors.black;
      canvas.drawRect(rect(p.x.toDouble(), p.y.toDouble(), cell), paint);
    }
    // Opponents' buildings in the known world
    paint.color = Colors.redAccent;
    for (final b in enemyBuildings) {
      if (!explored.contains(b.position)) continue;
      final big = b.type == BuildingType.cityCenter;
      canvas.drawRect(rect(b.position.x.toDouble(), b.position.y.toDouble(), big ? cell * 3 : cell * 1.6), paint);
    }
    paint.color = Colors.blue.shade900;
    for (final b in myBuildings) {
      final big = b.type == BuildingType.cityCenter;
      canvas.drawRect(rect(b.position.x.toDouble(), b.position.y.toDouble(), big ? cell * 3 : cell * 1.6), paint);
    }
    paint.color = Colors.white;
    for (final u in myUnits) {
      canvas.drawRect(rect(u.position.x.toDouble(), u.position.y.toDouble(), cell * 1.4), paint);
    }
    // What the main view shows
    final view = Rect.fromLTWH(
      (camera.x - viewTilesX / 2 - world.left) * scale,
      (camera.y - viewTilesY / 2 - world.top) * scale,
      viewTilesX * scale,
      viewTilesY * scale,
    );
    canvas.drawRect(
        view,
        Paint()
          ..color = Colors.yellowAccent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
  }

  @override
  bool shouldRepaint(covariant _MiniMapPainter old) => true;
}
