import 'package:flutter/widgets.dart';

import '../ui3d/widgets/game_map_3d.dart';
import 'map_render_input.dart';
import 'map_style.dart';
import 'realistic/realistic_map_renderer.dart';

/// Draws the map. The game screen picks one by the player's [MapStyle]; a
/// renderer knows nothing about the game rules, it only turns a
/// [MapRenderInput] into a widget and reports taps through the callbacks of
/// `input.map`.
///
/// A renderer other than the classic one that cannot start (no GPU support, an
/// error) shows the classic map and calls `input.onFallback` once.
abstract interface class MapRenderer {
  Widget build(MapRenderInput input, {Key? key});
}

/// The renderer of the tilted 3D map drawn with the canvas (the default).
class ClassicMapRenderer implements MapRenderer {
  const ClassicMapRenderer();

  @override
  Widget build(MapRenderInput input, {Key? key}) => GameMap3D.fromDescription(input.map,
      key: key,
      ghost: input.ghost,
      wallPlan: input.wallPlan,
      planInput: input.planInput,
      frame: input.frame,
      covered: input.covered,
      blocked: input.blocked,
      holdView: input.holdView,
      defense: input.defense,
      cityZones: input.cityZones,
      territory: input.territory,
      ending: input.ending,
      landTint: input.landTint,
      landNames: input.landNames,
      landSigns: input.landSigns,
      onLandTint: input.onLandTint,
      onLandNames: input.onLandNames,
      focusTarget: input.focusTarget,
      attackTargets: input.attackTargets,
      onTroopTap: input.onTroopTap,
      concealed: input.concealed,
      passengers: input.passengers,
      controlsInsets: input.controlsInsets,
      showPosition: input.showPosition,
      factions: input.factions);
}

/// The renderer for a style.
MapRenderer mapRendererOf(MapStyle style) => switch (style) {
      MapStyle.classic => const ClassicMapRenderer(),
      MapStyle.realistic => const RealisticMapRenderer(),
    };
