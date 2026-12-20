// Bakes a 3 x 3 block of ground chunks of a generated world and writes the
// colour texture as a binary PPM (P6), so the recipe can be looked at without
// the 3D engine. Also prints the time of one chunk bake.
//
// Usage (from flutter_app/):
//   dart run tool/bake_preview.dart [seed] [chunkSize] [output.ppm]
//
// Convert with: python3 -c "from PIL import Image; Image.open('x.ppm').save('x.png')"

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_city_frontend/ui_scene/terrain/chunk_key.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/ground_bake_job.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/ground_recipe.dart';
import 'package:game_core/game_core.dart';

void main(List<String> args) {
  final seed = args.isNotEmpty ? int.parse(args[0]) : 42;
  final size = args.length > 1 ? int.parse(args[1]) : 512;
  final output = args.length > 2 ? args[2] : 'ground_preview.ppm';

  final map = TileMap(seed: seed);
  final baker = RecipeGroundBaker();
  const centre = ChunkKey(0, 0);

  final width = size * 3;
  final height = size * 3;
  final pixels = Uint8List(width * height * 3);
  final timings = <int>[];

  for (var bz = 0; bz < 3; bz++) {
    for (var bx = 0; bx < 3; bx++) {
      final key = ChunkKey(centre.cx + bx - 1, centre.cz + bz - 1);
      final watch = Stopwatch()..start();
      final job = baker.start(map, key, size: size);
      while (!job.isDone) {
        job.step(16);
      }
      watch.stop();
      timings.add(watch.elapsedMicroseconds);
      _copyInto(job, pixels, width, bx * size, bz * size);
    }
  }

  final header = 'P6\n$width $height\n255\n'.codeUnits;
  final file = File(output);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync([...header, ...pixels]);

  final mean = timings.reduce((a, b) => a + b) / timings.length / 1000;
  final worst = timings.reduce((a, b) => a > b ? a : b) / 1000;
  stdout.writeln('seed $seed, chunk size $size, 9 chunks -> $output');
  stdout.writeln('bake time per chunk: mean ${mean.toStringAsFixed(1)} ms, worst ${worst.toStringAsFixed(1)} ms');
}

/// Copies the RGBA bytes of [job] into an RGB image at ([ox], [oy]).
void _copyInto(GroundBakeJob job, Uint8List image, int width, int ox, int oy) {
  final rgba = job.rgba;
  final size = job.size;
  for (var j = 0; j < size; j++) {
    for (var i = 0; i < size; i++) {
      final src = (j * size + i) * 4;
      final dst = ((oy + j) * width + ox + i) * 3;
      image[dst] = rgba[src];
      image[dst + 1] = rgba[src + 1];
      image[dst + 2] = rgba[src + 2];
    }
  }
}
