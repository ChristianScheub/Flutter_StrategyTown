import '../scene_layer.dart';
import '../terrain/solid_ground_baker.dart';
import '../terrain/terrain_layer.dart';

/// The layers of the realistic map, from the ground up. Each package adds its
/// layer here (one line); the order is the order of [SceneLayer.attach].
List<SceneLayer> defaultSceneLayers() => [
      TerrainLayer(baker: const SolidGroundBaker()),
    ];
