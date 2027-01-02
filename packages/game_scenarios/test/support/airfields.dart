import 'package:game_core/game_core.dart';

import 'bot.dart';

/// The aircraft that strike.
Iterable<Unit> strikers(Bot bot) =>
    [for (final u in bot.mine()) if (AirBases.isBased(u) && u.spec.airOrders.contains(AirOrder.attack)) u];

/// What an aircraft could be sent against: enemy units on the ground or at sea, and enemy buildings but walls.
List<Position> targets(Bot bot) => [
      for (final u in bot.state.units)
        if (u.ownerID != bot.me && !u.isAir && DiplomacyRules.atWar(bot.state, bot.me, u.ownerID)) u.position,
      for (final b in bot.state.buildings)
        if (b.ownerID != bot.me && b.type != BuildingType.wall && DiplomacyRules.atWar(bot.state, bot.me, b.ownerID)) b.position,
    ];

/// A player who brings the aircraft up: each flies over to the base from which it has the most targets within its
/// radius, if that beats where it is. Call it after the strikes of a turn.
void moveUp(Bot bot) {
  final foes = targets(bot);
  for (final flyer in strikers(bot).toList()) {
    final radius = AirFlight.radiusOf(bot.state, flyer);
    int from(Position p) => foes.where((t) => Bot.distance(t, p) <= radius).length;
    final bases = [...AirBases.positionsOf(bot.state, bot.me)]..sort((a, b) => from(b).compareTo(from(a)));
    for (final base in bases) {
      if (from(base) <= from(flyer.position)) break;
      if (bot.run(AirRelocate(bot.me, [flyer.id], base))) break;
    }
  }
}
