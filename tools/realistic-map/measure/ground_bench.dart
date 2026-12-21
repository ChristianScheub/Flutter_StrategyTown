import 'package:flutter_city_frontend/ui_scene/terrain/chunk_key.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/ground_recipe.dart';
import 'package:game_core/game_core.dart';

// Times the ground baker without a browser (about 3 s of Node): the milliseconds per chunk at 1024 and at 256 px, and a
// checksum over the colour and the normal bytes (the colour bytes of a speed-up must not change).
//   cp tools/realistic-map/measure/ground_bench.dart flutter_app/tool_tmp/ && cd flutter_app
//   dart compile js -O4 -o /tmp/ground_bench.js tool_tmp/ground_bench.dart && node /tmp/ground_bench.js
// Compile with --no-minify and run node with --cpu-prof to see which function costs what. The first chunk of a run is slower (JIT).
void main() {
  final map = TileMap(seed: 7);
  final baker = RecipeGroundBaker();
  for (final size in [1024, 256]) {
    final times = <int>[];
    var check = 0;
    for (var i = 0; i < 6; i++) {
      final sw = Stopwatch()..start();
      final job = baker.start(map, ChunkKey(i, 2 - i), size: size);
      job.step(size);
      times.add(sw.elapsedMilliseconds);
      for (var k = 0; k < job.rgba.length; k++) {
        check = (check * 31 + job.rgba[k]) & 0xffffff;
      }
      for (var k = 0; k < job.normalRgba.length; k++) {
        check = (check * 31 + job.normalRgba[k]) & 0xffffff;
      }
    }
    // ignore: avoid_print
    print('size $size ms per chunk: $times check $check');
  }
}
