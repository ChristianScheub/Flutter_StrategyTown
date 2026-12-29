import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';

/// 100 tanks walk up to one tower (or two stacks of 50), the tower fires at the end of each round.
///   dart run tool/tower_scenario.dart [--breach-only]
/// With the rules of docs/tower-breach.md the second part tells how fast 100 tanks or 100
/// cannons bring a tower down (to breach, and for the cannons to 0), stacked or scattered,
/// with and without the tower's repair of a tenth a round, and what that costs in units.
/// Prints, per tower level: tanks lost per round of the approach, rounds until the first
/// tank stands next to the tower, and the tanks left then. Stack: all tanks on one tile;
/// spread: every tank on a tile of its own; two stacks: 50 and 50.
DefensiveTower tower(int level) {
  var b = Building.create(BuildingType.defensiveTower, Position(x: 0, y: 0), ownerID: 'a');
  while (b.level < level) {
    b = b.upgrade();
  }
  return b as DefensiveTower;
}

String run(int level, String mode) {
  GameRng.seed(1);
  final t = tower(level);
  var units = <Unit>[];
  for (var i = 0; i < 100; i++) {
    final stack = mode == 'stack' || (mode == 'two stacks' && i < 50);
    final x = 11, y = mode == 'stack' ? 0 : mode == 'two stacks' ? (i < 50 ? 0 : 1) : (i % 10) * 1 - 5 + (i ~/ 10) * 0;
    final px = mode == 'spread' ? 11 + i ~/ 10 : x;
    units.add(UnitFactory.createUnit(UnitType.tank, Position(x: px, y: stack || mode == 'two stacks' ? y : y), ownerID: 'b'));
  }
  var s = GameState.empty().withEveryoneAtWar().copyWith(buildings: [t], units: units);
  final speed = units.first.maxActions;
  final lost = <int>[];
  var rounds = 0;
  while (rounds < 40) {
    rounds++;
    // The tanks move up (towards the tower, along x), as far as their actions go.
    s = s.copyWith(units: [
      for (final u in s.units)
        u.copyWith(position: Position(x: (u.position.x - speed).clamp(1, 99), y: u.position.y))
    ]);
    if (s.units.isEmpty || s.units.any((u) => u.position.x <= 1)) break;
    final before = s.units.length;
    s = t.performAutoAttack(s);
    lost.add(before - s.units.length);
  }
  final total = lost.fold(0, (a, b) => a + b);
  return 'L$level ${mode.padRight(10)} shots ${t.shots} attack ${t.attackValue}: lost $total in ${lost.length} firing rounds '
      '(${lost.join(',')}), ${s.units.length} tanks reach the tower';
}

/// Cost per point of damage per round (shots x attack) of a tower, against a tank
/// (200 food for 24 attack: 8.33 per point).
void costTable() {
  print('level  total cost  damage/round  cost per point  vs tank');
  var total = baseBuildingCosts[BuildingType.defensiveTower]!.values.fold(0, (a, c) => a + c);
  var b = Building.create(BuildingType.defensiveTower, Position(x: 0, y: 0), ownerID: 'a');
  for (var l = 1; l <= 40; l++) {
    final t = b as DefensiveTower;
    final damage = t.shots * t.attackValue;
    if ([1, 5, 8, 10, 15, 20, 25, 30, 35, 40].contains(l)) {
      print('${'$l'.padLeft(5)}  ${'$total'.padLeft(10)}  ${'$damage'.padLeft(12)}  ${(total / damage).toStringAsFixed(2).padLeft(14)}  '
          '${(total / damage / (200 / 24)).toStringAsFixed(2).padLeft(7)}');
    }
    total += b.getUpgradeCost().values.fold(0, (a, c) => a + c);
    b = b.upgrade();
  }
}

/// The tiles within [range] of the tower at (0, 0) at which a unit can stand, nearest last
/// (the tiles at distance [range] first, so that a stack of cannons stands as far back as it can).
List<Position> _tilesWithin(int range, {int minDistance = 1}) {
  final out = <Position>[];
  for (var d = range; d >= minDistance; d--) {
    for (var x = -d; x <= d; x++) {
      final y = d - x.abs();
      out.add(Position(x: x, y: y));
      if (y != 0) out.add(Position(x: x, y: -y));
    }
  }
  return out;
}

class SiegeResult {
  int? breachRound, goneRound;
  int lostAtBreach = 0, lostAtGone = 0, lostTotal = 0;
  int damageFirstRound = 0;
  int unitsLeft = 0;
  bool diedOut = false;
}

