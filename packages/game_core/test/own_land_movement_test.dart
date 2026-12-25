import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'ai_counter_picker_test.dart' show world, unit, me, pos;

/// A step onto land of the unit's owner costs half the movement of any other step; half a point that is left stays with the unit.
void main() {
  /// A city of mine at (-8, 0): its land is what [Territory] says, the tiles east of it are nobody's.
  GameState at(List<Unit> units, {String cityOwner = me, List<Tile> tiles = const []}) {
    final s = world(units: units);
    return s.copyWith(
      map: s.map.withTiles(tiles),
      buildings: [...s.buildings, Building.create(BuildingType.cityCenter, pos(-8, 0), ownerID: cityOwner)],
    );
  }

  /// The last tile of mine on the way east from the city.
  int border(GameState s) {
    var x = -8;
    while (Territory.of(s).ownerIdAt(x + 1, 0) == me) {
      x++;
    }
    expect(x, greaterThanOrEqualTo(-6), reason: 'the tests need two tiles of own land east of the city');
    return x;
  }

  Unit after(ActionResult r, String id) {
    expect(r.error, isNull);
    return GameState.unitById(r.state.units, id)!;
  }

  ActionResult move(GameState s, Unit u, int x) => MovementRules.moveUnit(s, me, u.id, pos(x, 0));

  test('own land goes twice as far, other land as before', () {
    final home = unit(UnitType.soldierTroop, -8, 0);
    final own = at([home]);
    border(own);
    // Two points: four tiles of own land, two of nobody's.
    expect(PathFinder.moveCosts(own, home)[pos(-8, -2)], 2);
    var south = 0;
    while (Territory.of(own).ownerIdAt(-8, south + 1) == me) {
      south++;
    }
    final neutral = unit(UnitType.soldierTroop, -8, south + 2);
    final open = at([neutral]);
    expect(MovementRules.moveUnit(open, me, neutral.id, pos(-8, south + 4)).error, isNull);
    expect(MovementRules.moveUnit(open, me, neutral.id, pos(-8, south + 5)).error, ActionError.outOfRange);
    expect(MovementRules.maxReach(open, neutral), 4);
    final walked = after(move(own, home, -6), home.id);
    expect((walked.actionsLeft, walked.halfPoint), (1, false));
  });

  test('tile by tile costs what the whole way costs', () {
    final home = unit(UnitType.soldierTroop, -8, 0);
    var s = at([home]);
    var first = move(s, home, -7);
    var u = after(first, home.id);
    expect((u.actionsLeft, u.halfPoint, u.moveHalves), (1, true, 3));
    u = after(MovementRules.moveUnit(first.state, me, home.id, pos(-6, 0)), home.id);
    expect((u.actionsLeft, u.halfPoint), (1, false));
  });

  test('a mixed way counts step by step', () {
    final home = unit(UnitType.soldierTroop, -8, 0);
    final end = border(at([home]));
    final edge = unit(UnitType.soldierTroop, end - 1, 0);
    final s = at([edge]);
    // One tile of own land and one of nobody's: a point and a half.
    final u = after(move(s, edge, end + 1), edge.id);
    expect((u.actionsLeft, u.halfPoint), (0, true));
    expect(MovementRules.routeCost(s, edge, [pos(end, 0), pos(end + 1, 0)]), 3);
  });

  test('half a point only moves, and only onto own land', () {
    final u = unit(UnitType.soldierTroop, -8, 0).copyWith(actionsLeft: 0, halfPoint: true);
    final s = at([u]);
    expect(u.canAct, isFalse);
    expect(u.canMove, isTrue);
    expect(MovementRules.validMoves(s, u), isNotEmpty);
    for (final p in MovementRules.validMoves(s, u)) {
      expect(Territory.of(s).ownerAt(p), me);
      expect(p.manhattanDistance(u.position), 1);
    }
    final edge = unit(UnitType.soldierTroop, border(s), 0).copyWith(actionsLeft: 0, halfPoint: true);
    expect(MovementRules.validMoves(at([edge]), edge), isNot(contains(pos(edge.position.x + 1, 0))));
  });

  test('every green tile is a move the rules accept', () {
    final end = border(at([]));
    for (final (actions, half) in const [(2, false), (1, true), (0, true)]) {
      final u = unit(UnitType.soldierTroop, end - 1, 0).copyWith(actionsLeft: actions, halfPoint: half);
      final s = at([u]);
      for (final p in MovementRules.validMoves(s, u)) {
        expect(MovementRules.moveUnit(s, me, u.id, p).error, isNull, reason: '$p with $actions, $half');
      }
    }
  });

  test('land of somebody else costs as ever', () {
    final u = unit(UnitType.soldierTroop, -8, 1);
    final s = at([u], cityOwner: 'someone_else');
    expect(MovementRules.routeCost(s, u, [pos(-8, 0), pos(-8, -1)]), 4);
  });

  test('ships and aircraft go twice as far over own water and land', () {
    final water = [for (var x = -10; x <= -6; x++) Tile(position: pos(x, -1), type: TileType.water)];
    final boat = unit(UnitType.fishingBoat, -9, -1);
    final s = at([boat], tiles: water);
    expect(PathFinder.moveCosts(s, boat)[pos(-7, -1)], 2);
    final plane = unit(UnitType.scoutPlane, -8, 0);
    final flying = at([plane]);
    expect(PathFinder.moveCosts(flying, plane)[pos(-8, -2)], 2);
  });

  test('half a point is saved and goes with the new round', () {
    final u = unit(UnitType.soldierTroop, -8, 0).copyWith(actionsLeft: 1, halfPoint: true);
    for (final type in [u, unit(UnitType.architect, 0, 0).copyWith(halfPoint: true, actionsLeft: 1)]) {
      expect(UnitFactory.fromJson(type.toJson()).halfPoint, isTrue);
      expect(type.resetActions().halfPoint, isFalse);
    }
    final old = u.toJson()..remove('halfPoint');
    expect(UnitFactory.fromJson(old).halfPoint, isFalse);
    final with_ = at([u]), without = at([u.copyWith(halfPoint: false)]);
    expect(GameRecorder.checksum(with_), isNot(GameRecorder.checksum(without)));
  });
}
