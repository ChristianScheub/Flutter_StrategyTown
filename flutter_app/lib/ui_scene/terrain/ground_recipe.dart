import 'dart:math' as math;
import 'dart:typed_data';

import 'package:game_core/game_core.dart';

import 'chunk_key.dart';
import 'ground_bake_job.dart';
import 'terrain_height.dart';

/// Height of the ground at a world point. [TerrainHeight.at] by default.
typedef GroundHeightFn = double Function(TileMap map, double x, double z);

/// Bakes ground textures with the painted recipe ported from the spike: grass
/// with blades and tufts, forest floor, patchwork fields, rock on slopes and
/// high ground, snow, sand, shallow and deep water with foam, a baked hillshade
/// and valley darkening. Pure Dart, no GPU.
///
/// Every colour is a pure function of the map seed and the world position, so
/// neighbouring chunks agree on their shared border.
class RecipeGroundBaker implements GroundBaker {
  final GroundHeightFn _height;

  /// [height] replaces [TerrainHeight.at] (tests use it to make mountains).
  RecipeGroundBaker({GroundHeightFn? height}) : _height = height ?? TerrainHeight.at;

  @override
  GroundBakeJob start(TileMap map, ChunkKey key, {int size = 512}) =>
      _RecipeGroundJob(map, key, size, _height);
}

/// Tiles of context kept around a chunk, so the bilinear samples and the
/// blur at the chunk edge read the same neighbours as the neighbouring chunk.
const int _margin = 3;

/// Side of the context grid: the chunk plus [_margin] tiles on each side.
const int _side = ChunkKey.tilesPerSide + 2 * _margin;

/// Light direction for the baked hillshade (same as the spike), normalised.
final double _lightLength = math.sqrt(0.55 * 0.55 + 0.65 * 0.65 + 0.5 * 0.5);
final double _lightX = -0.55 / _lightLength;
final double _lightY = 0.65 / _lightLength;
final double _lightZ = 0.5 / _lightLength;

Float64List _rgb(int hex) => Float64List.fromList([
      ((hex >> 16) & 255) / 255,
      ((hex >> 8) & 255) / 255,
      (hex & 255) / 255,
    ]);

final Float64List _grassLight = _rgb(0x7fc04a);
final Float64List _grassDark = _rgb(0x4f9a35);
final Float64List _dirt = _rgb(0xa8764a);
final Float64List _dirtDark = _rgb(0x7d5532);
final Float64List _dryGrass = _rgb(0xa5b658);
final Float64List _forestColour = _rgb(0x3b6b2e);
final Float64List _sand = _rgb(0xd8c68f);
final Float64List _rockLight = _rgb(0x8f877a);
final Float64List _rockDark = _rgb(0x5f594f);
final Float64List _snowColour = _rgb(0xf2f4f7);
final Float64List _deepWater = _rgb(0x1c5a7e);
final Float64List _shallowWater = _rgb(0x57b0b0);
final Float64List _foamColour = _rgb(0xf4fbff);

/// Crop colours of the patchwork fields, picked per tile.
final List<Float64List> _fieldPalette = [
  _rgb(0x9bbf4a),
  _rgb(0xd9bf55),
  _rgb(0x7a5a38),
  _rgb(0x6fa34a),
  _rgb(0xc7a24a),
];

/// Hash of an integer lattice point to [0, 1). Only 31-bit values and products
/// below 2^53, so the result is identical on the VM and on the web.
double _hash(int x, int z, int salt) {
  var h = (x * 0x27D4EB + z * 0x165667 + salt * 0x9E3779) & 0x7fffffff;
  h = ((h ^ (h >> 15)) * 0x2C1B3C) & 0x7fffffff;
  h = ((h ^ (h >> 13)) * 0x297A2D) & 0x7fffffff;
  h ^= h >> 16;
  return h / 2147483648.0;
}

/// The lattice values of the cell a noise point was in last (see `_RecipeGroundJob._vnCell`).
class _Cell {
  int ix = -0x40000000, iz = 0;
  double a = 0, b = 0, c = 0, d = 0;
}

class _RecipeGroundJob implements GroundBakeJob {
  @override
  final int size;

  final double _x0;
  final double _z0;
  final int _ox;
  final int _oz;
  final int _seedLow;

  /// Height at the tile corners of the context grid (tile centres are integers).
  final Float64List _hg = Float64List(_side * _side);

  /// Blurred share of forest and of food fields around each context tile.
  late final Float64List _forestG;
  late final Float64List _fieldG;

  final Uint8List _rgba;
  final Uint8List _normal;
  int _row = 0;

