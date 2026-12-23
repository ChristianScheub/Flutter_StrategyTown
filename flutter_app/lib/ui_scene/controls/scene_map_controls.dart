// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import '../../l10n/app_texts.dart';
import '../../ui3d/hud/hud_style.dart' show HudButton;
import '../../ui3d/hud/territory_layer.dart' show TerritoryLayerButton;
import '../../ui3d/hud/world_overview.dart' show WorldOverviewButton;
import '../camera/map_camera.dart';
import '../map_render_input.dart';
import 'scene_mini_map.dart';

/// The controls laid over the realistic map, at the same places as the classic
/// map: the position label (bottom left), the zoom buttons (left, centred),
/// the mini map with the world overview button under it (top left).
///
/// Only its own controls take taps: the rest of the map under it gets them.
/// Use it as a child of a [Stack] over the map.
class SceneMapControls extends StatelessWidget {
  final MapRenderInput input;
  final MapCamera camera;

  /// Zoom factors of the two zoom buttons.
  static const double zoomInFactor = 1.25;
  static const double zoomOutFactor = 0.8;

  const SceneMapControls({super.key, required this.input, required this.camera});

  /// Phones and tablets zoom with two fingers; the buttons are for mouse and
  /// trackpad, as on the classic map.
  static bool get _touchPlatform =>
      defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android;

  @override
  Widget build(BuildContext context) {
    final insets = input.controlsInsets;
    final explored = input.map.explored;
    final showMiniMap = explored != null && explored.count > 0;
    final phone = (MediaQuery.maybeSizeOf(context)?.width ?? 1000) < 600;
    final miniSize = phone ? const Size(118, 72) : const Size(184, 112);
    final overview = input.map.onOverview;

    return ListenableBuilder(
      listenable: camera.changes,
      builder: (context, _) {
        final centre = camera.centerTile;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (input.showPosition)
              Positioned(
                bottom: 10 + insets.bottom,
                left: 10 + insets.left,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      context.t('sceneMapControls:position', args: {'x': centre.x, 'y': centre.y}),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
            if (!_touchPlatform)
              Positioned(
                left: 10 + insets.left,
                top: insets.top,
                bottom: insets.bottom,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      HudButton(
                        key: const ValueKey('zoomIn'),
                        icon: Icons.add,
                        tooltip: context.t('sceneMapControls:zoomIn'),
                        onPressed: () => camera.zoomBy(zoomInFactor),
                      ),
                      const SizedBox(height: 8),
                      HudButton(
                        key: const ValueKey('zoomOut'),
                        icon: Icons.remove,
                        tooltip: context.t('sceneMapControls:zoomOut'),
                        onPressed: () => camera.zoomBy(zoomOutFactor),
                      ),
                    ],
                  ),
                ),
              ),
            // Nothing known yet: no mini map, else only its view frame would
            // stand there, like a broken sign.
            if (showMiniMap)
              Positioned(
                left: 8 + insets.left,
                top: 8 + insets.top,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SceneMiniMap(
                      map: input.map.map,
                      explored: explored,
                      myBuildings: input.map.buildings,
                      myUnits: input.map.units,
                      enemyBuildings: input.map.enemyBuildings ?? const [],
                      camera: camera,
                      size: miniSize,
                    ),
                    if (overview != null) ...[
                      const SizedBox(height: 6),
                      WorldOverviewButton(onPressed: overview),
                      if (input.map.onTerritory != null) ...[
                        const SizedBox(height: 6),
                        TerritoryLayerButton(on: input.map.territoryOn, onPressed: input.map.onTerritory!),
                      ],
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
