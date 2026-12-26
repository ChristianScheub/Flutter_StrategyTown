import 'package:game_core/game_core.dart';

import 'bot.dart';

/// Stupid play: no plan at all. What the missions must never fall to.

List<Unit> _army(Bot bot) => [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.commander) u];

List<Position> _foePlaces(Bot bot) => [
      for (final u in bot.state.units) if (DiplomacyRules.atWar(bot.state, bot.me, u.ownerID)) u.position,
    ];

Position _middle(List<Unit> army) => Position(
    x: army.map((u) => u.position.x).reduce((a, b) => a + b) ~/ army.length,
    y: army.map((u) => u.position.y).reduce((a, b) => a + b) ~/ army.length);

/// The whole army, but the commander, marches as one at the enemy nearest its middle and hits what it reaches.
void blunt(Bot bot) {
  final army = _army(bot);
  if (army.isEmpty) return;
  final middle = _middle(army);
  final foes = _foePlaces(bot)..sort((a, b) => Bot.distance(a, middle).compareTo(Bot.distance(b, middle)));
  bot.strike([for (final u in army) u.id]);
  if (foes.isNotEmpty) {
    for (final u in army) {
      bot.march(u.id, foes.first);
    }
  }
  bot.strike([for (final u in army) u.id]);
}

/// Every unit, but the commander, marches at the enemy nearest to itself and hits what it reaches.
void headlong(Bot bot) {
  final army = _army(bot);
  bot.strike([for (final u in army) u.id]);
  final foes = _foePlaces(bot);
  if (foes.isNotEmpty) {
    for (final u in army) {
      final now = bot.unit(u.id);
      if (now == null) continue;
      bot.march(u.id, foes.reduce((a, b) => Bot.distance(a, now.position) <= Bot.distance(b, now.position) ? a : b));
    }
  }
  bot.strike([for (final u in army) u.id]);
}

/// Every unit but the commander, soldiers, ships, flyers and workers alike, marches at the nearest enemy unit or house.
void everyone(Bot bot) {
  final foes = [
    ..._foePlaces(bot),
    for (final b in bot.state.buildings) if (b is! Wall && DiplomacyRules.atWar(bot.state, bot.me, b.ownerID)) b.position,
  ];
  if (foes.isEmpty) return;
  bot.strike();
  for (final u in bot.mine()) {
    if (u.type == UnitType.commander) continue;
    final now = bot.unit(u.id);
    if (now == null) continue;
    bot.march(u.id, foes.reduce((a, b) => Bot.distance(a, now.position) <= Bot.distance(b, now.position) ? a : b));
  }
  bot.strike();
}

/// Where a mission's goals are, by the id of the stage: tiles on the map.
const _goals = <String, Map<String, List<(int, int)>>>{
  'foch_01': {'guns': [(31, 8), (31, 15)], 'out': [(4, 11)]},
  'foch_02': {'guns': [(34, 12)]},
  'foch_03': {'guard': [(16, 12)], 'village': [(33, 12)]},
  'foch_04': {'water': [(10, 4)], 'out': [(34, 18)]},
  'foch_05': {'guns': [(34, 14)], 'line': [(29, 6), (29, 12), (29, 18)]},
  'foch_06': {'reach': [(24, 13)]},
  'foch_07': {'villages': [(22, 7), (22, 19)]},
  'foch_08': {'back': [(8, 13)], 'gas': [(39, 13)]},
  'foch_09': {'flank': [(36, 7)], 'cut': [(29, 14)]},
  'foch_10': {'deploy': [(13, 15)], 'battle': [(21, 12), (21, 18), (30, 4)], 'decision': [(41, 15)]},
};

/// Everybody but the commander runs straight for the goal of the act, shooting what is in reach on the way; where a goal
/// has no place, at the nearest enemy. Workers stay where their own goal sent them.
void rush(Bot bot) {
  final stage = bot.state.scenario!.objectives!.stage;
  final goals = _goals[bot.state.scenario!.id]!;
  final places = [for (final (x, y) in goals[stage] ?? const <(int, int)>[]) Position(x: x, y: y)];
  if (places.isEmpty) return everyone(bot);
  _runTo(bot, places, workers: stage == goals.keys.first);
}

/// The workers are walked to the goal of the act while the army marches at the nearest enemy.
void errand(Bot bot) {
  final goals = _goals[bot.state.scenario!.id]!;
  if (bot.state.scenario!.objectives!.stage == goals.keys.first) {
    final places = goals.values.first;
    for (final u in bot.mine()) {
      if (!u.isCombatUnit) bot.march(u.id, Position(x: places.first.$1, y: places.first.$2));
    }
  }
  blunt(bot);
}

/// Never minding the order of the acts: everybody for the last goal of the mission while anybody holds it, then as
/// [rush].
void lastGoalFirst(Bot bot) {
  final last = [for (final (x, y) in _goals[bot.state.scenario!.id]!.values.last) Position(x: x, y: y)];
  final held = [for (final p in _foePlaces(bot)) if (last.any((l) => Bot.distance(l, p) <= 3)) p];
  if (held.isEmpty) return rush(bot);
  _runTo(bot, held);
}

void _runTo(Bot bot, List<Position> places, {bool workers = false}) {
  bot.strike();
  for (final u in bot.mine()) {
    if (u.type == UnitType.commander || (!u.isCombatUnit && !workers)) continue;
    if (bot.unit(u.id) == null) continue;
    bot.march(u.id, places[u.position.y % places.length]);
  }
  bot.strike();
}

/// [play], and the commander walks behind the army.
void Function(Bot bot) trailing(void Function(Bot bot) play) => (bot) {
      play(bot);
      final commander = bot.mine(UnitType.commander).firstOrNull;
      final army = _army(bot);
      if (commander == null || army.isEmpty) return;
      final middle = _middle(army);
      if (Bot.distance(commander.position, middle) > 3) bot.march(commander.id, middle);
    };

/// [play], and every round another soldier is trained where the mission allows it.
void Function(Bot bot) training(void Function(Bot bot) play) => (bot) {
      bot.train(UnitType.soldierTroop);
      play(bot);
    };