  /// Slowly changing values (height, slope, big patches, forest and field
  /// share ...) are computed every [_cs] pixels and interpolated in between.
  /// Only the fine grain is computed per pixel.
  static const int _cs = 4;
  static const int _cn = 10;
  late final int _nc = (size - 1) ~/ _cs + 2;
  late Float32List _rowLo = Float32List(_nc * _cn);
  late Float32List _rowHi = Float32List(_nc * _cn);
  int _loIndex = -1;
  final Float64List _cv = Float64List(_cn);

  /// Working colour of the current pixel.
  double _r = 0, _g = 0, _b = 0;

  _RecipeGroundJob(TileMap map, ChunkKey key, this.size, GroundHeightFn height)
      : _x0 = key.cx * ChunkKey.tilesPerSide - 0.5,
        _z0 = key.cz * ChunkKey.tilesPerSide - 0.5,
        _ox = key.cx * ChunkKey.tilesPerSide - _margin,
        _oz = key.cz * ChunkKey.tilesPerSide - _margin,
        _seedLow = (map.seed ^ (map.seed >> 16)) & 0xffff,
        _rgba = Uint8List(size * size * 4),
        _normal = Uint8List(size * size * 4) {
    final forestRaw = Float64List(_side * _side);
    final fieldRaw = Float64List(_side * _side);
    for (var lj = 0; lj < _side; lj++) {
      for (var li = 0; li < _side; li++) {
        final tx = _ox + li;
        final tz = _oz + lj;
        final k = lj * _side + li;
        _hg[k] = height(map, tx.toDouble(), tz.toDouble());
        final tile = map.getTileAt(tx, tz);
        forestRaw[k] = tile.type == TileType.forest ? 1 : 0;
        fieldRaw[k] = tile.type == TileType.grass && tile.resourceType == ResourceType.food ? 1 : 0;
      }
    }
    _forestG = _blur(forestRaw);
    _fieldG = _blur(fieldRaw);
  }

  /// 3 x 3 blur with weights 4 / 2 / 1 (the spike's blur3). Only the inner tiles
  /// are filled; they read the raw values of every neighbour.
  static Float64List _blur(Float64List raw) {
    final out = Float64List(_side * _side);
    for (var lj = 1; lj < _side - 1; lj++) {
      for (var li = 1; li < _side - 1; li++) {
        var sum = 0.0;
        for (var dj = -1; dj <= 1; dj++) {
          for (var di = -1; di <= 1; di++) {
            final w = (di == 0 && dj == 0) ? 4 : ((di == 0 || dj == 0) ? 2 : 1);
            sum += raw[(lj + dj) * _side + li + di] * w;
          }
        }
        out[lj * _side + li] = sum / 16;
      }
    }
    return out;
  }

  @override
  bool get isDone => _row >= size;

  @override
  void step(int rowBudget) {
    if (isDone) return;
    final end = math.min(size, _row + math.max(1, rowBudget));
    for (; _row < end; _row++) {
      _prepareRows(_row ~/ _cs);
      for (var i = 0; i < size; i++) {
        _pixel(i, _row);
      }
    }
  }

  /// Makes [_rowLo] hold coarse row [cj] and [_rowHi] row cj + 1.
  void _prepareRows(int cj) {
    if (cj == _loIndex) return;
    if (cj == _loIndex + 1 && _loIndex >= 0) {
      final t = _rowLo;
      _rowLo = _rowHi;
      _rowHi = t;
    } else {
      _coarseRow(cj, _rowLo);
    }
    _coarseRow(cj + 1, _rowHi);
    _loIndex = cj;
  }

  /// Fills one row of the coarse grid: height, gradient, big noise, dry noise,
  /// patch noise, clump noise, forest share, field share, neighbour mean height.
  void _coarseRow(int cj, Float32List out) {
    // Nodes past the chunk edge are clamped to it (they only matter for tiny sizes).
    final wz = math.min(_z0 + cj * _cs * 16.0 / (size - 1), _z0 + 16);
    for (var ci = 0; ci < _nc; ci++) {
      final wx = math.min(_x0 + ci * _cs * 16.0 / (size - 1), _x0 + 16);
      final o = ci * _cn;
      final h = _heightAt(wx, wz);
      out[o] = h;
      out[o + 1] = _heightAt(wx + 0.5, wz) - _heightAt(wx - 0.5, wz);
      out[o + 2] = _heightAt(wx, wz + 0.5) - _heightAt(wx, wz - 0.5);
      out[o + 3] = _fbm(wx, wz, 2, 0.45, 4);
      out[o + 4] = _fbm(wx, wz, 8, 0.15, 4);
      out[o + 5] = _fbm(wx, wz, 21, 0.3, 3);
      out[o + 6] = _fbm(wx, wz, 5, 2.2, 3);
      out[o + 7] = _gridAt(_forestG, wx, wz);
      out[o + 8] = _gridAt(_fieldG, wx, wz);
      out[o + 9] = (h +
              _heightAt(wx + 1, wz) +
              _heightAt(wx - 1, wz) +
              _heightAt(wx, wz + 1) +
              _heightAt(wx, wz - 1)) /
          5;
    }
  }

