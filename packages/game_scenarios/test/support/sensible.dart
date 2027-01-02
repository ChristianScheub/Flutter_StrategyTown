import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

import 'bot.dart';

/// A player with common sense and no knowledge of the map: the army stays together, shooters stay behind, it strikes
/// what comes out, and it waits or falls back when weak. It heads for the nearest enemy, and for the place the mission
/// names when nobody is near. The commander stays at home. At sea it does what the hint says: more galleys, kept together.
void sensible(Bot bot) {
  _sail(bot);
  _march(bot);
}

const _spread = 4, _ships = 6;

void _sail(Bot bot) {
  final foes = [for (final u in bot.state.units) if (_enemy(bot, u.ownerID) && u.isNaval) u];
  if (foes.isEmpty) return;
  while (bot.mine(UnitType.galley).length < _ships &&
      bot.built(BuildingType.harbour).any((h) => bot.run(TrainUnit(bot.me, h.id, UnitType.galley)))) {}
  final fleet = [for (final u in bot.mine()) if (u.isNaval) u.id];
  if (fleet.isEmpty) return;
  void strike() {
    for (final id in fleet) {
      for (final foe in foes) {
        if (bot.unit(id) != null && bot.run(Attack(bot.me, id, foe.position))) break;
      }
    }
  }

  strike();
  final middle = _middle([for (final id in fleet) if (bot.unit(id) case final u?) u.position]);
  if (middle == null) return;
  final target = _nearest([for (final u in bot.state.units) if (_enemy(bot, u.ownerID) && u.isNaval) u.position], middle);
  if (target == null) return;
  final ready = fleet.where((id) => bot.unit(id) != null && Bot.distance(bot.unit(id)!.position, middle) <= _spread);
  for (final id in fleet) {
    final u = bot.unit(id);
    if (u != null) bot.march(id, ready.length * 4 >= fleet.length * 3 ? target : middle);
  }
  strike();
}

void _march(Bot bot) {
  final men = [
    for (final u in bot.mine())
      if (u.isCombatUnit && !u.isNaval && !u.isAir && u.type != UnitType.commander) u.id
  ];
  if (men.isEmpty) return;
  bot.strike(men);
  bool hurt(Unit u) => u.currentHealth * 5 < u.maxHealth * 2;
  final alive = [for (final id in men) if (bot.unit(id) case final u?) u];
  final fit = [for (final u in alive) if (!hurt(u)) u];
  final middle = _middle([for (final u in fit) u.position]);
  if (middle == null) return;
  final foes = [for (final u in bot.state.units) if (_enemy(bot, u.ownerID) && !u.isNaval) u.position];
  final near = _nearest(foes, middle);
  final stage = bot.state.scenario!.objectives!.stage;
  final places = [
    for (final p in Campaign.byId(bot.state.scenario!.id)!.objectives!.places)
      if (p.stages.contains(stage)) Position(x: p.x, y: p.y)
  ];
  final goal = near != null && Bot.distance(near, middle) <= 7
      ? near
      : _nearest(places, middle) ??
          near ??
          _nearest([for (final b in bot.state.buildings) if (_enemy(bot, b.ownerID)) b.position], middle);
  if (goal == null) return;
  final health = fit.fold<double>(0, (s, u) => s + u.currentHealth / u.maxHealth) / fit.length;
  final home = _middle([for (final b in bot.state.buildings) if (b.ownerID == bot.me) b.position]);
  final front = fit.where((u) => u.combatCapability!.attackRange <= 1).map((u) => Bot.distance(u.position, goal));
  final lead = front.isEmpty ? 0 : front.reduce((a, b) => a < b ? a : b);
  for (final u in alive) {
    if (bot.unit(u.id) == null) continue;
    if (hurt(u)) {
      final foe = _nearest(foes, u.position);
      if (foe != null && Bot.distance(foe, u.position) <= 3 && home != null) bot.march(u.id, home);
      continue;
    }
    // Weak: stay and heal. Stragglers close up, those ahead wait; shooters do not run ahead of the rest.
    if (health < 0.6 && (near == null || Bot.distance(near, middle) > 3)) continue;
    if (Bot.distance(u.position, middle) > _spread) {
      bot.march(u.id, middle);
    } else if (u.combatCapability!.attackRange > 1) {
      if (Bot.distance(u.position, goal) > u.combatCapability!.attackRange && Bot.distance(u.position, goal) > lead) {
        bot.march(u.id, goal);
      }
    } else {
      bot.march(u.id, goal);
    }
  }
  bot.strike([for (final u in alive) u.id]);
}

bool _enemy(Bot bot, String owner) => owner != bot.me && DiplomacyRules.atWar(bot.state, bot.me, owner);

Position? _middle(List<Position> places) => places.isEmpty
    ? null
    : Position(
        x: places.map((p) => p.x).reduce((a, b) => a + b) ~/ places.length,
        y: places.map((p) => p.y).reduce((a, b) => a + b) ~/ places.length);

Position? _nearest(List<Position> places, Position from) {
  Position? best;
  for (final p in places) {
    if (best == null || Bot.distance(p, from) < Bot.distance(best, from)) best = p;
  }
  return best;
}
