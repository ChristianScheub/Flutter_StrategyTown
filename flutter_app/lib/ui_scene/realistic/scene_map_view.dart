import 'dart:math' as math;

// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../map_render_input.dart';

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

  @override
  void initState() {
    super.initState();
    _scene.add(Node(
      mesh: Mesh(PlaneGeometry(width: 400, depth: 400, segmentsX: 1, segmentsZ: 1), _ground()),
    ));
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

  @override
  void dispose() {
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
        SceneView(_scene, camera: _camera()),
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
