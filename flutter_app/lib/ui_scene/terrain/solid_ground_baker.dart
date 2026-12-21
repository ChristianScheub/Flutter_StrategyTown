import 'dart:typed_data';

import 'package:game_core/game_core.dart';

import 'chunk_key.dart';
import 'ground_bake_job.dart';

/// A stand-in ground baker: a solid colour and a flat normal map. Used until the
/// real baker is plugged in, and in tests.
class SolidGroundBaker implements GroundBaker {
  final int r, g, b;
  final int defaultSize;

  const SolidGroundBaker({this.r = 92, this.g = 140, this.b = 60, this.defaultSize = 8});

  @override
  GroundBakeJob start(TileMap map, ChunkKey key, {int size = 0}) =>
      _SolidJob(size > 0 ? size : defaultSize, r, g, b);
}

class _SolidJob implements GroundBakeJob {
  @override
  final int size;
  final int _r, _g, _b;
  int _rows = 0;
  Uint8List? _rgba;
  Uint8List? _normal;

  _SolidJob(this.size, this._r, this._g, this._b);

  @override
  bool get isDone => _rows >= size;

  @override
  void step(int rowBudget) {
    _rows += rowBudget < 1 ? 1 : rowBudget;
    if (isDone) {
      _rgba ??= _fill(_r, _g, _b);
      _normal ??= _fill(128, 128, 255);
    }
  }

  Uint8List _fill(int r, int g, int b) {
    final out = Uint8List(size * size * 4);
    for (var i = 0; i < size * size; i++) {
      out[i * 4] = r;
      out[i * 4 + 1] = g;
      out[i * 4 + 2] = b;
      out[i * 4 + 3] = 255;
    }
    return out;
  }

  @override
  Uint8List get rgba => _rgba!;

  @override
  int get normalSize => size;

  @override
  Uint8List get normalRgba => _normal!;
}
