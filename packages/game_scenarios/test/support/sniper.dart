import 'package:game_core/game_core.dart';

import 'bot.dart';

/// Shooting from safety: only the long-range guns act. Each one goes where it can shoot without standing in the reach
/// of any enemy, and never nearer; everybody else stands still. With [of], only that group (a tag) or side is shot at.
void Function(Bot bot) sniper([String? of]) => (bot) {
  for (final gun in [...bot.mine()]) {
    if ((gun.combatCapability?.attackRange ?? 0) < _longRange) continue;
    for (var shot = 0; shot < 3; shot++) {
      final now = bot.unit(gun.id);
      if (now == null || !_shoot(bot, now, of)) break;
    }
  }
};

/// Guns with at least this range outreach every weapon of their time.
const _longRange = 4;

/// The reach of a tower or fortress.
const _towerRange = 5;

bool _safe(Bot bot, Position tile, List<(Position, int)> threats) =>
    threats.every((t) => Bot.distance(t.$1, tile) > t.$2);

/// One shot from a safe tile, or a step towards one; false when there is nothing more to do.
bool _shoot(Bot bot, Unit gun, String? of) {
  final state = bot.state;
  bool enemy(String owner) => DiplomacyRules.atWar(state, bot.me, owner);
  final threats = [
    for (final u in state.units)
      if (enemy(u.ownerID)) (u.position, u.combatCapability?.attackRange ?? 0),
    for (final b in state.buildings)
      if (enemy(b.ownerID) && CombatRules.fallsByDamage(b) && b.type != BuildingType.cityCenter) (b.position, _towerRange),
  ];
  final ids = state.scenario!.objectives!.tags[of];
  bool aimedAt(Unit u) => of == null || (ids?.contains(u.id) ?? state.scenario!.factionOf[u.ownerID] == of);
  final targets = [for (final u in state.units) if (enemy(u.ownerID) && aimedAt(u)) u.position]
    ..sort((a, b) => Bot.distance(a, gun.position).compareTo(Bot.distance(b, gun.position)));
  if (targets.isEmpty) return false;
  final range = gun.combatCapability!.attackRange;
  final tiles = [
    gun.position,
    if (gun.canMove) ...PathFinder.moveCosts(state, gun).keys,
  ].where((t) => _safe(bot, t, threats)).toList();
  for (final target in targets) {
    final from = tiles.where((t) => Bot.distance(t, target) <= range).toList()
      ..sort((a, b) => Bot.distance(a, gun.position).compareTo(Bot.distance(b, gun.position)));
    if (from.isEmpty) continue;
    if (from.first != gun.position && !bot.run(MoveUnit(bot.me, gun.id, from.first))) continue;
    return bot.run(Attack(bot.me, gun.id, target));
  }
  // None in reach this round: along safe ground towards the nearest place it could fire from.
  if (!gun.canMove) return false;
  final from = <Position, Position>{};
  final open = [gun.position];
  for (var i = 0; i < open.length; i++) {
    final at = open[i];
    if (targets.any((t) => Bot.distance(t, at) <= range)) {
      final way = [for (Position? p = at; p != null && p != gun.position; p = from[p]) p];
      for (final step in way) {
        if (tiles.contains(step) && bot.run(MoveUnit(bot.me, gun.id, step))) break;
      }
      return false;
    }
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      final next = Position(x: at.x + dx, y: at.y + dy);
      if (from.containsKey(next) || !state.map.isValidPosition(next) || !state.map.getTile(next).isWalkable) continue;
      if (!_safe(bot, next, threats) || state.getBuildingAt(next) != null) continue;
      from[next] = at;
      open.add(next);
    }
  }
  return false;
}
