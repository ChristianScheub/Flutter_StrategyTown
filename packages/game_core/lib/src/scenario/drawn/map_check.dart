import 'dart:typed_data';

import 'package:game_world/game_world.dart';

import '../../models/game/game_setup.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/map/tile_map.dart';
import '../../models/resource/resource.dart';
import '../../models/same_sort.dart';
import '../../rules/city_area.dart';

/// What can be wrong with a drawn map. The app has a sentence for each.
enum MapIssueKind {
  tooFewStarts(blocking: true),
  startNotFree(blocking: true),
  startHemmedIn(blocking: true),
  startNoRoom(blocking: true),
  startCutOff(blocking: true),
  startsTooClose(blocking: true),
  startsNear(blocking: false),
  noWood(blocking: false),
  noStone(blocking: false),
  noFood(blocking: false),
  noIron(blocking: false),
  littleLand(blocking: false);

  const MapIssueKind({required this.blocking});

  /// Whether a game cannot be played on the map with it (else it is only a warning).
  final bool blocking;
}

/// One thing wrong with a drawn map: what, about which start (and which other one), and where to look.
final class MapIssue {
  const MapIssue(this.kind, {this.start, this.other, this.at});

  final MapIssueKind kind;

  /// The number of the start it is about, from 0, and of the second one for a distance.
  final int? start, other;

  /// The tile to jump to.
  final Position? at;

  @override
  String toString() => 'MapIssue(${kind.name}, start: $start, other: $other)';
}

/// Whether a game can be played on a drawn map, and what stands in the way. The same for the editor, for an imported map and
/// for the start of a game.
abstract final class MapCheck {
  static const int minDistance = 10, nearDistance = 20, resourceReach = 10, ironReach = 15;

  /// The least of the 8 tiles round a start that must be walkable.
  static const int minRoom = 4;

  /// How far round a start the first city may build (the core of a new city and the two tiles it fills up from).
  static final int cityReach = CityArea.radiusFor(1) + 2;

  /// Land of at most this many tiles is small to the computer players (`SettleWater.smallLand`).
  static const int littleLandTiles = 600;

