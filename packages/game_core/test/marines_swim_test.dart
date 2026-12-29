import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_core/testing/naval.dart' show coast, pos, unit;

// The coast: land for x <= 0, water for x >= 1.
void main() {
  Unit current(GameState s, String id) => GameState.unitById(s.units, id)!;
  ActionResult move(GameState s, Unit u, Position to) => MovementRules.moveUnit(s, u.ownerID, u.id, to);

  test('a marine steps into the water, which ends its turn', () {
    final m = unit(UnitType.marines, -1, 0);
    final s = coast(units: [m]);
    expect(MovementRules.validMoves(s, m), contains(pos(1, 0)));
    expect(MovementRules.validMoves(s, m), isNot(contains(pos(2, 0))));
    final r = move(s, m, pos(1, 0));
    expect(r.ok, isTrue, reason: '${r.error}');
    expect(current(r.state, m.id).position, pos(1, 0));
    expect(current(r.state, m.id).moveHalves, 0);
  });

  test('from the water it swims one tile a round or goes ashore and walks on', () {
    final m = unit(UnitType.marines, 1, 0);
    final s = coast(units: [m]);
    final moves = MovementRules.validMoves(s, m);
    expect(moves, containsAll([pos(2, 0), pos(1, 1), pos(0, 0), pos(-1, 0)]));
    expect(moves, isNot(contains(pos(3, 0))));
    final swam = move(s, m, pos(2, 0));
    expect(current(swam.state, m.id).moveHalves, 0);
    final ashore = move(s, m, pos(0, 0));
    expect(ashore.ok, isTrue, reason: '${ashore.error}');
    expect(current(ashore.state, m.id).actionsLeft, m.maxActions - 1);
  });

  test('only marines of a human player swim', () {
    final soldier = unit(UnitType.soldierTroop, 0, 0);
    final enemy = unit(UnitType.marines, 0, 1, 'ai_player');
    final s = coast(units: [soldier, enemy]);
    expect(MovementRules.validMoves(s, soldier), isNot(contains(pos(1, 0))));
    expect(MovementRules.validMoves(s, enemy), isNot(contains(pos(1, 1))));
    expect(move(s, soldier, pos(1, 0)).error, ActionError.notWalkable);
  });

  test('a swimming marine cannot attack, but can be attacked', () {
    final m = unit(UnitType.marines, 1, 0);
    final enemy = unit(UnitType.soldierTroop, 0, 0, 'ai_player');
    final s = coast(units: [m, enemy]);
    expect(CombatRules.attack(s, 'player', m.id, enemy.position).error, ActionError.swimming);
    expect(CombatRules.canAttack(s, m, enemy.position), isFalse);
    expect(CombatRules.attack(s.copyWith(currentPlayerId: 'ai_player'), 'ai_player', enemy.id, m.position).ok, isTrue);
  });

  test('a long way over the sea takes one water tile a round', () {
    final m = unit(UnitType.marines, 0, 0);
    final s = coast(units: [m]);
    final path = PathFinder.path(s, m, pos(4, 0));
    expect(path, [pos(1, 0), pos(2, 0), pos(3, 0), pos(4, 0)]);
    expect(MovementRules.legEnd(s, m, path!), pos(1, 0));
  });

  test('the way to a hostile city by sea ends on land', () {
    final m = unit(UnitType.marines, 3, 0);
    final city = Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'ai_player');
    final s = coast(units: [m], buildings: [city]);
    final path = PathFinder.path(s, m, city.position)!;
    expect(path.last, city.position);
    expect(SwimRules.isOpenWater(s, path[path.length - 2]), isFalse);
  });

  test('a tap on an own transport farther off is no swim', () {
    final m = unit(UnitType.marines, -1, 0);
    final boat = unit(UnitType.galley, 1, 0);
    final s = coast(units: [m, boat]);
    expect(MovementRules.validMoves(s, m), isNot(contains(boat.position)));
  });
}
