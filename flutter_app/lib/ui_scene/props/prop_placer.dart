import '../camera/view_geometry.dart';
import 'dart:math' as math;

import 'package:game_core/game_core.dart';

import '../terrain/chunk_key.dart';
import 'vegetation_table.dart';

/// One prop to draw: which model, where (world x and z; the layer sets the height)
/// and how it is turned and scaled.
class PropInstance {
  /// The [PropVariant.id] of the model.
  final String kind;

  /// World position: the tile centre plus a spread of at most 0.55 tiles.
  final double x;
  final double z;

  final double scale;
  final double yawRadians;

  /// The tile the prop belongs to (the tile whose rule placed it).
  final int tileX;
  final int tileY;

  const PropInstance({
    required this.kind,
    required this.x,
    required this.z,
    required this.scale,
    required this.yawRadians,
    required this.tileX,
    required this.tileY,
  });

  @override
  String toString() => 'PropInstance($kind, $x, $z, scale $scale)';
}

/// Places the props of a chunk. A pure function of the map (its seed and its tiles),
/// the table and the chunk: the same chunk always gives the same props, on every
/// platform. No `Random()`: every number comes from [_rand], a hash of the seed, the
/// tile coordinates and a salt. The arithmetic stays in 16-bit steps, so the result
/// is the same on the web, where Dart ints are doubles.
class PropPlacer {
  PropPlacer._();

  /// Largest spread of a prop from the centre of its tile.
  static const double spread = 0.55;

  /// How far toward the camera from a building trees are lowered (tiles): the city centre, any other building.
  static const double centreSight = 2.6, buildingSight = 1.8;

  /// Half of the width of that strip, and the size a tree in it keeps.
  static const double sightHalfWidth = 1.2, sightScale = 0.4;

  /// The size (1 or [sightScale]) of a tree at ([x], [z]): lowered where it stands between the camera and one of the
  /// buildings in [screens] (their tile and how far the strip reaches), so that the building stays in sight.
  static double treeScale(double x, double z, Map<Position, double> screens) {
    if (screens.isEmpty) return 1;
    final sin = math.sin(ViewGeometry.yaw), cos = math.cos(ViewGeometry.yaw);
    final far = (centreSight + sightHalfWidth).ceil();
    // Only the buildings near by can be behind the tree: look them up by tile.
    for (var by = z.round() - far; by <= z.round() + 1; by++) {
      for (var bx = x.round() - far; bx <= x.round() + 1; bx++) {
        final reach = screens[Position(x: bx, y: by)];
        if (reach == null) continue;
        final toward = (x - bx) * sin + (z - by) * cos;
        final across = (x - bx) * cos - (z - by) * sin;
        if (toward > -0.3 && toward <= reach && across.abs() <= sightHalfWidth) return sightScale;
      }
    }
    return 1;
  }

  /// How far from a unit toward the camera plants shrink (tiles), how far behind its middle, half of the width of that
  /// strip, and the size a plant in it keeps (young growth, not a stump: a stump means harvested wood). A tree of 1.6
  /// tiles hides about that much ground behind it, so beyond [unitSight] up to [unitFarSight] trees still shrink, but only
  /// to [unitFarScale].
  static const double unitSight = 1.9, unitFarSight = 2.8, unitBehind = 0.4, unitHalfWidth = 0.9;
  static const double unitScale = 0.25, unitFarScale = 0.55;

  /// Right in front of a unit nothing may cover its figure or its ring, not even young growth: up to [unitFront] toward
  /// the camera (from just behind its middle) and this close beside it, a plant is gone ([goneScale]: too small to see,
  /// and still a sound transform).
  static const double unitFront = 0.85, unitFrontBehind = 0.32, unitFrontHalfWidth = 0.55, goneScale = 0.001;

