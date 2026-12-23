import 'package:flutter_city_frontend/ui_scene/overlays/fog_plan.dart';
import 'package:flutter_city_frontend/ui_scene/overlays/ground_shapes.dart';
import 'package:flutter_city_frontend/ui_scene/overlays/overlay_style.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/chunk_key.dart';
import 'package:flutter_city_frontend/widgets/explored_area.dart' show ExploredArea;
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  bool exploredX(Position p) => p.x >= 0 && p.x < 20; // explored: columns 0..19
  bool seesX(Position p) => p.x >= 0 && p.x < 8; // in sight: columns 0..7

  test('without both questions the fog is off', () {
    expect(const FogQuestions().isOff, isTrue);
    expect(FogQuestions(explored: exploredX).isOff, isFalse);
    expect(const FogQuestions().codeAt(const Position(x: 3, y: 3)), FogCode.clear);
  });

  test('unexplored tiles are dark; explored tiles out of sight are dim only with fog of war', () {
    final noFog = FogQuestions(explored: exploredX);
    expect(noFog.codeAt(const Position(x: -1, y: 0)), FogCode.dark);
    expect(noFog.codeAt(const Position(x: 12, y: 0)), FogCode.clear);
    final fog = FogQuestions(explored: exploredX, inSight: seesX);
    expect(fog.codeAt(const Position(x: -1, y: 0)), FogCode.dark);
    expect(fog.codeAt(const Position(x: 12, y: 0)), FogCode.dim);
    expect(fog.codeAt(const Position(x: 3, y: 0)), FogCode.clear);
    // Fog of war without an explored area dims what is out of sight.
    expect(FogQuestions(inSight: seesX).codeAt(const Position(x: 12, y: 0)), FogCode.dim);
  });

  test('a chunk holds one code per tile of its 16 x 16 tiles', () {
    final rules = FogQuestions(explored: exploredX, inSight: seesX);
    final c = FogChunk.compute(const ChunkKey(0, 0), rules);
    expect(c.codes.length, FogChunk.span * FogChunk.span);
    expect(c.count(FogCode.clear), 8 * 16);
    expect(c.count(FogCode.dim), 8 * 16);
    expect(c.count(FogCode.dark), 0);
    final west = FogChunk.compute(const ChunkKey(-1, 0), rules);
    expect(west.count(FogCode.dark), 256);
    expect(west.codeOf(0, 0), FogCode.clear); // the rim reaches into the next chunk
    final east = FogChunk.compute(const ChunkKey(1, 0), rules); // columns 16..31
    expect(east.count(FogCode.dim), 4 * 16);
    expect(east.count(FogCode.dark), 12 * 16);
    expect(east.codeOf(17, 5), FogCode.dim);
    expect(east.codeOf(25, 5), FogCode.dark);
    expect(c.isClear, isFalse);
    expect(FogChunk.compute(const ChunkKey(0, 0), FogQuestions(explored: (_) => true)).isClear, isTrue);
  });

  test('chunks with the same codes are equal, a changed tile makes them differ', () {
    final a = FogChunk.compute(const ChunkKey(0, 0), FogQuestions(explored: exploredX));
    final b = FogChunk.compute(const ChunkKey(0, 0), FogQuestions(explored: exploredX));
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    final c = FogChunk.compute(const ChunkKey(0, 0), FogQuestions(explored: (p) => p.x < 9));
    expect(a, isNot(c));
    expect(a, isNot(FogChunk.compute(const ChunkKey(1, 0), FogQuestions(explored: exploredX))));
  });

  test('the mesh has one cell grid per fogged tile, in 16 steps; clear tiles are left out', () {
    final rules = FogQuestions(explored: exploredX, inSight: seesX);
    final c = FogChunk.compute(const ChunkKey(0, 0), rules);
    final out = ShapeBuffer();
    var steps = 0;
    for (final _ in c.build(out, (x, z) => 0)) {
      steps++;
    }
    expect(steps, 16);
    expect(out.vertexCount % 9, 0);
    expect(out.triangleCount, out.vertexCount ~/ 9 * 8);
    // Columns 0..5 lie too far from the edge at column 8 to be touched.
    expect(out.vertexCount, lessThan(12 * 16 * 9));
    expect(out.vertexCount, greaterThanOrEqualTo(8 * 16 * 9));
  });

  test('the edges are soft: the veil runs from clear over out of sight to dark', () {
    final c = FogChunk.compute(const ChunkKey(1, 0), FogQuestions(explored: exploredX, inSight: seesX)); // columns 16..31
    final dim = c.colourAt(16, 8), dark = c.colourAt(28, 8);
    expect(dim.a, closeTo(OverlayStyle.fogOutOfSight, 1e-9));
    expect(dark.a, closeTo(OverlayStyle.fogUnexplored, 1e-9));
    expect(dark.r, lessThan(dim.r)); // the unexplored is darker, too
    final alphas = [for (var x = 17.0; x <= 23; x += 0.25) c.colourAt(x, 8).a];
    expect(alphas.first, closeTo(dim.a, 0.02));
    expect(alphas.last, closeTo(dark.a, 0.02));
    // No jump from one tile to the next: the step of a quarter tile stays small.
    for (var i = 1; i < alphas.length; i++) {
      expect((alphas[i] - alphas[i - 1]).abs(), lessThan(0.16));
    }
    expect(alphas.where((a) => a > dim.a + 0.05 && a < dark.a - 0.05).length, greaterThan(2));
  });

  test('neighbouring chunks meet without a seam', () {
    final rules = FogQuestions(explored: (p) => p.x + p.y < 30, inSight: (p) => p.x < 14);
    final west = FogChunk.compute(const ChunkKey(0, 0), rules), east = FogChunk.compute(const ChunkKey(1, 0), rules);
    for (var z = -0.5; z <= 15.5; z += 0.5) {
      expect(east.colourAt(15.5, z), west.colourAt(15.5, z));
    }
  });

  test('the mesh follows the height of the ground', () {
    final c = FogChunk.compute(const ChunkKey(0, 0), FogQuestions(explored: (_) => false));
    final out = ShapeBuffer();
    for (final _ in c.build(out, (x, z) => x * 0.1)) {}
    final part = out.parts.first;
    for (var i = 0; i < part.vertexCount; i += 37) {
      expect(part.positions[i * 3 + 1], closeTo(part.positions[i * 3] * 0.1 + OverlayStyle.fogLift, 1e-5));
    }
  });

  test('without fog of war nothing is dark, though only part of the world was explored', () {
    final area = ExploredArea()..restore([ExploredArea.keyOf(0, 0)]);
    final state = FogSignature.of(area, null);
    area.showAll = true;
    expect(FogSignature.of(area, null), isNot(state));
    expect(area.mask, isNull);
    expect(area.shows(const Position(x: 500, y: 500)), isTrue);
  });

  test('signature: changes with the explored area and the sight function, not otherwise', () {
    final area = ExploredArea();
    bool seesA(Position p) => true;
    final s0 = FogSignature.of(area, seesA);
    expect(FogSignature.of(area, seesA), s0);
    area.restore(const []);
    expect(FogSignature.of(area, seesA), s0);
    area.restore([5000 * 10001 + 5000]); // an anchor at tile (0, 0)
    expect(area.count, greaterThan(0));
    expect(FogSignature.of(area, seesA), isNot(s0));
    area.clear();
    expect(FogSignature.of(area, seesA), s0);
    expect(FogSignature.of(null, seesA), isNot(s0));
    expect(FogSignature.of(area, (p) => false), isNot(s0));
    expect(FogSignature.of(area, null), isNot(s0));
    // The same method of the same object counts as the same function.
    final o = _Sight();
    expect(FogSignature.of(area, o.sees), FogSignature.of(area, o.sees));
  });
}

class _Sight {
  bool sees(Position p) => true;
}