  /// Interpolates the coarse values at pixel column [i], row [j] (relative to
  /// the start of the current coarse row) into [_cv].
  void _coarseAt(int i, int j) {
    final fi = i / _cs;
    final ci = fi.floor();
    final tx = fi - ci;
    final tz = j / _cs;
    final a = ci * _cn;
    final b = a + _cn;
    final w00 = (1 - tx) * (1 - tz);
    final w10 = tx * (1 - tz);
    final w01 = (1 - tx) * tz;
    final w11 = tx * tz;
    for (var k = 0; k < _cn; k++) {
      _cv[k] = _rowLo[a + k] * w00 + _rowLo[b + k] * w10 + _rowHi[a + k] * w01 + _rowHi[b + k] * w11;
    }
  }

  @override
  Uint8List get rgba => _rgba;

  @override
  Uint8List get normalRgba => _normal;

  // ---- sampling -----------------------------------------------------------

  /// Bilinear height at a world point, smoothstep weights so the slope is smooth.
  double _heightAt(double wx, double wz) {
    final fl = wx.floorToDouble();
    final flz = wz.floorToDouble();
    final tx = wx - fl;
    final tz = wz - flz;
    final k = (flz.toInt() - _oz) * _side + (fl.toInt() - _ox);
    final a = _hg[k];
    final b = _hg[k + 1];
    final c = _hg[k + _side];
    final d = _hg[k + _side + 1];
    final u = tx * tx * (3 - 2 * tx);
    final v = tz * tz * (3 - 2 * tz);
    return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
  }

  /// Linear sample of a blurred tile grid at a world point.
  double _gridAt(Float64List g, double wx, double wz) {
    final fl = wx.floorToDouble();
    final flz = wz.floorToDouble();
    final tx = wx - fl;
    final tz = wz - flz;
    final k = (flz.toInt() - _oz) * _side + (fl.toInt() - _ox);
    final a = g[k];
    final b = g[k + 1];
    final c = g[k + _side];
    final d = g[k + _side + 1];
    return a + (b - a) * tx + (c - a) * tz + (a - b - c + d) * tx * tz;
  }

  // ---- noise (world coordinates, no state) ---------------------------------

  double _lattice(int x, int z, int salt) => _hash(x, z, salt * 65536 + _seedLow);

  /// Value noise; [x] and [z] are in cells already (multiply by the frequency first).
  double _vn(double x, double z, int salt) {
    final fx = x.floorToDouble();
    final fz = z.floorToDouble();
    final ix = fx.toInt();
    final iz = fz.toInt();
    final tx = x - fx;
    final tz = z - fz;
    final ux = tx * tx * (3 - 2 * tx);
    final uz = tz * tz * (3 - 2 * tz);
    final a = _lattice(ix, iz, salt);
    final b = _lattice(ix + 1, iz, salt);
    final c = _lattice(ix, iz + 1, salt);
    final d = _lattice(ix + 1, iz + 1, salt);
    return a + (b - a) * ux + (c - a) * uz + (a - b - c + d) * ux * uz;
  }

  /// [_vn] for the pixels of a row: the four lattice values of the cell are kept in [cell] and only looked up again when
  /// the point moves to another cell (a cell is 1 to 10 pixels wide), which saves most of the hashing. The same result.
  double _vnCell(_Cell cell, double x, double z, int salt) {
    final fx = x.floorToDouble();
    final fz = z.floorToDouble();
    final ix = fx.toInt();
    final iz = fz.toInt();
    if (ix != cell.ix || iz != cell.iz) {
      cell
        ..ix = ix
        ..iz = iz
        ..a = _lattice(ix, iz, salt)
        ..b = _lattice(ix + 1, iz, salt)
        ..c = _lattice(ix, iz + 1, salt)
        ..d = _lattice(ix + 1, iz + 1, salt);
    }
    final tx = x - fx;
    final tz = z - fz;
    final ux = tx * tx * (3 - 2 * tx);
    final uz = tz * tz * (3 - 2 * tz);
    return cell.a + (cell.b - cell.a) * ux + (cell.c - cell.a) * uz + (cell.a - cell.b - cell.c + cell.d) * ux * uz;
  }

