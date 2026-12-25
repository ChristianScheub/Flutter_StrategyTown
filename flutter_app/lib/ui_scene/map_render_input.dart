import 'package:flutter/foundation.dart' show ValueListenable, VoidCallback;
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:flutter/widgets.dart' show Rect;
import 'package:game_core/game_core.dart';

import '../ui3d/camera/iso_camera.dart' show TileRect;
import '../ui3d/hud/faction_view.dart' show FactionView;
import '../ui3d/plan/wall_plan_draft.dart' show WallPlanView;
import '../ui3d/render/city_zones.dart';
import '../ui3d/render/land_signs.dart';
import '../ui3d/render/territory_view.dart';
import '../ui3d/render/defense_view.dart';
import '../ui3d/render/scene_painter.dart' show PlacementGhost;
import '../ui3d/widgets/game_map_3d.dart' show MapTileInput;
import '../ui3d/widgets/free_view.dart' show BlockedAreas;
import '../widgets/map_description.dart';

/// Everything a map renderer is given to draw the map and to report taps back.
///
/// It is the same for every renderer, so the game screen builds it once and the
/// chosen [MapRenderer] turns it into a widget. [map] describes the game state
/// (tiles, units, buildings, selection, fog of war, routes) and carries the
/// callbacks for taps; the other fields are the overlays and layout hints the
/// screen adds on top.
class MapRenderInput {
  final MapDescription map;
  final ValueListenable<PlacementGhost?>? ghost;
  final ValueListenable<WallPlanView?>? wallPlan;
  final MapTileInput? planInput;
  final ValueListenable<TileRect?>? frame;
  final ValueListenable<List<Rect>>? covered;
  final BlockedAreas? blocked;
  final ValueListenable<bool>? holdView;
  final DefenseView? defense;
  final CityZoneView? cityZones;

  /// The borders of the land the player knows (null: none, or the layer is off).
  final TerritoryView? territory;

  /// Whether the whole land is tinted and whether the pieces of land carry name signs, with their switches (design A).
  final bool landTint, landNames;
  final VoidCallback? onLandTint, onLandNames;

  /// The name signs of the pieces of land (empty: none).
  final List<LandSign> landSigns;

  /// The end of a game: the own borders shine in gold and the map shows none of its controls.
  final bool ending;
  final Position? focusTarget;
  final Set<Position>? attackTargets;
  final void Function(Position at, UnitType type)? onTroopTap;
  final Set<String> concealed;
  final Set<String> passengers;
  final EdgeInsets controlsInsets;
  final bool showPosition;

  /// The factions of the scenario (the colours of their land on the mini map and the overview); null: none.
  final FactionView? factions;

  /// Called once when the renderer cannot draw and shows the classic map instead.
  final void Function(Object reason)? onFallback;

  const MapRenderInput({
    required this.map,
    this.ghost,
    this.wallPlan,
    this.planInput,
    this.frame,
    this.covered,
    this.blocked,
    this.holdView,
    this.defense,
    this.cityZones,
    this.territory,
    this.ending = false,
    this.landTint = false,
    this.landNames = false,
    this.landSigns = const [],
    this.onLandTint,
    this.onLandNames,
    this.focusTarget,
    this.attackTargets,
    this.onTroopTap,
    this.concealed = const {},
    this.passengers = const {},
    this.controlsInsets = EdgeInsets.zero,
    this.showPosition = true,
    this.factions,
    this.onFallback,
  });
}
