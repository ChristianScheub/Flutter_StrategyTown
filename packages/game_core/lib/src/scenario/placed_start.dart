part of 'scenario.dart';

/// One building or unit at its place on the sketch of a mission.
final class Piece {
  const Piece.building(BuildingType this.building, this.x, this.y, {this.level = 1})
      : unit = null,
        tag = null;
  const Piece.unit(UnitType this.unit, this.x, this.y, {this.tag})
      : building = null,
        level = 1;

  final BuildingType? building;
  final UnitType? unit;
  final int x, y, level;

  /// The group a unit belongs to (the goals ask for it).
  final String? tag;

  Position get position => Position(x: x, y: y);
}

/// One side of a mission: who plays it (see [Seat]; its id is also the faction id of the alliances and wars), what the
/// mission says about a computer side ([role], [brief]), and what it starts with.
final class Side {
  const Side(this.seat, this.pieces, {this.role, this.brief, this.techs = const {}, this.stock})
      : assert((brief != null) == (role == SeatRole.directed), 'a directed side has a brief, no other side');

  final Seat seat;
  final List<Piece> pieces;
  final SeatRole? role;

  /// What a directed side does where no order applies; the mission puts it into its `Objectives.briefs`.
  final SideBrief? brief;

  /// The technologies it knows; a side with any needs a library among its [pieces], else they are forgotten.
  final Set<String> techs;

  /// Its resources (null: the free game's).
  final Map<ResourceType, int>? stock;
}

/// A sketched map (registered under [mapId], see `Maps.register` and `SketchWorld`) with everything placed by hand.
final class PlacedStart extends StartKind {
  const PlacedStart({required this.mapId, required this.rows, required this.sides, this.ruins = const [], this.fogOfWar = false, this.worldSeed = 1});

  final String mapId;

  /// The sketch of the map (see `SketchWorld`).
  final List<String> rows;

  /// The sides in the order the players are made; the first human seat is the player.
  final List<Side> sides;

  /// Places of ruins the player can find.
  final List<(int, int)> ruins;
  final bool fogOfWar;

  /// Always the same, so a mission is the same map at every start.
  final int worldSeed;
}

/// The start of a mission: nothing to choose.
final class PlacedPlan extends StartPlan {
  PlacedPlan({required this.scenario, required super.defaultSetting})
      : start = scenario.start is PlacedStart ? scenario.start as PlacedStart : throw ArgumentError('${scenario.id} is not a placed scenario');

  final Scenario scenario;
  final PlacedStart start;
}