  /// [_fbm] with one [_Cell] per octave (the same result).
  double _fbmCell(List<_Cell> cells, double x, double z, int salt, double scale) {
    var total = 0.0;
    var amp = 0.5;
    var freq = scale;
    for (var o = 0; o < cells.length; o++) {
      total += amp * _vnCell(cells[o], x * freq, z * freq, salt + o * 13);
      freq *= 2.03;
      amp *= 0.5;
    }
    return total;
  }

  // Lattice caches of the per-pixel noises (see [_vnCell]).
  final List<_Cell> _cFine = List.generate(3, (_) => _Cell());
  final List<_Cell> _cStrata = List.generate(4, (_) => _Cell());
  final _Cell _cMicro = _Cell(), _cBlades = _Cell(), _cBlades2 = _Cell(), _cTuft = _Cell();
  final _Cell _cDirt = _Cell(), _cField = _Cell(), _cFoam = _Cell();

  /// Fractal noise; [scale] is the cell frequency per tile of the first octave.
  double _fbm(double x, double z, int salt, double scale, int octaves) {
    var total = 0.0;
    var amp = 0.5;
    var freq = scale;
    for (var o = 0; o < octaves; o++) {
      total += amp * _vn(x * freq, z * freq, salt + o * 13);
      freq *= 2.03;
      amp *= 0.5;
    }
    return total;
  }

  // ---- colour helpers ------------------------------------------------------

  /// Blends the working colour towards [colour] * [k] by [w].
  void _mixTo(Float64List colour, double k, double w) {
    _r += (colour[0] * k - _r) * w;
    _g += (colour[1] * k - _g) * w;
    _b += (colour[2] * k - _b) * w;
  }

  void _mixRgb(double r, double g, double b, double w) {
    _r += (r - _r) * w;
    _g += (g - _g) * w;
    _b += (b - _b) * w;
  }

  static double _clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

  static int _byte(double v) => (_clamp01(v) * 255 + 0.5).floor();

  // ---- one pixel -----------------------------------------------------------

