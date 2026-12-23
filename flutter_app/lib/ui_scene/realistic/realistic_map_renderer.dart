import 'package:flutter/widgets.dart';

import '../map_render_input.dart';
import '../map_renderer.dart';
import '../quality/map_quality.dart';
import 'scene_gate.dart';
import 'scene_map_view.dart';

/// The renderer that draws the map with the 3D engine (flutter_scene). It falls
/// back to the classic map when the engine cannot start.
class RealisticMapRenderer implements MapRenderer {
  const RealisticMapRenderer();

  @override
  Widget build(MapRenderInput input, {Key? key}) => ListenableBuilder(
        key: key,
        listenable: MapQualityControl.instance,
        builder: (_, __) {
          // Another level chosen by the player: the map is built again from scratch, also after it failed.
          final epoch = MapQualityControl.instance.epoch;
          return SceneGate(
            retry: epoch,
            onFallback: input.onFallback,
            fallback: (_) => const ClassicMapRenderer().build(input),
            builder: (_) => SceneMapView(key: ValueKey(epoch), input: input),
          );
        },
      );
}
