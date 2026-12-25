import '../../models/game/diplomacy.dart';
import '../../models/game/game_events.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_factory.dart';
import '../event_rules.dart';
import '../research_rules.dart';
import 'conditions.dart';
import 'objectives.dart';

/// Units of the side [side] appear at their places; [tag] names them as a group.
final class Spawn implements Effect {
  const Spawn(this.side, this.units, {required this.tag});
  final String side;
  final List<(UnitType, int, int)> units;
  final String tag;

  @override
  GameState apply(ObjectiveView view) {
    final state = view.state;
    final owner = playerOfSide(view, side);
    final taken = {for (final u in state.units) u.position};
    final made = <Unit>[];
    for (final (type, x, y) in units) {
      var unit = UnitFactory.createUnit(type, Position(x: x, y: y), ownerID: owner, currentTurn: state.turn);
      final place = _freePlace(state, unit, taken);
      if (place != unit.position) unit = UnitFactory.createUnit(type, place, ownerID: owner, currentTurn: state.turn);
      taken.add(place);
      made.add(ResearchRules.shapeNewUnit(state, owner, unit));
    }
    final progress = view.progress;
    return state.copyWith(
      units: [...state.units, ...made],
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

  for (var r = 0; r <= 6; r++) {
    for (var dy = -r; dy <= r; dy++) {
      final dx = r - dy.abs();
      for (final x in [from.x - dx, if (dx != 0) from.x + dx]) {
        final p = Position(x: x, y: from.y + dy);
        if (fits(p)) return p;
      }
    }
  }
  return from;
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
