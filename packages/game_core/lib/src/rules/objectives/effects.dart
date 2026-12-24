import '../../models/game/diplomacy.dart';
import '../../models/game/game_events.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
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
    final made = [
      for (final (type, x, y) in units)
        ResearchRules.shapeNewUnit(
            state, owner, UnitFactory.createUnit(type, Position(x: x, y: y), ownerID: owner, currentTurn: state.turn)),
    ];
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
