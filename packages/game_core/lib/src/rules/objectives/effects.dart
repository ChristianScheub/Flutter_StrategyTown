import '../air/air_report.dart';
import '../city_area.dart';
import '../../models/buildings/building.dart';
import '../../models/game/diplomacy.dart';
import '../../models/game/game_events.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_factory.dart';
import '../../models/units/unit_spec.dart';
import '../air/air_bases.dart';
import '../event_rules.dart';
import '../research_rules.dart';
import 'conditions.dart';
import 'objectives.dart';

/// An effect that brings units of the side [side] onto the map, at the places of [units].
abstract interface class Brings implements Effect {
  String get side;
  List<(UnitType, int, int)> get units;
}

/// Units of the side [side] appear at their places; [tag] names them as a group.
final class Spawn implements Brings {
  const Spawn(this.side, this.units, {required this.tag});
  @override
  final String side;
  @override
  final List<(UnitType, int, int)> units;
  final String tag;

  @override
  GameState apply(ObjectiveView view) {
    final state = view.state;
    final owner = playerOfSide(view, side);
    final taken = {for (final u in state.units) u.position};
    final made = <Unit>[];
    final turnedBack = <UnitType, int>{};
    for (final (type, x, y) in units) {
      var unit = UnitFactory.createUnit(type, Position(x: x, y: y), ownerID: owner, currentTurn: state.turn);
      // Aircraft fly in to a base; without one they do not arrive.
      if (AirBases.isBased(unit) && AirBases.positionsOf(state, owner).isEmpty) {
        turnedBack[type] = (turnedBack[type] ?? 0) + 1;
        continue;
      }
      final place = _freePlace(state, unit, taken);
      if (place != unit.position) unit = UnitFactory.createUnit(type, place, ownerID: owner, currentTurn: state.turn);
      taken.add(place);
      made.add(ResearchRules.shapeNewUnit(state, owner, unit));
    }
    final progress = view.progress;
    return AirBases.station(
        state.copyWith(
          units: [...state.units, ...made],
          events: state.events.withAirNoBase([
            for (final e in turnedBack.entries) AirNoBase(round: state.turn, owner: owner, unitType: e.key, count: e.value),
          ]),
          scenario: state.scenario!.withObjectives(progress.copyWith(tags: {
            ...progress.tags,
            tag: [...?progress.tags[tag], for (final u in made) u.id],
          })),
        ),
        [for (final u in made) u.id]);
  }
}

/// Units of the side [side] come over the sea: a boat of type [boat] appears on the water at each of [places] that is
/// needed, filled in the order of [cargo]; [tag] names the passengers, [boatTag] the boats. [places] must have room for
/// everybody ([boat]'s capacity each).
final class SpawnAboard implements Brings {
  const SpawnAboard(this.side, {required this.boat, required this.places, required this.cargo, required this.tag, required this.boatTag});
  @override
  final String side;
  final UnitType boat;
  final List<(int, int)> places;
  final List<UnitType> cargo;
  final String tag, boatTag;

  /// Where the boats appear (the first is where the screens point).
  @override
  List<(UnitType, int, int)> get units => [for (final (x, y) in places.take(boats)) (boat, x, y)];

  /// How many boats the cargo needs.
  int get boats => (cargo.length + UnitSpecs.of(boat).capacity - 1) ~/ UnitSpecs.of(boat).capacity;

  @override
  GameState apply(ObjectiveView view) {
    assert(places.length >= boats, 'not enough places for the boats of $tag');
    var state = Spawn(side, units, tag: boatTag).apply(view);
    final progress = state.scenario!.objectives!;
    final owner = playerOfSide(view, side);
    final capacity = UnitSpecs.of(boat).capacity;
    final ships = progress.tags[boatTag]!;
    final made = <Unit>[];
    final carried = {...state.cargo};
    for (var i = 0; i < cargo.length; i++) {
      // (the boats of this call are the last ones of the group)
      final ship = state.units.firstWhere((u) => u.id == ships[ships.length - boats + i ~/ capacity]);
      final unit = ResearchRules.shapeNewUnit(
          state, owner, UnitFactory.createUnit(cargo[i], ship.position, ownerID: owner, currentTurn: state.turn));
      made.add(unit);
      carried[ship.id] = [...?carried[ship.id], unit.id];
    }
    return state.copyWith(
      units: [...state.units, ...made],
      cargo: carried,
      scenario: state.scenario!.withObjectives(progress.copyWith(tags: {
        ...progress.tags,
        tag: [...?progress.tags[tag], for (final u in made) u.id],
      })),
    );
  }
}

