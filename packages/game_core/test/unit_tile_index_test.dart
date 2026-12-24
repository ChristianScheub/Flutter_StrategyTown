import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The index of the units by tile ([CombatRules.unitPlacesAt]) is followed from
/// one unit list to the next instead of built anew: after any mix of moves,
/// deaths, trained units and replaced entries it has to say what a look through
/// the whole list says.
void main() {
  Unit at(String owner, int x, int y) => UnitFactory.createUnit(UnitType.archer, Position(x: x, y: y), ownerID: owner);

  void check(List<Unit> units, String when) {
    for (var x = 0; x < 6; x++) {
      for (var y = 0; y < 6; y++) {
        final found = [...?CombatRules.unitPlacesAt(units, x, y)]..sort();
        final expected = [
          for (var i = 0; i < units.length; i++)
            if (units[i].position.x == x && units[i].position.y == y) i,
        ];
        expect(found, expected, reason: '$when, tile $x,$y');
      }
    }
  }

  test('followed over moves, deaths and new units between two questions', () {
    final random = Random(7);
    var units = [for (var i = 0; i < 120; i++) at('a', random.nextInt(6), random.nextInt(6))];
    check(units, 'start');
    for (var step = 0; step < 300; step++) {
      final next = units.sublist(0);
      // Sometimes one unit dies or joins, sometimes more than one, always among moves.
      final kind = random.nextInt(6);
      if (kind <= 2 && next.length > 60) next.removeAt(random.nextInt(next.length));
      if (kind == 2 && next.length > 60) next.removeAt(random.nextInt(next.length));
      for (var m = random.nextInt(5); m > 0; m--) {
        final i = random.nextInt(next.length);
        next[i] = next[i].copyWith(position: Position(x: random.nextInt(6), y: random.nextInt(6)));
      }
      // A change that leaves the unit where it stands.
      final j = random.nextInt(next.length);
      next[j] = next[j].copyWith(actionsLeft: 0);
      if (kind == 3 || kind == 4) next.add(at('b', random.nextInt(6), random.nextInt(6)));
      // A death and a new unit at once: the same length, other units at the places.
      if (kind == 4) next.removeAt(random.nextInt(next.length));
      units = next;
      check(units, 'step $step (kind $kind)');
    }
  });
}
