import 'package:game_core/game_core.dart';

/// 100 tanks walk up to one tower (or two stacks of 50), the tower fires at the end of each round.
///   dart run tool/tower_scenario.dart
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

void main() {
  costTable();
  for (final mode in ['stack', 'two stacks', 'spread']) {
    for (final l in [10, 15, 20, 25, 30]) {
      print(run(l, mode));
    }
  }
}
