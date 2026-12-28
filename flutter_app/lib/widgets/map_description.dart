import '../ui3d/hud/arrival_news.dart';
import '../ui3d/hud/waiting_units.dart';
import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:game_core/game_core.dart';

import '../services/auto_harvest/auto_travel_service.dart';
import '../ui3d/render/air_bases_view.dart';
import '../ui3d/render/building_eras.dart';
import '../ui3d/render/event_marks.dart';
import 'explore_marks.dart';
import 'explored_area.dart';
import 'founding_view.dart';
import 'map_controller.dart';
import '../ui3d/render/place_signs.dart';

/// What a map shows and where its taps go: the game screen builds it, the map
/// renderer draws it.
class MapDescription {
  final TileMap map;
  final List<Unit> units;
  final List<Building> buildings;

  /// The aircraft on their bases: not among [units] and [enemyUnits], the base carries their number.
  final List<AirBaseBadge> airBases;

  /// The reach of the flight whose target is being picked: its base and radius (null: none).
  final (Position, int)? flight;

  /// The areas patrolling fighters intercept in: their centre, and whether the patrol is one's own.
  final List<(Position, bool, int)> patrolAreas;

  /// The chosen target of an order of aircraft that is no attack: a light crosshair (an attack has the red one).
  final Position? airAim;
  final Position cameraPosition;
  final String? selectedUnitId;

  /// "Send to…" waits for its destination: every tap means its tile.
  final bool picksTile;

  /// Whether the selected troop can be sent to board an own ship there (see [TapResolver.boards]).
  final bool Function(Position at)? boards;

  /// Whether a tap on the own things there adds them to a group (see [TapResolver.gathers]).
  final bool Function(Position at)? gathers;

  /// Every tap on a thing or tile of the map, before what it does.
  final void Function(Position at)? onTapAt;
  final String? selectedBuildingId;
  final Position? selectedTilePosition;
  final List<Position> validMovePositions;

  /// While a group is gathered: the tiles with units that can join it (false) or are in it (true), each with its mark.
  final Map<Position, bool> gather;

  /// Sea mines the player can see (own ones, and enemy ones next to a boat).
  final List<Position> mines;
  final Function(Position) onTileTap;
  final Function(String) onUnitTap;
  final Function(String) onBuildingTap;
  final GameMapController? controller;
  final List<Unit>? enemyUnits;
  final List<Building>? enemyBuildings;

  /// What the player has seen so far (for the mini map); none: no mini map.
  final ExploredArea? explored;

  /// With fog of war: whether the player sees a tile now (others' things
  /// elsewhere are drawn as remembered, faded). Null: no fog of war.
  final bool Function(Position p)? inSight;

  /// Where own travelling units are going (a flag on each tile).
  final List<Position> travelDestinations;

  /// Planned ways of own travelling units (a line with the turn stops).
  final List<TravelRoute> travelRoutes;

  /// Where own exploring units are heading (a flag and a dashed line each).
  final List<ExploreMark> exploreMarks;

  /// Where the settler autopilot takes the player's settlers (the tile outlined, a gold flag, a name).
  final List<SettlerSite> settlerSites;

  /// The player's rally points (a flag and the building's name on each tile).
  final List<RallyFlag> rallyFlags;

  /// Units of a mission on their way (see the HUD's arrival card).
  final List<Coming> arrivals;

  /// The ground the current goals of a mission are about, outlined on the map.
  final List<Area> goalAreas;

  /// The names on the map: the cities and the places a mission names.
  final List<PlaceSign> signs;

  /// What the units of a kind are called where they stand together, for the chooser of a tile (null: by their kind).
  final String Function(UnitType type, List<Unit> units)? unitName;

  /// The player's own units a mission names.
  final List<WaitingUnit> named;
  final List<WaitingUnit> waiting;
  final void Function(Position?)? onNearWaiting;

  /// The way from the selected building to its rally point (empty: none).
  final List<Position> rallyPath;

  /// While a settler is selected in a game with a city gap: the zones round
  /// the cities and the free sites (null: none).
  final FoundingView? founding;

  /// Opens the world overview (a button under the mini map; null: none).
  final VoidCallback? onOverview;

  /// Whether the borders of the land are shown, and the switch for it (null: no switch).
  final bool territoryOn;
  final VoidCallback? onTerritory;

  /// Ruins, the sword's reach and a plague (random events; null: none).
  final EventMarks? eventMarks;

  /// The eras the buildings are drawn in (each owner's).
  final BuildingEras eras;

  const MapDescription({
    this.eras = BuildingEras.none,
    this.controller,
    required this.map,
    required this.units,
    required this.buildings,
    this.airBases = const [],
    this.flight,
    this.patrolAreas = const [],
    this.airAim,
    required this.cameraPosition,
    this.selectedUnitId,
    this.picksTile = false,
    this.boards,
    this.gathers,
    this.onTapAt,
    this.selectedBuildingId,
    this.selectedTilePosition,
    this.validMovePositions = const [],
    this.gather = const {},
    this.mines = const [],
    required this.onTileTap,
    required this.onUnitTap,
    required this.onBuildingTap,
    this.enemyUnits,
    this.enemyBuildings,
    this.explored,
    this.inSight,
    this.travelDestinations = const [],
    this.travelRoutes = const [],
    this.exploreMarks = const [],
    this.settlerSites = const [],
    this.rallyFlags = const [],
    this.arrivals = const [],
    this.goalAreas = const [],
    this.signs = const [],
    this.named = const [],
    this.unitName,
    this.waiting = const [],
    this.onNearWaiting,
    this.rallyPath = const [],
    this.founding,
    this.onOverview,
    this.territoryOn = true,
    this.onTerritory,
    this.eventMarks,
  });
}

/// A rally point on the map.
class RallyFlag {
  final Position position;
  final String label;
  const RallyFlag(this.position, this.label);

  @override
  bool operator ==(Object other) => other is RallyFlag && other.position == position && other.label == label;

  @override
  int get hashCode => Object.hash(position, label);
}

/// A city site a settler of the autopilot is heading for.
class SettlerSite {
  final Position position;
  final String label;
  const SettlerSite(this.position, this.label);
}
