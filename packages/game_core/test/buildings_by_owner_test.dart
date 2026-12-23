import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/buildings/buildings_by_owner.dart';
import 'package:game_core/src/models/list_changes.dart';
import 'package:test/test.dart';

/// [BuildingsByOwner] follows a building list from change to change; it has to hold what a fresh filter holds.

void main() {
  test('the groups are those of a filter after any sequence of changes', () {
    final rng = Random(3);
    const owners = ['a', 'b', 'c'];
    Building make() => Building.create(
        const [BuildingType.farm, BuildingType.mine, BuildingType.wall, BuildingType.cityCenter][rng.nextInt(4)],
        Position(x: rng.nextInt(4), y: rng.nextInt(4)),
        ownerID: owners[rng.nextInt(3)]);
    var list = <Building>[for (var i = 0; i < 12; i++) make()];
    for (var step = 0; step < 2000; step++) {
      var next = list.sublist(0);
      switch (rng.nextInt(5)) {
        case 0:
          next.add(make());
        case 1:
          if (next.length > 3) next.removeAt(rng.nextInt(next.length));
        case 2 || 3:
          // Replaced entries with a note, mostly of the same owner (a hit, a level).
          final places = {for (var n = 0; n <= rng.nextInt(3); n++) rng.nextInt(next.length)}.toList()..sort();
          for (final i in places) {
            next[i] = next[i].copyWith(
                currentHealth: rng.nextInt(50), ownerID: rng.nextInt(6) == 0 ? owners[rng.nextInt(3)] : null);
          }
          ListChanges.replaced(next, list, places);
        default:
          // Equal by value, another object, noted: the group must take the new object.
          final i = rng.nextInt(next.length);
          next[i] = next[i].copyWith();
          ListChanges.replaced(next, list, [i]);
      }
      final ask = rng.nextInt(4) == 0 ? list : next;
      for (final owner in owners) {
        final got = BuildingsByOwner.of(ask, owner);
        final want = [for (final b in ask) if (b.ownerID == owner) b];
        expect(got.length, want.length, reason: 'step $step $owner');
        for (var i = 0; i < want.length; i++) {
          expect(identical(got[i], want[i]), isTrue, reason: 'step $step $owner $i');
        }
      }
      list = next;
    }
  });

  test('the group of a player stays the same object while others build', () {
    final mine = Mine.create(const Position(x: 0, y: 0), ownerID: 'a');
    final first = <Building>[mine, Farm.create(const Position(x: 1, y: 0), ownerID: 'b')];
    final group = BuildingsByOwner.of(first, 'a');
    final second = <Building>[...first, Farm.create(const Position(x: 2, y: 0), ownerID: 'b')];
    expect(BuildingsByOwner.of(second, 'a'), same(group));
    // One taken out: the last building of its owner, then one of several.
    final third = <Building>[...second]..remove(mine);
    expect(BuildingsByOwner.of(third, 'a'), isEmpty);
    expect(BuildingsByOwner.of(third, 'b'), [second[1], second[2]]);
    final fourth = <Building>[third[1]];
    expect(BuildingsByOwner.of(fourth, 'b').single, same(second[2]));
  });
}
