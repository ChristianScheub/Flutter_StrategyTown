import '../../models/buildings/building.dart';
import '../../models/game/game_state.dart';
import '../../models/game/objective_state.dart';
import '../../models/map/position.dart';
import '../../models/same_sort.dart';
import '../../models/units/unit.dart';
import 'effects.dart';
import 'orders.dart';

/// What a [Condition] or an [Effect] may look at. [round] is the round the check counts for: the current one
/// after a command, the one that just ended at the end of a round.
final class ObjectiveView {
  const ObjectiveView(this.state, this.progress, this.round);

  final GameState state;
  final ObjectiveState progress;
  final int round;

  /// The player who plays for the goals.
  String get side => progress.side;
}

/// Something that is true or not about a running mission. Goals, triggers, defeat, stars and hints are made of them.
abstract interface class Condition {
  bool holds(ObjectiveView view);
}

/// What a trigger does.
abstract interface class Effect {
  GameState apply(ObjectiveView view);
}

/// A condition shown to the player under its [id].
final class Goal {
  const Goal(this.id, this.when, {this.at});
  final String id;
  final Condition when;

  /// The place the goal is about, outside a great battle (whose [Battle.places] say it): tapping the goal shows it.
  final Position? at;
}

/// Fires once, when [when] holds while its stage is the current one. With a [warning] it gives notice then and acts
/// later, even if the mission has moved on to another stage: the screens show what is coming. The player has at least
/// [warning] turns that begin or go on with the notice before it acts.
///
/// Its [id] is unique in the mission. Until it has acted nothing it spawns is there, so a condition that holds
/// without them (`Not(Units(side: ...))`, `Not(GroupLeft(...))`, an empty land) must not decide the mission;
/// [GroupBeaten] and [GroupBroken] are safe for a tag of their own. A notice is not taken back.
final class Trigger {
  const Trigger(this.id, this.when, this.then, {this.warning = 0});
  final String id;
  final Condition when;
  final List<Effect> then;
  final int warning;
}

/// Something the player will be given, shown where it waits from the first round: a unit of [type] that becomes real
/// when the trigger [trigger] acts (whose [Spawn] or [SpawnAboard] names this type and tile; it appears there or, if that is taken, on
/// the nearest free one). Only for the screens: no rule reads it, nobody
/// can attack it and it is in nobody's way.
final class Waiting {
  const Waiting(this.trigger, this.type, this.x, this.y, {this.goal, this.byRound});
  final String trigger;
  final UnitType type;
  final int x, y;

  /// The id of the goal this unit is needed for, told when the player asks about it.
  final String? goal;

  /// For a unit no goal names: the round by which it has joined at the latest. Give it the value the trigger uses.
  final int? byRound;
}

/// What a trigger that gave notice will bring: at the start of round [round].
final class Arrival {
  const Arrival(this.trigger, this.round, this.spawns);
  final String trigger;
  final int round;
  final List<Brings> spawns;
}

/// All [goals] must hold, then the next stage begins.
final class Stage {
  const Stage(this.id, this.goals, {this.triggers = const []});
  final String id;
  final List<Goal> goals;
  final List<Trigger> triggers;
}

/// A tip the app shows while [when] holds; [at] is a place on the map.
final class Hint {
  const Hint(this.id, this.when, {this.at, this.done});

  final String id;
  final Condition when;
  final Position? at;

  /// Set for a hint that asks for something: once it holds the hint shows as done
  /// (`campaign:<id>.hintDone.<hint id>`) until [when] ends; until then tapping it shows the place [at].
  final Condition? done;
}

/// Something the player is told with a card the moment [when] begins to hold (`campaign:<mission>.notice.<id>`), once
/// at a time; [at] is the place it shows on the map. Only for the screens: nothing in the rules reads it.
final class Notice {
  const Notice(this.id, this.when, {this.at});

  final String id;
  final Condition when;
  final Position? at;
}

/// What the app shows of a great battle, a mission played in acts (its stages) against an army that breaks.
/// Only for the screens: nothing in the rules reads it.
final class Battle {
  const Battle(
      {required this.side, required this.army, this.general, this.fleesBelow, this.breaks, required this.places, this.generalFrom, this.generalBelow,
      this.waitsFor});

  /// The enemy side whose army it is.
  final String side;

  /// The groups that are counted, and the group of its general.
  final Set<String> army;
  final String? general;

  /// Fewer units of [army] than this and the army flees.
  final int? fleesBelow;

  /// The id of the trigger that breaks the army. Null: it does not break; the battle is lost and the mission is to get
  /// away from it, so the screens say the army was saved and celebrate nothing.
  final String? breaks;

  /// The places of each goal on the map: goal id -> tiles.
  final Map<String, List<Position>> places;

  /// The id of the stage from which the general's fall breaks the army; null: from the start. Before it the screens say
  /// that he does not count yet.
  final String? generalFrom;

