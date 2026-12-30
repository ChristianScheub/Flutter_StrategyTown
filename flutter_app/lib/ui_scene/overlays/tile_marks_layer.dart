import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter_scene/scene.dart';

import '../../ui3d/camera/iso_camera.dart' show TileRect;
import '../../ui3d/theme/ui3d_theme.dart';
import '../scene_layer.dart';
import 'overlay_mesh.dart';
import 'tile_marks_plan.dart';

/// Flat coloured marks on the ground (over water: on its surface) of single tiles: where the selected unit
/// can move (green, with a rim), what can be attacked (red), the selected tile (yellow ring)
/// and the outline of the plan frame (pale). One mesh and one translucent
/// material per kind; a mesh is rebuilt only when the marks in view change (see
/// [TileMarkSnapshot]). The meshes follow [TerrainHeight].
class TileMarksLayer implements SceneLayer, AnimatedLayer {
  /// Seconds of one pulse of the alpha.
  static const double pulsePeriod = 1.8;

  Scene? _scene;
  bool _disposed = false;
  TileMarkSnapshot? _shown;
  final Map<TileMarkKind, _Overlay> _overlays = {};

  @override
  String get name => 'tile marks';

  @override
  Future<void> attach(Scene scene) async {
    if (_disposed) return;
    _scene = scene;
    for (final kind in TileMarkKind.values) {
      final style = _style(kind);
      final material = UnlitMaterial()
        ..alphaMode = AlphaMode.blend
        ..doubleSided = true
        ..depthLayer = 1
        ..renderOrder = style.renderOrder
        ..setBaseColor(Rgba.fromArgb32(style.color.withValues(alpha: style.alpha).toARGB32()));
      final node = Node(name: 'tile marks ${kind.name}')..visible = false
        ..shadowCastingMode = ShadowCastingMode.off;
      scene.add(node);
      _overlays[kind] = _Overlay(node, material, style);
    }
  }

  @override
  void update(SceneFrame frame) {
    final scene = _scene;
    if (scene == null || _disposed) return;
    final map = frame.input.map;
    final tiles = map.map;
    final snapshot = TileMarkSnapshot.of(
      moves: map.validMovePositions,
      attacks: frame.input.attackTargets,
      selection: map.selectedTilePosition,
      grouped: [for (final e in map.gather.entries) if (e.value) e.key],
      frame: _rectOf(frame.input.frame?.value),
      centre: frame.center,
      viewRadius: frame.viewRadius,
      groundKey: (tiles.seed, tiles.scenario),
    );
    if (snapshot != _shown) {
      _shown = snapshot;
      _rebuild(snapshot, groundHeightFn(tiles));
    }
    _pulse(frame.motionTime);
  }

  @override
  void dispose() {
    final scene = _scene;
    for (final overlay in _overlays.values) {
      if (scene != null) scene.remove(overlay.node);
      overlay.node.mesh = null;
    }
    _overlays.clear();
    _shown = null;
    _scene = null;
    _disposed = true;
  }

  void _rebuild(TileMarkSnapshot snapshot, GroundHeight ground) {
    for (final entry in _overlays.entries) {
      final overlay = entry.value;
      final mesh = TileMarksPlan.meshFor(entry.key, snapshot, ground);
      if (mesh.isEmpty) {
        overlay.node.mesh = null;
        overlay.node.visible = false;
        overlay.shown = false;
        continue;
      }
      // The old geometry is dropped with its mesh; CPU copies are not kept.
      final geometry = MeshGeometry.fromArrays(
        positions: mesh.positions,
        normals: mesh.normals,
        indices: mesh.indices,
        retainCpuData: false,
      );
      overlay.node.mesh = Mesh(geometry, overlay.material);
      overlay.node.visible = true;
      overlay.shown = true;
    }
  }

  /// Shown marks pulse.
  @override
  bool get animating => _overlays.values.any((o) => o.shown);

  /// A gentle pulse of the alpha of the shown marks.
  void _pulse(double time) {
    final wave = 0.5 + 0.5 * math.sin(2 * math.pi * time / pulsePeriod);
    for (final overlay in _overlays.values) {
      if (!overlay.shown) continue;
      final alpha = overlay.style.alpha * (1 - overlay.style.pulse + overlay.style.pulse * wave);
      overlay.material.setBaseColor(Rgba.fromArgb32(overlay.style.color.withValues(alpha: alpha).toARGB32()));
    }
  }

  static MarkRect? _rectOf(TileRect? r) =>
      r == null ? null : MarkRect(r.minX, r.minY, r.maxX, r.maxY);

  static _Style _style(TileMarkKind kind) {
    switch (kind) {
      case TileMarkKind.move:
        return const _Style(Ui3dTheme.moveTarget, alpha: 0.34, pulse: 0.25);
      case TileMarkKind.moveEdge:
        return const _Style(Ui3dTheme.moveTarget, alpha: 0.85, pulse: 0, renderOrder: 0.81);
      case TileMarkKind.attack:
        return const _Style(Ui3dTheme.attack, alpha: 0.4, pulse: 0.25);
      case TileMarkKind.selection:
        return const _Style(Ui3dTheme.selection, alpha: 0.95, pulse: 0.15);
      case TileMarkKind.frame:
        return const _Style(Color(0xFFE8EEF5), alpha: 0.6, pulse: 0);
    }
  }
}

class _Style {
  final Color color;
  final double alpha;

  /// How far the pulse takes the alpha down (0 for none).
  final double pulse;

  /// Where it is drawn: over the water plane (0), under the other overlays; the rim over its fill.
  final double renderOrder;

  const _Style(this.color, {required this.alpha, required this.pulse, this.renderOrder = 0.8});
}

class _Overlay {
  final Node node;
  final UnlitMaterial material;
  final _Style style;
  bool shown = false;

  _Overlay(this.node, this.material, this.style);
}
