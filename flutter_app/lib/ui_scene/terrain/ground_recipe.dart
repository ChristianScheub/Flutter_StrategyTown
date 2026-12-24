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


// The palette as plain constants: the pixel loop reads them without a lookup.
const double _grassLightR = 128 / 255;
const double _grassLightG = 148 / 255;
const double _grassLightB = 70 / 255;
const double _grassDarkR = 100 / 255;
const double _grassDarkG = 122 / 255;
const double _grassDarkB = 54 / 255;
const double _dirtR = 143 / 255;
const double _dirtG = 123 / 255;
const double _dirtB = 90 / 255;
const double _dirtDarkR = 119 / 255;
const double _dirtDarkG = 101 / 255;
const double _dirtDarkB = 73 / 255;
const double _dryGrassR = 150 / 255;
const double _dryGrassG = 150 / 255;
const double _dryGrassB = 86 / 255;
const double _forestColourR = 62 / 255;
const double _forestColourG = 93 / 255;
const double _forestColourB = 44 / 255;
const double _sandR = 198 / 255;
const double _sandG = 184 / 255;
const double _sandB = 142 / 255;
const double _rockLightR = 140 / 255;
const double _rockLightG = 129 / 255;
const double _rockLightB = 110 / 255;
const double _rockDarkR = 92 / 255;
const double _rockDarkG = 82 / 255;
const double _rockDarkB = 68 / 255;
// Not pure white: the hillshade brightens lit slopes, and the drifts need room to show.
const double _snowColourR = 218 / 255;
const double _snowColourG = 224 / 255;
const double _snowColourB = 232 / 255;
const double _snowRockR = 112 / 255;
const double _snowRockG = 109 / 255;
const double _snowRockB = 108 / 255;
const double _deepWaterR = 30 / 255;
const double _deepWaterG = 66 / 255;
const double _deepWaterB = 90 / 255;
const double _shallowWaterR = 80 / 255;
const double _shallowWaterG = 126 / 255;
const double _shallowWaterB = 128 / 255;
const double _foamColourR = 244 / 255;
const double _foamColourG = 251 / 255;
const double _foamColourB = 255 / 255;

/// Crop colours of the patchwork fields, picked per tile.
final List<Float64List> _fieldPalette = [
  _rgb(0x8d9e5c),
  _rgb(0xb7a66a),
  _rgb(0x7a6248),
  _rgb(0x728c56),
  _rgb(0xa8945f),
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
  _Cell(this.term);

  /// The part of the lattice hash that belongs to the noise's salt (see `_RecipeGroundJob._term`).
  final int term;
  int ix = -0x40000000, iz = 0;
  double a = 0, b = 0, c = 0, d = 0;
}

