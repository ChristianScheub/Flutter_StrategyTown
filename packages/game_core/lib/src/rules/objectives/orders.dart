import 'conditions.dart';
import 'objectives.dart';

/// What the units of a computer side do while an [Order] applies to them (see `agents/scripted`). Everything follows
/// from the state of the game, so a loaded game plays on exactly as it would have.
sealed class Behaviour {
  const Behaviour();
}

/// Move into [area], then stand there and attack what is in reach.
final class Hold extends Behaviour {
  const Hold(this.area);
  final Area area;
}

/// For boats with passengers: sail to where they can step onto a free tile of [beach] and put them ashore there. Each
/// passenger needs a tile of its own, so give the beach as many as they are, or order them inland. While the beach is
/// full the boats wait beside it, attacking what they reach; their passengers can only be beaten by sinking them. An
/// empty boat stays where it is; a unit of the order that carries nobody follows its side's role.
final class Land extends Behaviour {
  const Land(this.beach);
  final Area beach;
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

/// An order for the units of the side [side] (its faction id), of one of [groups] (the whole side when null), while
/// [when] holds (always when null). For each unit the first order that applies counts; without one the side's role does.
final class Order {
  const Order(this.side, this.behaviour, {this.groups, this.when});
  final String side;
  final Behaviour behaviour;
  final Set<String>? groups;
  final Condition? when;
}