  /// The size (1, [unitFarScale], [unitScale] or [goneScale]) of a plant at ([x], [z]): small where it stands on a unit of [units] or
  /// between it and the camera. The plants behind a unit keep their size, so a wood stays a wood.
  static double coverScale(double x, double z, Set<Position> units) {
    if (units.isEmpty) return 1;
    final sin = math.sin(ViewGeometry.yaw), cos = math.cos(ViewGeometry.yaw);
    final far = (unitFarSight + unitHalfWidth).ceil();
    var size = 1.0;
    for (var uy = z.round() - far; uy <= z.round() + 1; uy++) {
      for (var ux = x.round() - far; ux <= x.round() + 1; ux++) {
        if (!units.contains(Position(x: ux, y: uy))) continue;
        final toward = (x - ux) * sin + (z - uy) * cos;
        final across = (x - ux) * cos - (z - uy) * sin;
        if (toward <= -unitBehind || toward > unitFarSight || across.abs() > unitHalfWidth) continue;
        if (toward > -unitFrontBehind && toward <= unitFront && across.abs() <= unitFrontHalfWidth) return goneScale;
        size = math.min(size, toward <= unitSight ? unitScale : unitFarScale);
      }
    }
    return size;
  }

  /// Props of every tile of [key]. Tiles listed in [blocked] (where a building
  /// stands) get nothing, and so do water tiles and tiles with a building on them.
  static List<PropInstance> place(
    TileMap map,
    ChunkKey key,
    VegetationTable table, {
    Set<Position> blocked = const {},
  }) {
    final out = <PropInstance>[];
    final x0 = key.cx * ChunkKey.size;
    final z0 = key.cz * ChunkKey.size;
    final seed = map.seed;
    for (var ty = z0; ty < z0 + ChunkKey.size; ty++) {
      for (var tx = x0; tx < x0 + ChunkKey.size; tx++) {
        final tile = map.getTileAt(tx, ty);
        if (tile.type == TileType.water || tile.hasBuilding) continue;
        if (blocked.contains(Position(x: tx, y: ty))) continue;
        for (var r = 0; r < table.rules.length; r++) {
          final rule = table.rules[r];
          if (!rule.matches(tile.type, tile.resourceType)) continue;
          final base = (r + 1) * 4096; // salts: one block per rule
          if (_rand(seed, tx, ty, base) >= rule.chance) continue;
          final span = rule.maxCount - rule.minCount + 1;
          final count = rule.minCount + (_rand(seed, tx, ty, base + 1) * span).floor().clamp(0, span - 1);
          for (var i = 0; i < count; i++) {
            final s = base + 16 + i * 16; // salts of prop i
            final variant = _pick(rule.variants, _rand(seed, tx, ty, s));
            final dx = (_rand(seed, tx, ty, s + 1) * 2 - 1) * spread;
            final dz = (_rand(seed, tx, ty, s + 2) * 2 - 1) * spread;
            final scale = variant.scaleMin + (variant.scaleMax - variant.scaleMin) * _rand(seed, tx, ty, s + 3);
            final yaw = _rand(seed, tx, ty, s + 4) * 2 * math.pi;
            out.add(PropInstance(
              kind: variant.id,
              x: tx + dx,
              z: ty + dz,
              scale: scale,
              yawRadians: yaw,
              tileX: tx,
              tileY: ty,
            ));
          }
        }
      }
    }
    return out;
  }

  static PropVariant _pick(List<PropVariant> variants, double u) {
    var total = 0.0;
    for (final v in variants) {
      total += v.weight;
    }
    var at = u * total;
    for (final v in variants) {
      if (at < v.weight) return v;
      at -= v.weight;
    }
    return variants.last;
  }

  /// A number in [0, 1) from the seed, the tile and the salt. Portable: 16-bit steps
  /// only, so no product exceeds 2^31, and no shift of a possibly negative number.
  static double _rand(int seed, int x, int y, int salt) {
    var a = 0x9E37;
    var b = 0x79B9;
    // Truncating division (~/) and masks give the same bits on every platform.
    final parts = [seed & 0xFFFF, (seed ~/ 65536) & 0xFFFF, x & 0xFFFF, (x ~/ 65536) & 0xFFFF, y & 0xFFFF, (y ~/ 65536) & 0xFFFF, salt & 0xFFFF];
    for (final v in parts) {
      a = _step(a, v);
      b = _step(b, v ^ 0x5A5A);
    }
    return ((a << 16) | b) / 4294967296.0;
  }

  static int _step(int h, int v) {
    h = (h ^ v) & 0xFFFF;
    h = ((h ^ (h >> 7)) * 0x2C1B) & 0xFFFF;
    h = ((h ^ (h >> 5)) * 0x4F1D) & 0xFFFF;
    return (h ^ (h >> 9)) & 0xFFFF;
  }
}
