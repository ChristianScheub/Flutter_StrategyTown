import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/units/unit.dart';
import 'city_area.dart';
import 'territory.dart';

/// Where a wounded unit stands, as far as healing goes (concept ConceptBorder.md, D-18): the share of the full rate it recovers
/// per round, as a fraction of what the owner's research gives (20 %, 30 % with research).
enum HealZone {
  /// Next to an own city centre (the centre tile and its four neighbours), or, for a combat unit, next to an own barracks.
  centre(1),

  /// On the rest of the core of an own city.
  core(0.5),

  /// On other land of the owner.
  ownLand(0.25),

  /// On land nobody owns: a quarter (the D-18 rate for land that is not the owner's, like [ownLand]), but only with the research
  /// that lets units recover anywhere.
  unclaimed(0.25),

  /// On the land of another player (allies too): nothing, also beside a barracks that stands there.
  foreign(0);

  const HealZone(this.share);

  /// The share of the full rate.
  final double share;
}

/// Which [HealZone] each unit stands in, from the buildings, the cores of the cities and the [Territory] of a state. The one
/// definition of "next to an own city centre" (the plague of the events asks it too).
final class HealZones {
  HealZones._(this._territory, this._area, this._centres, this._barracks);

  /// The zones of [state].
  factory HealZones.of(GameState state) {
    final centres = <String, List<Position>>{};
    final barracks = <String, List<Position>>{};
    for (final b in state.buildings) {
      if (b.type == BuildingType.cityCenter) {
        (centres[b.ownerID] ??= []).add(b.position);
      } else if (b.type == BuildingType.barracks) {
        (barracks[b.ownerID] ??= []).add(b.position);
      }
    }
    return HealZones._(Territory.of(state), CityArea.of(state), centres, barracks);
  }

  final Territory _territory;
  final CityArea _area;
  final Map<String, List<Position>> _centres, _barracks;

  /// The zone [unit] stands in.
  HealZone zoneOf(Unit unit) {
    final land = _territory.ownerAt(unit.position);
    if (land != null && land != unit.ownerID) return HealZone.foreign;
    if (atOwnCentre(unit) || unit.isCombatUnit && _within1(_barracks[unit.ownerID], unit.position)) return HealZone.centre;
    if (land == null) return HealZone.unclaimed;
    return _area.ownerAt(unit.position) == unit.ownerID ? HealZone.core : HealZone.ownLand;
  }

  /// Whether [unit] stands on or next to an own city centre.
  bool atOwnCentre(Unit unit) => _within1(_centres[unit.ownerID], unit.position);

  /// The places that heal [unit] in full: the own city centres, and for a combat unit the own barracks that stand on land it may
  /// heal on (a barracks all of whose neighbours are land of another player heals nobody beside it).
  List<Position> homesFor(Unit unit) => [
        ...?_centres[unit.ownerID],
        if (unit.isCombatUnit)
          for (final p in _barracks[unit.ownerID] ?? const <Position>[])
            if (_hasOpenNeighbour(unit.ownerID, p)) p,
      ];

  bool _hasOpenNeighbour(String owner, Position p) {
    for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      final land = _territory.ownerAt(Position(x: p.x + d.$1, y: p.y + d.$2));
      if (land == null || land == owner) return true;
    }
    return false;
  }

  static bool _within1(List<Position>? places, Position at) {
    if (places == null) return false;
    for (final p in places) {
      if (p.manhattanDistance(at) <= 1) return true;
    }
    return false;
  }
}
