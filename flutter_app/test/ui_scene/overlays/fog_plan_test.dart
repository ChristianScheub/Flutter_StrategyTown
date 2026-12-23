import 'package:flutter_city_frontend/ui_scene/overlays/fog_plan.dart';
import 'package:flutter_city_frontend/ui_scene/overlays/ground_shapes.dart';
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
    expect(c.codes.length, 256);
    expect(c.count(FogCode.clear), 8 * 16);
    expect(c.count(FogCode.dim), 8 * 16);
    expect(c.count(FogCode.dark), 0);
    final west = FogChunk.compute(const ChunkKey(-1, 0), rules);
    expect(west.count(FogCode.dark), 256);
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

  test('the mesh has one cell grid per fogged tile, two colours, in 16 steps', () {
    final rules = FogQuestions(explored: exploredX, inSight: seesX);
    final c = FogChunk.compute(const ChunkKey(0, 0), rules);
    final out = ShapeBuffer();
    var steps = 0;
    for (final _ in c.build(out, (x, z) => 0)) {
      steps++;
    }
    expect(steps, 16);
    expect(out.vertexCount, 128 * 9);
    expect(out.triangleCount, 128 * 8);
    final alphas = {for (var i = 0; i < out.vertexCount; i++) out.parts.single.colors[i * 4 + 3]};
    expect(alphas.length, 1); // only dim tiles in this chunk
    final dark = FogChunk.compute(const ChunkKey(-1, 0), rules);
    final both = ShapeBuffer();
    for (final _ in dark.build(both, (x, z) => 0)) {}
    for (final _ in c.build(both, (x, z) => 0)) {}
    final all = {for (var i = 0; i < both.vertexCount; i++) both.parts.single.colors[i * 4 + 3]};
    expect(all.length, 2);
  });

  test('the mesh follows the height of the ground', () {
    final c = FogChunk.compute(const ChunkKey(0, 0), FogQuestions(explored: (_) => false));
    final out = ShapeBuffer();
    for (final _ in c.build(out, (x, z) => x * 0.1)) {}
    final part = out.parts.first;
    for (var i = 0; i < part.vertexCount; i += 37) {
      expect(part.positions[i * 3 + 1], closeTo(part.positions[i * 3] * 0.1 + 0.06, 1e-5));
    }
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
