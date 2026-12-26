// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:game_core/game_core.dart' show Building, Unit;

import '../../l10n/app_texts.dart';
import '../../ui3d/hud/hud_style.dart' show HudButton;
import '../../ui3d/hud/territory_layer.dart' show TerritoryLayerButton;
import '../../ui3d/hud/world_overview.dart' show WorldOverviewButton;
import '../../ui3d/render/scene_painter.dart' show OwnerColors;
import '../../ui3d/render/world_picture.dart' show WorldLand;
import '../../ui3d/widgets/mini_map_3d.dart';
import '../camera/map_camera.dart';
import '../map_render_input.dart';

/// The controls laid over the realistic map, at the same places as the classic
/// map: the position label (bottom left), the zoom buttons (left, centred),
/// the mini map (the one of the classic map) with the world overview button
/// under it (top left).
///
/// Only its own controls take taps: the rest of the map under it gets them.
/// Use it as a child of a [Stack] over the map.
class SceneMapControls extends StatelessWidget {
  final MapRenderInput input;
  final MapCamera camera;

  /// Zoom factors of the two zoom buttons.
  static const double zoomInFactor = 1.25;
  static const double zoomOutFactor = 0.8;

  /// The player moves the view with one of these controls.
  final VoidCallback? onMoved;

  const SceneMapControls({super.key, required this.input, required this.camera, this.onMoved});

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
    final territory = input.territory;
    final land = territory == null || !showMiniMap
        ? null
        : WorldLand.of(territory,
            factions: input.factions,
            colors: OwnerColors.of({
              for (final b in input.map.enemyBuildings ?? const <Building>[]) b.ownerID,
              for (final u in input.map.enemyUnits ?? const <Unit>[]) u.ownerID,
            }));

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
                        onPressed: () {
                          onMoved?.call();
                          camera.zoomBy(zoomInFactor);
                        },
                      ),
                      const SizedBox(height: 8),
                      HudButton(
                        key: const ValueKey('zoomOut'),
                        icon: Icons.remove,
                        tooltip: context.t('sceneMapControls:zoomOut'),
                        onPressed: () {
                          onMoved?.call();
                          camera.zoomBy(zoomOutFactor);
                        },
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
                    MiniMap3D(
                      map: input.map.map,
                      explored: explored,
                      myBuildings: input.map.buildings,
                      myUnits: input.map.units,
                      enemyBuildings: input.map.enemyBuildings ?? const [],
                      view: MiniMapView(Offset(centre.x + 0.5, centre.y + 0.5), camera.groundCorners, bounded: true),
                      onJump: (p) {
                        onMoved?.call();
                        camera.flyTo(p);
                      },
                      arrivals: input.map.arrivals,
                      waiting: input.map.waiting,
                      size: miniSize,
                      land: land,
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
