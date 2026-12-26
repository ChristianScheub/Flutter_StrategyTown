import 'package:game_core/game_core.dart';

import 'bot.dart';
import 'solutions.dart';

/// Ways to play a whole army, shared by the test players of the chapters with great battles.

/// How near the enemy must be to the army's middle before it turns on it. A test player may set it to play bolder or warier.
int engageRadius = 7;

List<String> fighters(Bot bot) =>
    [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.commander && !detached.contains(u.id)) u.id];

/// Units a test player has sent away from the army: [fighters] leaves them out.
final Set<String> detached = {};

/// Where the living units of the group [tag] stand.
List<Position> group(Bot bot, String tag) {
  final ids = bot.state.scenario!.objectives!.tags[tag] ?? const <String>[];
  return [for (final u in bot.state.units) if (ids.contains(u.id)) u.position];
}

Position? nearest(Iterable<Position> places, Position from) {
  final sorted = places.toList()..sort((a, b) => Bot.distance(a, from).compareTo(Bot.distance(b, from)));
  return sorted.firstOrNull;
}

Position centreOf(List<Position> places, Position otherwise) => places.isEmpty
    ? otherwise
    : at(places.map((p) => p.x).reduce((a, b) => a + b) ~/ places.length, places.map((p) => p.y).reduce((a, b) => a + b) ~/ places.length);

/// The army moves on [place] as one body: whoever is ahead waits, archers stay behind the riders, and everybody hits
/// what comes into reach. The commander stays where he is.
void army(Bot bot, Position place) {
  bot.strike(fighters(bot));
  final men = fighters(bot);
  final centre = centreOf([for (final id in men) bot.unit(id)!.position], place);
  final foe = nearest([for (final u in bot.state.units) if (DiplomacyRules.atWar(bot.state, bot.me, u.ownerID)) u.position], centre);
  final close = foe != null && Bot.distance(foe, centre) <= engageRadius;
  for (final id in men) {
    final u = bot.unit(id);
    if (u == null) continue;
    final target = close ? foe : place;
    final archer = u.type == UnitType.archer || u.type == UnitType.catapult;
    if (archer && Bot.distance(u.position, target) <= 3) continue;
    if (!close && Bot.distance(u.position, place) < Bot.distance(centre, place) - 3) continue;
    bot.march(id, !close && Bot.distance(u.position, centre) > 5 ? centre : target);
  }
  bot.strike(fighters(bot));
}

/// The army hunts the nearest of [places] to its centre.
void huntArmy(Bot bot, List<Position> places, Position otherwise) {
  final men = [for (final id in fighters(bot)) bot.unit(id)!.position];
  final centre = men.isEmpty ? otherwise : at(men.map((p) => p.x).reduce((a, b) => a + b) ~/ men.length, men.map((p) => p.y).reduce((a, b) => a + b) ~/ men.length);
  army(bot, nearest(places, centre) ?? otherwise);
}