  /// What is wrong with [map], the blocking issues first; empty for a good map.
  static List<MapIssue> check(DrawnMap map) {
    final issues = <MapIssue>[];
    final starts = [for (final (x, y) in map.starts) Position(x: x, y: y)];
    if (starts.length < 2) issues.add(const MapIssue(MapIssueKind.tooFewStarts));
    if (starts.isEmpty) return issues;
    final tiles = TileMap.drawn(map, seed: 0);
    // The land is that of the first start a city can stand on (a broken first one would make every other look cut off).
    final first = starts.indexWhere((at) => tiles.getTile(at).canBuildOn);
    final land = first < 0 ? null : _Land(tiles, map, starts[first]);
    for (var i = 0; i < starts.length; i++) {
      final at = starts[i];
      final tile = tiles.getTile(at);
      if (!tile.canBuildOn) {
        issues.add(MapIssue(MapIssueKind.startNotFree, start: i, at: at));
        continue;
      }
      var room = 0;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          if ((dx != 0 || dy != 0) && tiles.isWalkableAt(at.x + dx, at.y + dy)) room++;
        }
      }
      if (room < minRoom) issues.add(MapIssue(MapIssueKind.startHemmedIn, start: i, at: at));
      if (_sites(tiles, at) < CityArea.minSitesFor(1)) issues.add(MapIssue(MapIssueKind.startNoRoom, start: i, at: at));
      if (land != null && !land.contains(at)) issues.add(MapIssue(MapIssueKind.startCutOff, start: i, other: first, at: at));
      // The nearest of the starts before it: one note for a start, not one for every pair.
      int? nearest;
      for (var j = 0; j < i; j++) {
        if (nearest == null || at.manhattanDistance(starts[j]) < at.manhattanDistance(starts[nearest])) nearest = j;
      }
      if (nearest != null) {
        final d = at.manhattanDistance(starts[nearest]);
        if (d < nearDistance) {
          issues.add(MapIssue(d < minDistance ? MapIssueKind.startsTooClose : MapIssueKind.startsNear, start: i, other: nearest, at: at));
        }
      }
      for (final (kind, reach, wanted) in const [
        (MapIssueKind.noWood, resourceReach, ResourceType.wood),
        (MapIssueKind.noStone, resourceReach, ResourceType.stone),
        (MapIssueKind.noFood, resourceReach, ResourceType.food),
        (MapIssueKind.noIron, ironReach, ResourceType.iron),
      ]) {
        if (!_has(tiles, at, reach, wanted)) issues.add(MapIssue(kind, start: i, at: at));
      }
    }
    if (land != null && land.size <= littleLandTiles) issues.add(MapIssue(MapIssueKind.littleLand, at: starts[first]));
    issues.sortSame((a, b) => a.kind.index != b.kind.index ? a.kind.index - b.kind.index : (a.start ?? -1) - (b.start ?? -1));
    return issues;
  }

  /// Whether a game can be played on [map].
  static bool isPlayable(DrawnMap map) => check(map).every((i) => !i.kind.blocking);

  /// The city spacings a game on [map] can be played with: none wider than any two of its start places are apart, or the
  /// player on the farther one could not found its first city (D-24).
  static List<CitySpacing> spacingsFor(DrawnMap map) {
    var least = 1 << 20;
    final starts = map.starts;
    for (var i = 0; i < starts.length; i++) {
      for (var j = i + 1; j < starts.length; j++) {
        final d = (starts[i].$1 - starts[j].$1).abs() + (starts[i].$2 - starts[j].$2).abs();
        if (d < least) least = d;
      }
    }
    return [for (final c in CitySpacing.values) if (c.gap <= least) c];
  }

  /// The city spacing a game on [map] is played with: what its maker chose, as far as [spacingsFor] allows it.
  static CitySpacing citySpacing(DrawnMap map) => spacingsFor(map).lastWhere((c) => c.gap <= map.cityGap);

  /// Whether land within [reach] steps of [at] holds [wanted] (the fish of the water do not count as food for a new city).
  static bool _has(TileMap tiles, Position at, int reach, ResourceType wanted) {
    for (var dy = -reach; dy <= reach; dy++) {
      for (var dx = -(reach - dy.abs()); dx <= reach - dy.abs(); dx++) {
        final tile = tiles.getTileAt(at.x + dx, at.y + dy);
        if (tile.resourceType == wanted && tile.type != TileType.water) return true;
      }
    }
    return false;
  }

  /// How many tiles beside [at] a building of its city could stand on (grass without a resource).
  static int _sites(TileMap tiles, Position at) {
    var n = 0;
    for (var dy = -cityReach; dy <= cityReach; dy++) {
      for (var dx = -(cityReach - dy.abs()); dx <= cityReach - dy.abs(); dx++) {
        if ((dx != 0 || dy != 0) && tiles.getTileAt(at.x + dx, at.y + dy).canBuildOn) n++;
      }
    }
    return n;
  }
}

/// The tiles reached on foot (four directions) from a tile of a drawn map; nothing outside the map is walkable.
final class _Land {
  _Land(TileMap tiles, DrawnMap map, Position from)
      : _originX = map.frame.originX,
        _originY = map.frame.originY,
        _w = map.width,
        _seen = Uint8List(map.width * map.height) {
    final h = map.height, todo = Int32List(_w * h);
    var head = 0;
    void visit(int x, int y) {
      final i = y * _w + x;
      if (_seen[i] == 0 && tiles.isWalkableAt(x + _originX, y + _originY)) {
        _seen[i] = 1;
        todo[size++] = i;
      }
    }

    final start = (from.y - _originY) * _w + from.x - _originX;
    _seen[start] = 1;
    todo[size++] = start;
    while (head < size) {
      final i = todo[head++], x = i % _w, y = i ~/ _w;
      if (x + 1 < _w) visit(x + 1, y);
      if (x > 0) visit(x - 1, y);
      if (y + 1 < h) visit(x, y + 1);
      if (y > 0) visit(x, y - 1);
    }
  }

  final int _originX, _originY, _w;
  final Uint8List _seen;

  /// How many tiles it has.
  int size = 0;

  bool contains(Position p) => _seen[(p.y - _originY) * _w + p.x - _originX] == 1;

}
