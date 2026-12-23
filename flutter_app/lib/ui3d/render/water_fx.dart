import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:game_core/game_core.dart';

import '../camera/iso_camera.dart';
import '../theme/ui3d_theme.dart';
import 'terrain_chunk.dart';
import 'terrain_field.dart';

/// A visible, explored water tile and which of its sides touch land
/// (bit 0: towards y-1, 1: x+1, 2: y+1, 3: x-1).
typedef WaterTile = (int x, int y, int shore);

/// The moving part of the water: glitter on open water and surf along the
/// shores. Drawn every clock tick on top of the cached terrain.
class WaterEffects {
  WaterEffects._();

  /// Above this many water tiles on the screen the effects are left out
  /// (they would be too small to see and too many to draw).
  static const int maxTiles = 2500;

  /// Water tiles in [r] that the player has seen.
  static List<WaterTile> collect(TileRect r, TileLookup tileAt, SeenLookup? seen) {
    if (r.count > maxTiles * 4) return const [];
    final out = <WaterTile>[];
    bool water(int x, int y) => tileAt(x, y).type == TileType.water;
    for (var y = r.minY; y <= r.maxY; y++) {
      for (var x = r.minX; x <= r.maxX; x++) {
        if (!water(x, y) || (seen != null && !seen(x, y))) continue;
        var shore = 0;
        if (!water(x, y - 1)) shore |= 1;
        if (!water(x + 1, y)) shore |= 2;
        if (!water(x, y + 1)) shore |= 4;
        if (!water(x - 1, y)) shore |= 8;
        out.add((x, y, shore));
        if (out.length > maxTiles) return const [];
      }
    }
    return out;
  }

  static const int _buckets = 4;

  /// Draws the effects of [tiles] at time [t] (seconds), in base pixels.
  static void paint(Canvas canvas, List<WaterTile> tiles, double t) {
    if (tiles.isEmpty) return;
    final glints = List.generate(_buckets, (_) => <double>[]);
    final surf = List.generate(_buckets, (_) => <double>[]);
    void add(List<double> l, Offset a, Offset b) => l
      ..add(a.dx)
      ..add(a.dy)
      ..add(b.dx)
      ..add(b.dy);

    for (final (x, y, shore) in tiles) {
      final ph = PlaceNoise.unit(x, y, 71) * math.pi * 2;
      // two glints drifting gently and fading in and out
      for (var k = 0; k < 2; k++) {
        final u = 0.2 + 0.6 * PlaceNoise.unit(x, y, 72 + k), v = 0.2 + 0.6 * PlaceNoise.unit(x, y, 74 + k);
        final a = math.sin(t * 1.1 + ph + k * 2.1);
        if (a <= 0.15) continue;
        final p = IsoProjection.toBase(x + u, y + v) + Offset(math.sin(t * 0.7 + ph) * 1.5, 0);
        final bucket = ((a - 0.15) / 0.85 * _buckets).floor().clamp(0, _buckets - 1);
        add(glints[bucket], p.translate(-2.2, 0), p.translate(2.2, 0));
      }
      // (a lone pond has no surf)
      if (shore == 0 || shore == 15) continue;
      // surf: a line just off every shore side, breathing in and out
      final breath = 0.5 + 0.5 * math.sin(t * 1.4 + ph);
      final inset = 0.1 + 0.07 * breath;
      final bucket = (breath * _buckets).floor().clamp(0, _buckets - 1);
      final c = x + 0.5, d = y + 0.5;
      Offset at(double wx, double wy) =>
          IsoProjection.toBase(c + (wx - c) * (1 - 2 * inset), d + (wy - d) * (1 - 2 * inset));
      // The surf stops short of a corner that the bank rounds off.
      bool land(int side) => shore & side != 0;
      double cut(int side) => land(side) ? 0.3 : 0.0;
      if (land(1)) add(surf[bucket], at(x + cut(8), y + 0.0), at(x + 1.0 - cut(2), y + 0.0));
      if (land(2)) add(surf[bucket], at(x + 1.0, y + cut(1)), at(x + 1.0, y + 1.0 - cut(4)));
      if (land(4)) add(surf[bucket], at(x + 1.0 - cut(2), y + 1.0), at(x + cut(8), y + 1.0));
      if (land(8)) add(surf[bucket], at(x + 0.0, y + 1.0 - cut(4)), at(x + 0.0, y + cut(1)));
    }
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (var b = 0; b < _buckets; b++) {
      final strength = (b + 1) / _buckets;
      if (glints[b].isNotEmpty) {
        paint
          ..strokeWidth = 0.8
          ..color = const Color(0xFFCFE0E4).withValues(alpha: 0.34 * strength);
        canvas.drawRawPoints(PointMode.lines, Float32List.fromList(glints[b]), paint);
      }
      if (surf[b].isNotEmpty) {
        paint
          ..strokeWidth = 1.3
          ..color = Ui3dTheme.foam.withValues(alpha: 0.1 + 0.28 * strength);
        canvas.drawRawPoints(PointMode.lines, Float32List.fromList(surf[b]), paint);
      }
    }
  }
}