/// The place of [unit], or the nearest one (rings around it, row by row) that is free and fits it: water for a
/// ship, open ground for everybody else.
Position _freePlace(GameState state, Unit unit, Set<Position> taken) {
  final from = unit.position;
  bool fits(Position p) {
    if (!state.map.isValidPosition(p) || taken.contains(p) || state.getBuildingAt(p) != null) return false;
    final tile = state.map.getTile(p);
    return unit.isNaval ? tile.type == TileType.water : tile.isWalkable;
  }

  return _nearest(from, fits) ?? from;
}

/// [from], or the nearest tile that [fits], in rings around it; null when none within six steps does.
Position? _nearest(Position from, bool Function(Position) fits) {
  for (var r = 0; r <= 6; r++) {
    for (var dy = -r; dy <= r; dy++) {
      final dx = r - dy.abs();
      for (final x in [from.x - dx, if (dx != 0) from.x + dx]) {
        final p = Position(x: x, y: from.y + dy);
        if (fits(p)) return p;
      }
    }
  }
  return null;
}

/// The engineers of the side [side] (the mission side when null) lay a finished airfield of [level] at [x],[y]. Where
/// that tile is taken (a building, a city's tile, a unit of anybody else) it goes on the nearest free land tile; with
/// none within six steps nothing happens.
final class Lay implements Effect {
  const Lay(this.x, this.y, {this.level = 1, this.side});
  final int x, y, level;
  final String? side;

  Position get at => Position(x: x, y: y);

  @override
  GameState apply(ObjectiveView view) {
    final state = view.state;
    final owner = playerOfSide(view, side);
    final cities = CityArea.of(state);
    bool fits(Position p) =>
        state.map.isValidPosition(p) &&
        state.map.getTile(p).isWalkable &&
        !state.map.getTile(p).hasBuilding &&
        state.getBuildingAt(p) == null &&
        cities.cityAt(p) == null &&
        state.units.every((u) => u.position != p || u.ownerID == owner);
    final place = _nearest(at, fits);
    if (place == null) return state;
    var field = state.createBuilding(BuildingType.airfield, place, ownerID: owner);
    while (field.level < level) {
      field = field.upgrade();
    }
    field = ResearchRules.shapeNewBuilding(state, owner, field);
    return state.copyWith(
        map: state.map.withTile(state.map.getTile(place).copyWith(hasBuilding: true)),
        buildings: [...state.buildings, field]);
  }
}

/// War or peace between the mission side and [side].
final class SetRelation implements Effect {
  const SetRelation(this.side, this.status);
  final String side;
  final DiplomaticStatus status;

  @override
  GameState apply(ObjectiveView view) => view.state.copyWith(
      diplomacy: view.state.diplomacy
          .withRelation(view.side, playerOfSide(view, side), Relation(status, since: view.state.turn)));
}

/// The side [side] joins the side [to] (the mission side when null): it is allied with it and has every relation [to]
/// has with the others.
final class ChangeSide implements Effect {
  const ChangeSide(this.side, {this.to});
  final String side;
  final String? to;

  @override
  GameState apply(ObjectiveView view) {
    final state = view.state;
    final mover = playerOfSide(view, side), target = playerOfSide(view, to);
    var diplomacy = state.diplomacy;
    for (final other in state.playerManager.playerIds) {
      if (other == mover) continue;
      final relation = other == target
          ? Relation(DiplomaticStatus.alliance, since: state.turn)
          : Relation(state.diplomacy.relation(target, other).status, since: state.turn);
      diplomacy = diplomacy.withRelation(mover, other, relation);
    }
    return state.copyWith(diplomacy: diplomacy);
  }
}

/// The units of [groups] that belong to a computer side of the mission with a role leave the map, with what they carry:
/// an army that breaks. It is no loss for the goals that count losses.
final class Rout implements Effect {
  const Rout(this.groups);
  final Set<String> groups;

  @override
  GameState apply(ObjectiveView view) {
    final state = view.state;
    final roles = state.scenario!.seats;
    final ids = {for (final g in groups) ...?view.progress.tags[g]};
    final gone = {for (final u in state.units) if (ids.contains(u.id) && roles.containsKey(u.ownerID)) u.id};
    if (gone.isEmpty) return state;
    for (final e in state.cargo.entries) {
      if (gone.contains(e.key)) gone.addAll(e.value);
    }
    return state.copyWith(units: [for (final u in state.units) if (!gone.contains(u.id)) u]).cleanedCargo();
  }
}

/// Resources for the mission side.
final class Give implements Effect {
  const Give(this.resources);
  final Map<ResourceType, int> resources;

  @override
  GameState apply(ObjectiveView view) {
    var stock = view.state.getPlayerResources(view.side);
    for (final e in resources.entries) {
      stock = stock.add(e.key, e.value);
    }
    return view.state.updatePlayerResources(view.side, stock);
  }
}

/// A random event of the game starts now.
final class StartEvent implements Effect {
  const StartEvent(this.kind);
  final EventKind kind;

  @override
  GameState apply(ObjectiveView view) => EventRules.forceStart(view.state, kind);
}