  /// With [generalFrom]: the general's fall breaks the army only once fewer than this are left of [army]; null: whatever
  /// its strength.
  final int? generalBelow;

  /// The id of the trigger that brings a part of [army] the army does not flee without. Until it has fired the screens
  /// say so; [breaks] holds the same condition.
  final String? waitsFor;
}

/// What the mission side may not build, train or research.
final class Locks {
  const Locks({this.buildings = const {}, this.units = const {}, this.techs = const {}});
  final Set<BuildingType> buildings;
  final Set<UnitType> units;
  final Set<String> techs;
}

/// A place the texts of a mission speak of: a sign with its name stands on the tile [x], [y]. Its name is the text
/// `campaign:<mission>.place.<id>`. A place that lies on a city takes the place of its name on the map. Only shown, no part of the rules.
final class NamedPlace {
  const NamedPlace(this.id, this.x, this.y, {this.stages = const {}, this.hidden = false});
  final String id;
  final int x, y;

  /// The stages in which its sign shows; empty: in all of them.
  final Set<String> stages;

  /// Something to be searched for: with fog of war its sign waits until its tile has been explored.
  final bool hidden;
}

/// The proper name the city on the tile [x], [y] carries in a mission, so it is called as the texts call it. The same in
/// every language. Only shown, no part of the rules.
final class CityName {
  const CityName(this.x, this.y, this.name);
  final int x, y;
  final String name;
}

/// The definition of a mission. Never saved: a save names the mission and keeps its [ObjectiveState].
final class Objectives {
  const Objectives({
    required this.stages,
    this.defeat = const [],
    this.roundLimit,
    this.stars = const [],
    this.locks = const Locks(),
    this.hints = const [],
    this.notices = const [],
    this.triggers = const [],
    this.orders = const [],
    this.briefs = const {},
    this.battle,
    this.waiting = const [],
    this.named = const {},
    this.places = const [],
    this.cityNames = const [],
  });

  final List<Stage> stages;

  /// Any of these ends the mission as lost. The app's briefing names them by position (`campaign:<mission>.lose.1`,
  /// `lose.2` ... in its translations): a change of the order or number changes those texts too.
  final List<Condition> defeat;

  /// The end of this round without a win is a defeat.
  final int? roundLimit;

  /// Extra goals, one star each on top of the one for winning.
  final List<Goal> stars;
  final Locks locks;
  final List<Hint> hints;
  final List<Notice> notices;

  /// Triggers of the whole mission, checked in every stage after the stage's own (an army that breaks).
  final List<Trigger> triggers;

  /// What the computer sides do, the first order that applies to a unit counting.
  final List<Order> orders;

  /// The sides whose units are played by the computer player, by faction id (see [SideBrief]).
  final Map<String, SideBrief> briefs;

  /// Set for a great battle (null: any other mission).
  final Battle? battle;

  final List<Waiting> waiting;

  /// Tags of the player's own units the mission needs under a name of their own (a cart, lock keepers). They move,
  /// but take no worker's order. The app's names are `campaign:<mission>.unit.<tag>` in its translations.
  final Set<String> named;

  /// Places that get a sign on the map. A great battle that names some also outlines the ground of its open goals.
  final List<NamedPlace> places;

  /// Cities that carry a name of their own instead of one of the engine's.
  final List<CityName> cityNames;

  /// This mission with [briefs] instead of its own: whoever builds a mission takes them from its directed sides.
  Objectives withBriefs(Map<String, SideBrief> briefs) => Objectives(
        stages: stages,
        defeat: defeat,
        roundLimit: roundLimit,
        stars: stars,
        locks: locks,
        hints: hints,
        notices: notices,
        triggers: triggers,
        orders: orders,
        briefs: briefs,
        battle: battle,
        waiting: waiting,
        named: named,
        places: places,
        cityNames: cityNames,
      );

  Objectives withOrders(List<Order> all) => Objectives(
        stages: stages, defeat: defeat, roundLimit: roundLimit, stars: stars, locks: locks, hints: hints, notices: notices,
        triggers: triggers, orders: all, briefs: briefs, battle: battle, waiting: waiting, named: named, places: places,
        cityNames: cityNames,
      );

  /// The triggers of every stage and of the whole mission.
  Iterable<Trigger> get allTriggers => [for (final s in stages) ...s.triggers, ...triggers];

  /// What has been given notice of and is still to come, the soonest first. Nothing comes after the end.
  List<Arrival> arrivals(ObjectiveState progress) => [
        for (final t in progress.verdict == null ? allTriggers : const <Trigger>[])
          if (progress.due[t.id] case final round?) Arrival(t.id, round, [...t.then.whereType<Brings>()]),
      ]..sortSame((a, b) => a.round != b.round ? a.round.compareTo(b.round) : a.trigger.compareTo(b.trigger));

  /// What still waits to be given to the player.
  Iterable<Waiting> stillWaiting(ObjectiveState progress) => waiting.where((w) => !progress.fired.contains(w.trigger));
}