/// [count] units of [type] against a tower of [level], [mode] stack (all on one tile) or scatter
/// (one on each tile in reach, the rest in reserve and moving up for the dead). The tower fires
/// at the end of each round and, with [repair], repairs a tenth of its health after that.
SiegeResult siege(UnitType type, int count, int level, String mode, bool repair, {int rounds = 40}) {
  GameRng.seed(1);
  final t = tower(level);
  final range = UnitSpecs.of(type).range;
  // The tiles from which the unit hits the tower (the tower sits at 0,0).
  final stand = _tilesWithin(range);
  final slots = mode == 'stack' ? 1 : stand.length;
  final units = [for (var i = 0; i < count; i++) UnitFactory.createUnit(type, const Position(x: 40, y: 40), ownerID: 'b')];
  var s = GameState.empty().withEveryoneAtWar().copyWith(buildings: [t], units: units);
  final result = SiegeResult();
  final alive = <String>{for (final u in units) u.id};
  var health = t.currentHealth;
  for (var round = 0; round <= rounds; round++) {
    // Round 0: the units come up to their tiles and are shot at once, they strike from round 1 on.
    // Move up: the units in reserve take the free tiles (stack: all of them the one tile).
    final tileOf = <String, Position>{};
    final onTile = <Position, int>{};
    var next = 0;
    final list = [for (final u in s.units) u];
    for (final u in list) {
      Position at;
      if (mode == 'stack') {
        at = stand.first;
      } else if (next < slots) {
        at = stand[next++];
      } else {
        at = const Position(x: 40, y: 40); // reserve: out of reach
      }
      tileOf[u.id] = at;
      onTile[at] = (onTile[at] ?? 0) + 1;
    }
    s = s.copyWith(units: [for (final u in list) u.copyWith(position: tileOf[u.id]!, actionsLeft: u.maxActions)]);
    // They strike the tower.
    final before = s.buildings.single.currentHealth;
    final melee = UnitSpecs.of(type).captures;
    for (final u in round == 0 ? const <Unit>[] : s.units.toList()) {
      if (u.position.x == 40) continue;
      if (s.buildings.isEmpty) break;
      if (melee && result.breachRound != null) break; // the next melee attack would take it
      final r = CombatRules.attack(s, 'b', u.id, const Position(x: 0, y: 0));
      if (r.ok) s = r.state;
      if (s.buildings.isNotEmpty && CombatRules.inBreach(s.buildings.single) && result.breachRound == null) {
        result.breachRound = round;
        result.lostAtBreach = count - s.units.length;
      }
    }
    if (melee && result.breachRound != null) break;
    if (round == 1) result.damageFirstRound = before - (s.buildings.isEmpty ? 0 : s.buildings.single.currentHealth);
    if (s.buildings.isEmpty) {
      result.goneRound = round;
      result.lostAtGone = count - s.units.length;
      result.breachRound ??= round;
      result.lostAtBreach = result.lostAtBreach == 0 ? result.lostAtGone : result.lostAtBreach;
      break;
    }
    // A melee tower at 1 health can only be taken: stop when it is in breach and nothing hurts it more.
    // The tower fires.
    s = (s.buildings.single as DefensiveTower).performAutoAttack(s);
    // The owner repairs a tenth of the maximum health a round.
    if (repair) {
      final b = s.buildings.single;
      final h = (b.currentHealth + (b.maxHealth * 0.1).ceil()).clamp(0, b.maxHealth);
      s = s.copyWith(buildings: [b.copyWith(currentHealth: h)]);
    }
    health = s.buildings.single.currentHealth;
    alive.retainAll(s.units.map((u) => u.id));
    if (s.units.isEmpty) break;
  }
  result.unitsLeft = s.units.length;
  result.lostTotal = count - s.units.length;
  if (health < 0) result.damageFirstRound = 0;
  if (s.units.isEmpty) result.diedOut = true;
  return result;
}

void breachTables() {
  print('');
  print('Towers fall by damage: 100 units against one tower, no garrison (repair: a tenth of the maximum health a round).');
  print('breach = health below a quarter (a melee unit could take it then); gone = health 0 (siege only, melee leaves 1).');
  print('lost = units shot by the tower until then (or in all 40 rounds when it does not come to that).');
  print('"dead" = the army died out first, "-" = not within 40 rounds. Round 0 is the approach: the units stand');
  print('in reach and are shot once before they strike. A melee unit takes the tower over once it is in breach,');
  print('so the tanks are not counted further than that.');
  print('');
  print('| unit | placed | repair | level | health | hit in round 1 | breach after | lost | gone after | lost |');
  print('|---|---|---|---:|---:|---:|---:|---:|---:|---:|');
  for (final type in [UnitType.tank, UnitType.cannon]) {
    for (final mode in ['stack', 'scatter']) {
      for (final repair in [false, true]) {
        for (final l in [10, 15, 20, 25, 30, 40]) {
          final r = siege(type, 100, l, mode, repair);
          String n(int? v) => v == null ? (r.diedOut ? 'dead' : '-') : '$v';
          print('| ${type.name} | $mode | ${repair ? 'yes' : 'no'} | $l | ${tower(l).maxHealth} | ${r.damageFirstRound} | '
              '${n(r.breachRound)} | ${r.breachRound == null ? r.lostTotal : r.lostAtBreach} | ${n(r.goneRound)} | ${r.goneRound == null ? r.lostTotal : r.lostAtGone} |');
        }
      }
    }
  }
}

void main(List<String> args) {
  CentralAi.install();
  if (!args.contains('--breach-only')) {
    costTable();
    for (final mode in ['stack', 'two stacks', 'spread']) {
      for (final l in [10, 15, 20, 25, 30]) {
        print(run(l, mode));
      }
    }
  }
  breachTables();
}
