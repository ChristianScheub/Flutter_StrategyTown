import 'dart:math' as math;

// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../map_render_input.dart';
import '../scene_layer.dart';
import 'scene_layers.dart';

/// The map in the 3D engine. First version: an empty landscape (a ground plane,
/// the sun, the camera over the place the game looks at). Terrain, props, models
/// and the controls follow in later steps (see docs/realistic-map/STATUS.md).
class SceneMapView extends StatefulWidget {
  final MapRenderInput input;

  const SceneMapView({super.key, required this.input});

  @override
  State<SceneMapView> createState() => _SceneMapViewState();
}

class _SceneMapViewState extends State<SceneMapView> {
  final Scene _scene = Scene();
  List<SceneLayer> _layers = const [];
  bool _disposed = false;
  bool _attached = false;
  double _time = 0;

  @override
  void initState() {
    super.initState();
    // A big plane far below the terrain: what shows at the edge of the world.
    _scene.add(Node(
      mesh: Mesh(PlaneGeometry(width: 4000, depth: 4000, segmentsX: 1, segmentsZ: 1), _ground()),
    )..position = vm.Vector3(0, -2, 0));
    _attachLayers().catchError((Object e, StackTrace st) {
      debugPrint('Realistic map layers failed: $e');
    });
    _scene.directionalLight = DirectionalLight(
      direction: vm.Vector3(-0.55, -0.7, -0.5),
      color: vm.Vector3(1.0, 0.94, 0.82),
      intensity: 3.2,
    );
  }

  static PhysicallyBasedMaterial _ground() => PhysicallyBasedMaterial()
    ..roughnessFactor = 0.95
    ..metallicFactor = 0.0
    ..setBaseColor(const Rgba(0.30, 0.45, 0.20));

  Future<void> _attachLayers() async {
    final layers = await buildSceneLayers();
    if (_disposed) {
      for (final layer in layers) {
        layer.dispose();
      }
      return;
    }
    _layers = layers;
    for (final layer in layers) {
      await layer.attach(_scene);
      if (_disposed) return;
    }
    _attached = true;
  }

  void _tick(Duration elapsed, double dt) {
    if (!_attached) return;
    _time = elapsed.inMicroseconds / 1e6;
    final frame = SceneFrame(
        input: widget.input, center: widget.input.map.cameraPosition, viewRadius: 40, time: _time);
    for (final layer in _layers) {
      layer.update(frame);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final layer in _layers) {
      layer.dispose();
    }
    _scene.dispose();
    super.dispose();
  }

  PerspectiveCamera _camera() {
    final at = widget.input.map.cameraPosition;
    const distance = 24.0;
    final pitch = 42 * math.pi / 180;
    return PerspectiveCamera(
      position: vm.Vector3(at.x.toDouble(), math.sin(pitch) * distance, at.y + math.cos(pitch) * distance),
      target: vm.Vector3(at.x.toDouble(), 0, at.y.toDouble()),
      fovRadiansY: 32 * math.pi / 180,
    );
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        SceneView(_scene, camera: _camera(), onTick: _tick),
        const Positioned(
          left: 0,
          right: 0,
          bottom: 96,
          child: IgnorePointer(
            child: Center(
              child: Text('Realistic map (beta): terrain and models are coming',
                  style: TextStyle(color: Colors.white70, fontSize: 12, decoration: TextDecoration.none)),
            ),
          ),
        ),
      ]);
}
