// No upgrade of a unit tips a mission: what a mission counts by type is either not upgraded there or counted on.
import 'package:game_core/game_core.dart';
import 'package:game_core/src/rules/objectives/counted_types.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

/// The conditions inside [condition] that hold nothing but themselves.
Iterable<Condition> leavesOf(Condition condition) => switch (condition) {
      Not(:final of) => leavesOf(of),
      AllOf(:final of) || AnyOf(:final of) => of.expand(leavesOf),
      Lasting() => [...leavesOf(condition.when), if (condition.paused case final paused?) ...leavesOf(paused)],
      _ => [condition],
    };

void main() {
  Campaign.install();
  final chain = {
    for (final t in UnitType.values)
      if (UnitSpecs.of(t).successor case final next?) t: next,
  };

  GameState inMission(Scenario mission) => GameState.empty().copyWith(
      scenario: ScenarioState(id: mission.id, factionOf: const {}, objectives: const ObjectiveState(side: 'p', stage: '')));

  test('in every mission an allowed upgrade keeps what its goals, stars and defeats count', () {
    var counted = 0;
    for (final mission in Campaign.missions) {
      final state = inMission(mission);
      final leaves = CountedTypes.conditionsOf(ObjectiveLibrary.of(mission.id)).expand(leavesOf).toList();
      for (final MapEntry(key: from, value: to) in chain.entries) {
        if (ObjectiveLibrary.bindsType(state, from)) continue;
        for (final leaf in leaves) {
          if (leaf is Units && leaf.types.contains(from)) {
            counted++;
            expect(leaf.types, contains(to), reason: '${mission.id}: ${from.name} -> ${to.name}');
          }
          if (leaf is LostAtMost && leaf.units.isNotEmpty) {
            counted++;
            expect(leaf.units.contains(from), leaf.units.contains(to), reason: '${mission.id}: ${from.name} -> ${to.name}');
          }
        }
      }
    }
    expect(counted, greaterThan(0));
  });

  test('a counted musketeer is refused the upgrade and stays in the list, elsewhere it is not', () {
    const at = Position(x: 0, y: 0);
    final unit = UnitFactory.createUnit(UnitType.musketeer, at, ownerID: 'p');
    final base = Barracks(id: 'b', position: at, ownerID: 'p');
    GameState ready(GameState s) => s.copyWith(
          units: [unit],
          buildings: [base],
          playerManager: PlayerManager(players: {'p': Player.human(id: 'p', name: 'P', resources: ResourcesCollection.initial())}),
          research: const {'p': PlayerResearch(completed: {'gunpowder', 'motorisation'})},
        );
    final free = ready(GameState.empty());
    expect(UnitUpgradeRules.check(free, 'p', unit.id), isNull);
    expect(UnitUpgradeRules.offeredIn(free, 'p', base, UnitType.musketeer), isFalse);
    final mission = ready(inMission(Campaign.byId('frederick_01')!));
    expect(UnitUpgradeRules.check(mission, 'p', unit.id), ActionError.missionLocked);
    expect(UnitUpgradeRules.offeredIn(mission, 'p', base, UnitType.musketeer), isTrue);
  });
}