/// [_hash] with the salt term worked out beforehand: the same value.
double _hashTerm(int x, int z, int term) {
  var h = (x * 0x27D4EB + z * 0x165667 + term) & 0x7fffffff;
  h = ((h ^ (h >> 15)) * 0x2C1B3C) & 0x7fffffff;
  h = ((h ^ (h >> 13)) * 0x297A2D) & 0x7fffffff;
  h ^= h >> 16;
  return h / 2147483648.0;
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

  /// Normal map rows done (see [normalSize]).
  int _nRow = 0;

  /// Pixels per side of the normal map for a colour texture of [size]: the relief it shows is smooth (the same density as
  /// the coarse grid of the colour bake, 16 texels per tile at 1024 px), so sharp textures get a quarter of the pixels.
  static int normalSideFor(int size) => size <= 128 ? size : math.max(128, size ~/ 4);

  @override
  late final int normalSize = normalSideFor(size);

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

  _RecipeGroundJob(TileMap map, ChunkKey key, this.size, GroundHeightFn height)
      : _x0 = key.cx * ChunkKey.tilesPerSide - 0.5,
        _z0 = key.cz * ChunkKey.tilesPerSide - 0.5,
        _ox = key.cx * ChunkKey.tilesPerSide - _margin,
        _oz = key.cz * ChunkKey.tilesPerSide - _margin,
        _seedLow = (map.seed ^ (map.seed >> 16)) & 0xffff,
        _rgba = Uint8List(size * size * 4),
        _normal = Uint8List(normalSideFor(size) * normalSideFor(size) * 4) {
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
  bool get isDone => _row >= size && _nRow >= normalSize;

  @override
  void step(int rowBudget) {
    if (isDone) return;
    final end = math.min(size, _row + math.max(1, rowBudget));
    for (; _row < end; _row++) {
      _prepareRows(_row ~/ _cs);
      _blendRows(_row - _loIndex * _cs);
      for (var i = 0; i < size; i++) {
        _pixel(i, _row);
      }
    }
    // The normal map keeps pace with the colour rows.
    final target = _row >= size ? normalSize : (_row * normalSize) ~/ size;
    for (; _nRow < target; _nRow++) {
      _normalRow(_nRow);
    }
  }

  /// One row of the normal map: the slope of the relief over one tile around each texel.
  void _normalRow(int j) {
    final n = normalSize;
    final step = 16.0 / (n - 1);
    final wz = _z0 + j * step;
    for (var i = 0; i < n; i++) {
      final wx = _x0 + i * step;
      final gx = _heightAt(wx + 0.5, wz) - _heightAt(wx - 0.5, wz);
      final gz = _heightAt(wx, wz + 0.5) - _heightAt(wx, wz - 0.5);
      // Tangent-space normal from the height slope (texel rows follow +z).
      final nx = -gx * 0.25;
      final ny = gz * 0.25;
      final nLength = math.sqrt(nx * nx + ny * ny + 1);
      final p = (j * n + i) * 4;
      _normal[p] = _byte(nx / nLength * 0.5 + 0.5);
      _normal[p + 1] = _byte(ny / nLength * 0.5 + 0.5);
      _normal[p + 2] = _byte(1 / nLength * 0.5 + 0.5);
      _normal[p + 3] = 255;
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

  /// The coarse rows blended for the pixel row [j] (relative to the start of the current coarse row): one blend per row
  /// instead of one per pixel, so [_coarseAt] only has the horizontal blend left.
  late final Float64List _rowV = Float64List(_nc * _cn);

  void _blendRows(int j) {
    final tz = j / _cs;
    final sz = 1 - tz;
    final n = _nc * _cn;
    for (var k = 0; k < n; k++) {
      _rowV[k] = _rowLo[k] * sz + _rowHi[k] * tz;
    }
  }

  /// Interpolates the coarse values at pixel column [i] into [_cv], from the row blended by [_blendRows].
  void _coarseAt(int i) {
    final fi = i / _cs;
    final ci = fi.floor();
    final tx = fi - ci;
    final sx = 1 - tx;
    final a = ci * _cn;
    final b = a + _cn;
    for (var k = 0; k < _cn; k++) {
      _cv[k] = _rowV[a + k] * sx + _rowV[b + k] * tx;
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

  /// The salt term of the lattice hash for noise [salt]: `salt * 65536 + seed`, times the salt multiplier of [_hash].
  int _term(int salt) => (salt * 65536 + _seedLow) * 0x9E3779;

  /// [_vn] for the pixels of a row: the four lattice values of the cell are kept in [cell] and only looked up again when
  /// the point moves to another cell (a cell is 1 to 10 pixels wide), which saves most of the hashing; when it moves one cell to
  /// the right, the two values on the shared edge are reused. The same result.
  double _vnCell(_Cell cell, double x, double z) {
    final fx = x.floorToDouble();
    final fz = z.floorToDouble();
    final ix = fx.toInt();
    final iz = fz.toInt();
    if (ix != cell.ix || iz != cell.iz) {
      final term = cell.term;
      if (iz == cell.iz && ix == cell.ix + 1) {
        cell
          ..a = cell.b
          ..c = cell.d
          ..b = _hashTerm(ix + 1, iz, term)
          ..d = _hashTerm(ix + 1, iz + 1, term);
      } else {
        cell
          ..a = _hashTerm(ix, iz, term)
          ..b = _hashTerm(ix + 1, iz, term)
          ..c = _hashTerm(ix, iz + 1, term)
          ..d = _hashTerm(ix + 1, iz + 1, term);
      }
      cell
        ..ix = ix
        ..iz = iz;
    }
    final tx = x - fx;
    final tz = z - fz;
    final ux = tx * tx * (3 - 2 * tx);
    final uz = tz * tz * (3 - 2 * tz);
    return cell.a + (cell.b - cell.a) * ux + (cell.c - cell.a) * uz + (cell.a - cell.b - cell.c + cell.d) * ux * uz;
  }

  /// [_fbm] with one [_Cell] per octave (the same result).
  double _fbmCell(List<_Cell> cells, double x, double z, double scale) {
    var total = 0.0;
    var amp = 0.5;
    var freq = scale;
    for (var o = 0; o < cells.length; o++) {
      total += amp * _vnCell(cells[o], x * freq, z * freq);
      freq *= 2.03;
      amp *= 0.5;
    }
    return total;
  }

  /// The three octaves of the fine grain noise (salts 6, 19 and 32, from 6 cells per tile), written out.
  double _fineAt(double x, double z) {
    final a = _vnCell(_cFine0, x * 6, z * 6);
    final b = _vnCell(_cFine1, x * _fineFreq1, z * _fineFreq1);
    final c = _vnCell(_cFine2, x * _fineFreq2, z * _fineFreq2);
    return 0.5 * a + 0.25 * b + 0.125 * c;
  }

  static const double _fineFreq1 = 6 * 2.03;
  static const double _fineFreq2 = 6 * 2.03 * 2.03;

  // Lattice caches of the per-pixel noises (see [_vnCell]); the number in the name is the noise's salt.
  late final _Cell _cFine0 = _Cell(_term(6)), _cFine1 = _Cell(_term(19)), _cFine2 = _Cell(_term(32));
  late final List<_Cell> _cStrata = [_Cell(_term(12)), _Cell(_term(25)), _Cell(_term(38)), _Cell(_term(51))];
  late final _Cell _cMicro = _Cell(_term(8)), _cBlades = _Cell(_term(50)), _cBlades2 = _Cell(_term(51)), _cTuft = _Cell(_term(52));
  late final _Cell _cDirt = _Cell(_term(23)), _cField = _Cell(_term(91)), _cFoam = _Cell(_term(61));
  late final _Cell _cDrift = _Cell(_term(67)), _cRib = _Cell(_term(71)), _cRibBroad = _Cell(_term(73));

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

  static double _clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

  static int _byte(double v) => (_clamp01(v) * 255 + 0.5).floor();

  // ---- one pixel -----------------------------------------------------------

  void _pixel(int i, int j) {
    final wx = _x0 + i * 16.0 / (size - 1);
    final wz = _z0 + j * 16.0 / (size - 1);

    _coarseAt(i);
    final h = _cv[0];
    final gx = _cv[1];
    final gz = _cv[2];
    final slope = _clamp01(math.sqrt(gx * gx + gz * gz) / 1.4);

    final big = _cv[3];
    final fine = _fineAt(wx, wz);
    final micro = _vnCell(_cMicro, wx * 12, wz * 12);
    // Isotropic grain at two scales: no stripes, so a lawn does not look mown.
    final blades = 0.55 * _vnCell(_cBlades, wx * 26, wz * 26) + 0.45 * _vnCell(_cBlades2, wx * 44, wz * 44);
    final tuft = _vnCell(_cTuft, wx * 9, wz * 9);
    final clump = _cv[6];

    // Grass: two greens, dry patches, blades and tufts.
    var r = _grassLightR, g = _grassLightG, b = _grassLightB;
    {
final w_ = big;
r += (_grassDarkR - r) * w_;
g += (_grassDarkG - g) * w_;
b += (_grassDarkB - b) * w_;
}
    final dry = _clamp01((_cv[4] - 0.55) * 3) * 0.6;
    {
final w_ = dry;
r += (_dryGrassR - r) * w_;
g += (_dryGrassG - g) * w_;
b += (_dryGrassB - b) * w_;
}
    // Sharpened blade noise: dark gaps and bright tips give the grass a crisp grain.
    final crisp = _clamp01((blades - 0.5) * 3 + 0.5);
    final grassDetail = (0.81 + fine * 0.23) * (0.74 + crisp * 0.36) * (0.95 + tuft * 0.1) * (0.94 + clump * 0.12);
    r *= grassDetail;
    g *= grassDetail;
    b *= grassDetail;

    // Bare earth patches in the meadow, with a ragged edge, as in the reference.
    final patch = _cv[5] + (micro - 0.5) * 0.08;
    final dirtShare = _clamp01((patch - 0.5) * 3.5) * 0.7 * (1 - slope);
    if (dirtShare > 0) {
      final k = 0.93 + 0.14 * _vnCell(_cDirt, wx * 16, wz * 16);
      {
final cr_ = (_dirtR * (1 - micro) + _dirtDarkR * micro) * k;
final cg_ = (_dirtG * (1 - micro) + _dirtDarkG * micro) * k;
final cb_ = (_dirtB * (1 - micro) + _dirtDarkB * micro) * k;
final w_ = dirtShare;
r += (cr_ - r) * w_;
g += (cg_ - g) * w_;
b += (cb_ - b) * w_;
}
    }

    // Forest floor.
    final forestShare = _clamp01(_cv[7] * 1.3);
    {
final k_ = (0.7 + fine * 0.6) * (0.9 + micro * 0.2);
final w_ = forestShare;
r += (_forestColourR * k_ - r) * w_;
g += (_forestColourG * k_ - g) * w_;
b += (_forestColourB * k_ - b) * w_;
}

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
      final k = (0.86 + 0.22 * stripe) * (0.92 + fine * 0.18) * (0.95 + 0.1 * _vnCell(_cField, wx * 10, wz * 10));
      {
final pal = _fieldPalette[q];
final k_ = k;
final w_ = fieldShare;
r += (pal[0] * k_ - r) * w_;
g += (pal[1] * k_ - g) * w_;
b += (pal[2] * k_ - b) * w_;
}
    }

    // Rock on slopes and high ground, then snow above it.
    final rockShare = _clamp01(
      _clamp01((h - 1.0) / 0.9) * (0.55 + slope * 0.5) +
          _clamp01(slope - 0.35) * 1.2 * _clamp01(h * 1.2 + 0.1),
    );
    if (rockShare > 0) {
      final strata = 0.85 + 0.3 * _fbmCell(_cStrata, wx * 0.6, wz * 3.2, 1.2);
      // Earthy brown patches in the rock, so that a mountain is not one smooth grey.
      final soil = _clamp01((_cv[5] - 0.45) * 2.5) * 0.6;
      final rr = ((_rockLightR * (1 - fine) + _rockDarkR * fine) * (1 - soil) + 126 / 255 * soil) * strata;
      final rg = ((_rockLightG * (1 - fine) + _rockDarkG * fine) * (1 - soil) + 104 / 255 * soil) * strata;
      final rb = ((_rockLightB * (1 - fine) + _rockDarkB * fine) * (1 - soil) + 76 / 255 * soil) * strata;
      {
final cr_ = rr;
final cg_ = rg;
final cb_ = rb;
final w_ = rockShare;
r += (cr_ - r) * w_;
g += (cg_ - g) * w_;
b += (cb_ - b) * w_;
}
    }
    final snow = _clamp01((h - 3.4) / 0.7) * (1 - slope * 0.6);
    if (snow > 0) {
      // Grey rock shows through where the wind and the steepness keep the snow off, in slanting ribs; the drifts are uneven.
      final drift = _vnCell(_cDrift, wx * 3.5, wz * 3.5);
      // Broad ribs carry the picture on the small textures far out, fine ones the near view.
      final rib = 0.6 * _vnCell(_cRibBroad, (wx + wz) * 1.1, (wz - wx) * 2.8) + 0.4 * _vnCell(_cRib, (wx + wz) * 3.5, (wz - wx) * 9);
      final bare = _clamp01((slope - 0.18) * 1.1 + (rib - 0.52) * 3.4 + (drift - 0.57) * 2 + (micro - 0.5) * 0.6) * 0.8;
      final k = 0.88 + 0.14 * drift + 0.1 * rib;
      final stone = 0.8 + 0.4 * micro;
      r += (_snowColourR * k * (1 - bare) + _snowRockR * stone * bare - r) * snow;
      g += (_snowColourG * k * (1 - bare) + _snowRockG * stone * bare - g) * snow;
      b += (_snowColourB * (k * 0.5 + 0.5) * (1 - bare) + _snowRockB * stone * bare - b) * snow;
    }

    // Beach just above the water.
    if (h >= -0.02) {
      {
final w_ = _clamp01((0.14 - h) / 0.16) * 0.9;
r += (_sandR - r) * w_;
g += (_sandG - g) * w_;
b += (_sandB - b) * w_;
}
    }

    // Water: shallow to deep colour, replacing the ground.
    if (h < 0) {
      final depth = _clamp01(-h / 0.5);
      final k = 0.9 + fine * 0.2;
      r = (_shallowWaterR * (1 - depth) + _deepWaterR * depth) * k;
      g = (_shallowWaterG * (1 - depth) + _deepWaterG * depth) * k;
      b = (_shallowWaterB * (1 - depth) + _deepWaterB * depth) * k;
    }

    // Baked hillshade and valley darkening (from the height).
    final normalLength = math.sqrt(gx * gx + 1 + gz * gz);
    final lit = (-gx * _lightX + _lightY - gz * _lightZ) / normalLength;
    final shade = 0.62 + 0.55 * _clamp01(lit);
    final neighbourMean = _cv[9];
    final ao = math.min(1.0, math.max(0.55, 1 - (neighbourMean - h) * 0.9));
    final light = shade * ao;
    r *= light;
    g *= light;
    b *= light;

    // Forest canopy darkens a little, and shore foam sits on the water line.
    r *= 1 - 0.12 * forestShare * fine;
    g *= 1 - 0.12 * forestShare * fine;
    b *= 1 - 0.12 * forestShare * fine;
    final shore = _clamp01(1 - h.abs() / 0.045);
    if (shore > 0) {
      final foam = shore * (0.6 + 0.4 * _vnCell(_cFoam, wx * 12, wz * 12));
      {
final w_ = foam * 0.3;
r += (_foamColourR - r) * w_;
g += (_foamColourG - g) * w_;
b += (_foamColourB - b) * w_;
}
    }

    final p = (j * size + i) * 4;
    _rgba[p] = _byte(r);
    _rgba[p + 1] = _byte(g);
    _rgba[p + 2] = _byte(b);
    _rgba[p + 3] = 255;
  }
}
