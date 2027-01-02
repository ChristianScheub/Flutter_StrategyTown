import 'conditions.dart';
import 'objectives.dart';

/// What the units of a computer side do while an [Order] applies to them (see `OrderRules`). Everything follows
/// from the state of the game, so a loaded game plays on exactly as it would have.
sealed class Behaviour {
  const Behaviour();
}

/// Stay on the own tile and attack what is in reach from there; with [holdFire] do nothing.
final class Stand extends Behaviour {
  const Stand({this.holdFire = false});
  final bool holdFire;
}

/// Move into [area], then stand there and attack what is in reach. A unit may also stand up to [leash] tiles outside the
/// area to strike, and goes back afterwards. With [meets] it also goes up to an enemy it has no strike at yet, but never
/// further than the leash: a garrison that comes out and cannot be lured away.
final class Hold extends Behaviour {
  const Hold(this.area, {this.leash = 0, this.meets = false});
  final Area area;
  final int leash;
  final bool meets;
}

/// Attack what is in reach, else move towards [area]; for unarmed units (carts) too.
final class Advance extends Behaviour {
  const Advance(this.area);
  final Area area;
}

/// Stay within [reach] tiles of the first living unit of [group] and attack what is in reach. Without a living unit of
/// the group the side's role applies.
final class Protect extends Behaviour {
  const Protect(this.group, {this.reach = 2});
  final String group;
  final int reach;
}

/// Move towards [area] without attacking. With a later order this is a feigned flight.
final class Flee extends Behaviour {
  const Flee(this.area);
  final Area area;
}

/// Storm the nearest enemy, breaking the wall in the way, as the `assault` role does: for one group of a side whose
/// role is another.
final class Assault extends Behaviour {
  const Assault();
}

/// No order: the computer player decides for the unit. As an order it frees a group before a later order applies to it.
final class Free extends Behaviour {
  const Free();
}

/// An order for the units of the side [side] (its faction id), of one of [groups] (the whole side when null), while
/// [when] holds (always when null). For each unit the first order that applies counts; without one the side's role does,
/// or its [SideBrief].
///
/// With [until] the order ends for good once that condition has held, for which the order needs an [id] that no other
/// order of the mission has (see `ImpliedTriggers`).
final class Order {
  const Order(this.side, this.behaviour, {this.groups, this.when, this.id, this.until})
      : assert(until == null || id != null, 'an order with until needs an id');
  final String side;
  final Behaviour behaviour;
  final Set<String>? groups;
  final Condition? when;
  final String? id;
  final Condition? until;
}

/// What a mission sets for a side whose units are played by the computer player: what applies to a unit no [Order]
/// applies to.
final class SideBrief {
  const SideBrief({this.quietRounds = 8, this.near = 5, this.otherwise = const Free(), this.economy = false});

  /// The quiet start: the units without an order stand and hold their fire until the side is struck, an enemy comes
  /// within [near] tiles, or this many rounds have passed. 0: no quiet start.
  final int quietRounds;
  final int near;

  /// The behaviour of a unit without an order, after the quiet start.
  final Behaviour otherwise;

  /// Whether the side builds and researches.
  final bool economy;
}
