import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_threat.dart';
import 'package:test/test.dart';

/// [ThreatModel.borderShut] answers for the route search without running it: wherever it says there is no way, the search
/// must find none.

void main() {
  test('the search finds no way wherever the borders are said to shut it', () {
    final rng = Random(7);
    const owners = ['a', 'b', 'c'];
    var shut = 0, open = 0;
    for (var round = 0; round < 600; round++) {
      Position place(int span) => Position(x: rng.nextInt(span) - span ~/ 2, y: rng.nextInt(span) - span ~/ 2);
      final buildings = <Building>[
        for (var i = 0; i < 2 + rng.nextInt(10); i++)
          Building.create(
              const [BuildingType.cityCenter, BuildingType.farm, BuildingType.defensiveTower, BuildingType.wall][rng.nextInt(4)],
              place(16),
              ownerID: owners[rng.nextInt(3)]),
      ];
      var diplomacy = const Diplomacy().copyWith(defaultStatus: DiplomaticStatus.values[rng.nextInt(DiplomaticStatus.values.length)]);
      for (final pair in const [('a', 'b'), ('a', 'c'), ('b', 'c')]) {
        diplomacy = diplomacy.withRelation(
            pair.$1, pair.$2, Relation(DiplomaticStatus.values[rng.nextInt(DiplomaticStatus.values.length)], since: 0));
      }
      // Mostly a building's own tile, as the question of the threat model (my city).
      final target = rng.nextInt(4) == 0 ? place(16) : buildings[rng.nextInt(buildings.length)].position;
      final from = rng.nextInt(10) == 0 ? target : place(24);
      final probe = UnitFactory.createUnit(UnitType.soldierTroop, from, ownerID: owners[rng.nextInt(3)]);
      final world = GameState.empty().copyWith(buildings: buildings, diplomacy: diplomacy, units: [probe]);
      final found = PathFinder.path(world, probe, target, maxNodes: 6000);
      if (ThreatModel.borderShut(world, probe, target)) {
        shut++;
        expect(found, isNull, reason: 'round $round: $from to $target');
      } else if (found != null) {
        open++;
      }
    }
    // The states tried hold both answers.
    expect(shut, greaterThan(50));
    expect(open, greaterThan(50));
  });
}
