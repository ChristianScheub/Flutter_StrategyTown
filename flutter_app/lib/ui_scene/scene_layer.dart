import 'package:flutter_scene/scene.dart';
import 'package:game_core/game_core.dart';

import 'camera/view_volume.dart';
import 'map_render_input.dart';

/// What a layer is told on every frame (see [SceneLayer.update]).
class SceneFrame {
  /// The game as the map shows it (tiles, units, buildings, fog, selection).
  final MapRenderInput input;

  /// The tile in the middle of the view; also what the camera looks at.
  final Position center;

  /// How many tiles from [center] to the edge of the view (a layer keeps what is
  /// within about this far and may drop the rest).
  final double viewRadius;

  /// Seconds since the layer was attached (for the work done over frames).
  final double time;

  /// The time of what moves by itself (waves, turning parts, pulsing marks, walking units): [time], but standing while the map
  /// stands [still].
  final double motionTime;

  /// The map stands still (rounds run on their own): everything is shown where it ends up.
  final bool still;

  /// What is on the screen; null when not known, then everything within [viewRadius] counts as seen.
  final ViewVolume? view;

  /// The camera zoom (1 = default distance, 2 = twice as close).
  final double zoom;

  const SceneFrame(
      {required this.input,
      required this.center,
      required this.viewRadius,
      required this.time,
      this.zoom = 1,
      double? motionTime,
      this.still = false,
      this.view})
      : motionTime = motionTime ?? time;
}

/// One part of the realistic map: terrain, water, plants, buildings and so on.
///
/// The map view owns the [Scene] and a list of layers. A layer adds its nodes to
/// the scene in [attach], keeps them up to date in [update] (called on every
/// frame; it must be cheap when nothing changed and must never block the frame:
/// heavy work is done in pieces or on an isolate), and removes everything in
/// [dispose]. A layer knows nothing about other layers; the one thing they share
/// is the height of the ground ([TerrainHeight]).
abstract interface class SceneLayer {
  /// A short name for logs and the status page.
  String get name;

  /// Called once, after the engine runs. Add nodes to [scene].
  Future<void> attach(Scene scene);

  void update(SceneFrame frame);

  /// Called once; free everything the layer holds (nodes, textures, caches).
  void dispose();
}

/// A layer that can say it is still loading or building something. While any
/// layer is busy the map keeps the full frame rate (see `FramePacer`), because
/// the work is done a slice per frame.
abstract interface class BusyLayer {
  bool get busy;
}

/// A layer that can say whether something moves by itself on the screen right now (waves, turning
/// parts, walking units, pulsing marks). While no layer animates and nothing else happens, the
/// map is a still picture and `FramePacer` renders it at a very low rate; the moment any layer
/// animates, the idle rate returns.
abstract interface class AnimatedLayer {
  bool get animating;
}
