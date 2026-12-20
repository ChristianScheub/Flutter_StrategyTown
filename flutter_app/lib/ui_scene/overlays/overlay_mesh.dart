import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:game_core/game_core.dart' show TileMap;

import '../terrain/terrain_height.dart';
import 'ground_shapes.dart';

/// The material of a translucent unlit overlay that lies on the ground: vertex
/// colours give the colours and alphas, `depthLayer = 1` keeps it from fighting
/// the terrain, and [renderOrder] puts it over the water plane (order 0).
UnlitMaterial overlayMaterial({double renderOrder = 1}) {
  final m = UnlitMaterial()
    ..alphaMode = AlphaMode.blend
    ..doubleSided = true
    ..depthLayer = 1
    ..renderOrder = renderOrder;
  m.setBaseColor(const Rgba(1, 1, 1, 1));
  return m;
}

/// The ground height the overlays follow: the terrain, but never below the
/// water level (an overlay over water lies on the water).
HeightFn groundHeightFn(TileMap map) =>
    (x, z) => math.max(TerrainHeight.at(map, x, z), TerrainHeight.waterLevel);

/// The nodes that show one [ShapeBuffer] (one node per part). [show] replaces
/// what was shown, [clear] removes it; nothing is kept besides the nodes.
class OverlayMesh {
  final Scene scene;
  final Material material;
  final List<Node> _nodes = [];

  OverlayMesh(this.scene, this.material);

  bool get isShown => _nodes.isNotEmpty;

  void show(ShapeBuffer buffer) {
    final fresh = <Node>[];
    for (final part in buffer.parts) {
      if (part.vertexCount == 0 || part.triangleCount == 0) continue;
      final geometry = MeshGeometry.fromArrays(
        positions: part.positionData,
        colors: part.colorData,
        indices: part.indices,
        retainCpuData: false,
      );
      fresh.add(Node(mesh: Mesh(geometry, material))..shadowCastingMode = ShadowCastingMode.off);
    }
    clear();
    for (final n in fresh) {
      scene.add(n);
      _nodes.add(n);
    }
  }

  void clear() {
    for (final n in _nodes) {
      scene.remove(n);
    }
    _nodes.clear();
  }
}