  void _pixel(int i, int j) {
    final wx = _x0 + i * 16.0 / (size - 1);
    final wz = _z0 + j * 16.0 / (size - 1);

    _coarseAt(i, j - _loIndex * _cs);
    final h = _cv[0];
    final gx = _cv[1];
    final gz = _cv[2];
    final slope = _clamp01(math.sqrt(gx * gx + gz * gz) / 1.4);

    final big = _cv[3];
    final fine = _fbmCell(_cFine, wx, wz, 6, 6);
    final micro = _vnCell(_cMicro, wx * 12, wz * 12, 8);
    // Isotropic grain at two scales: no stripes, so a lawn does not look mown.
    final blades = 0.55 * _vnCell(_cBlades, wx * 26, wz * 26, 50) + 0.45 * _vnCell(_cBlades2, wx * 44, wz * 44, 51);
    final tuft = _vnCell(_cTuft, wx * 9, wz * 9, 52);
    final clump = _cv[6];

    // Grass: two greens, dry patches, blades and tufts.
    _r = _grassLight[0];
    _g = _grassLight[1];
    _b = _grassLight[2];
    _mixTo(_grassDark, 1, big);
    final dry = _clamp01((_cv[4] - 0.55) * 3) * 0.6;
    _mixTo(_dryGrass, 1, dry);
    // Sharpened blade noise: dark gaps and bright tips give the grass a crisp grain.
    final crisp = _clamp01((blades - 0.5) * 3 + 0.5);
    final grassDetail = (0.7 + fine * 0.3) * (0.62 + crisp * 0.7) * (0.85 + tuft * 0.3) * (0.88 + clump * 0.3);
    _r *= grassDetail;
    _g *= grassDetail;
    _b *= grassDetail;

    // Bare earth patches in the meadow, with a ragged edge, as in the reference.
    final patch = _cv[5] + (micro - 0.5) * 0.08;
    final dirtShare = _clamp01((patch - 0.5) * 7) * (1 - slope);
    if (dirtShare > 0) {
      final k = 0.85 + 0.3 * _vnCell(_cDirt, wx * 16, wz * 16, 23);
      _mixRgb((_dirt[0] * (1 - micro) + _dirtDark[0] * micro) * k,
          (_dirt[1] * (1 - micro) + _dirtDark[1] * micro) * k,
          (_dirt[2] * (1 - micro) + _dirtDark[2] * micro) * k, dirtShare);
    }

    // Forest floor.
    final forestShare = _clamp01(_cv[7] * 1.3);
    _mixTo(_forestColour, (0.7 + fine * 0.6) * (0.9 + micro * 0.2), forestShare);

    // Patchwork fields: each tile has its own crop and row direction.
    final fieldShare = _clamp01(_cv[8] * 1.7 - 0.1);
    if (fieldShare > 0) {
      final tx = (wx + 0.5).floor();
      final tz = (wz + 0.5).floor();
      final tid = _lattice(tx, tz, 33);
      final rowsAlongX = _lattice(tx, tz, 77) > 0.5;
      final rows = rowsAlongX ? wx : wz;
      final stripe = (math.sin(rows * 2 * math.pi * 6) + 1) / 2;
      final q = math.min(4, (tid * 5).floor());
      final k = (0.72 + 0.5 * stripe) * (0.88 + fine * 0.3) * (0.9 + 0.2 * _vnCell(_cField, wx * 10, wz * 10, 91));
      _mixTo(_fieldPalette[q], k, fieldShare);
    }

    // Rock on slopes and high ground, then snow above it.
    final rockShare = _clamp01(
      _clamp01((h - 1.0) / 0.9) * (0.55 + slope * 0.5) +
          _clamp01(slope - 0.35) * 1.2 * _clamp01(h * 1.2 + 0.1),
    );
    if (rockShare > 0) {
      final strata = 0.85 + 0.3 * _fbmCell(_cStrata, wx * 0.6, wz * 3.2, 12, 1.2);
      final rr = (_rockLight[0] * (1 - fine) + _rockDark[0] * fine) * strata;
      final rg = (_rockLight[1] * (1 - fine) + _rockDark[1] * fine) * strata;
      final rb = (_rockLight[2] * (1 - fine) + _rockDark[2] * fine) * strata;
      _mixRgb(rr, rg, rb, rockShare);
    }
    final snow = _clamp01((h - 3.4) / 0.7) * (1 - slope * 0.6);
    _mixTo(_snowColour, 1, snow);

    // Beach just above the water.
    if (h >= -0.02) {
      _mixTo(_sand, 1, _clamp01((0.14 - h) / 0.16) * 0.9);
    }

    // Water: shallow to deep colour, replacing the ground.
    if (h < 0) {
      final depth = _clamp01(-h / 0.5);
      final k = 0.9 + fine * 0.2;
      _r = (_shallowWater[0] * (1 - depth) + _deepWater[0] * depth) * k;
      _g = (_shallowWater[1] * (1 - depth) + _deepWater[1] * depth) * k;
      _b = (_shallowWater[2] * (1 - depth) + _deepWater[2] * depth) * k;
    }

    // Baked hillshade and valley darkening (from the height).
    final normalLength = math.sqrt(gx * gx + 1 + gz * gz);
    final lit = (-gx * _lightX + _lightY - gz * _lightZ) / normalLength;
    final shade = 0.62 + 0.55 * _clamp01(lit);
    final neighbourMean = _cv[9];
    final ao = math.min(1.0, math.max(0.55, 1 - (neighbourMean - h) * 0.9));
    final light = shade * ao;
    _r *= light;
    _g *= light;
    _b *= light;

    // Forest canopy darkens a little, and shore foam sits on the water line.
    _r *= 1 - 0.12 * forestShare * fine;
    _g *= 1 - 0.12 * forestShare * fine;
    _b *= 1 - 0.12 * forestShare * fine;
    final shore = _clamp01(1 - h.abs() / 0.045);
    if (shore > 0) {
      final foam = shore * (0.6 + 0.4 * _vnCell(_cFoam, wx * 12, wz * 12, 61));
      _mixTo(_foamColour, 1, foam * 0.55);
    }

    final p = (j * size + i) * 4;
    _rgba[p] = _byte(_r);
    _rgba[p + 1] = _byte(_g);
    _rgba[p + 2] = _byte(_b);
    _rgba[p + 3] = 255;

    // Tangent-space normal from the height slope (texel rows follow +z).
    final nx = -gx * 0.25;
    final ny = gz * 0.25;
    final nLength = math.sqrt(nx * nx + ny * ny + 1);
    _normal[p] = _byte(nx / nLength * 0.5 + 0.5);
    _normal[p + 1] = _byte(ny / nLength * 0.5 + 0.5);
    _normal[p + 2] = _byte(1 / nLength * 0.5 + 0.5);
    _normal[p + 3] = 255;
  }
}
