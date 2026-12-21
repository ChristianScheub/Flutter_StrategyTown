import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The unit types that no technology unlocks: `ResearchRules.canTrain` is true for everybody without an
/// unlocker (research_rules.dart, `canTrain`), so a type with no unlocking technology is free to train
/// whether or not that was meant. The list is the whole set of such types today; a new unit type either
/// gets a technology that unlocks it or is added here with a reason (arsenal concept, R-24).
const free = <UnitType, String>{
  UnitType.settler: 'the founding unit of a city, trained from the start',
  UnitType.farmer: 'a worker of the first era',
  UnitType.lumberjack: 'a worker of the first era',
  UnitType.miner: 'a worker of the first era',
  UnitType.architect: 'a worker of the first era',
  UnitType.commander: 'the leader, trained from the start',
  UnitType.knight: 'the first heavy cavalry: gated by the level of the barracks (3), not by a technology',
  UnitType.soldierTroop: 'the first infantry, trained from the start',
  UnitType.archer: 'the first ranged unit, trained from the start',
  UnitType.virtualTower: 'never trained: the stand-in of a tower in a fight',
};

GameState stateWith(Set<String> done) => GameState.empty().copyWith(
      research: {'p': PlayerResearch(completed: done)},
    );

void main() {
  group('unit unlockers', () {
    test('every unit type has an unlocking technology or is on the list of free types (and not both)', () {
      for (final t in UnitType.values) {
        final unlockers = [for (final tech in TechTree.standard.technologies) if (tech.unlocksUnits.contains(t)) tech.id];
        if (free.containsKey(t)) {
          expect(unlockers, isEmpty, reason: '${t.name} is listed as free but ${unlockers} unlock it');
        } else {
          expect(unlockers, isNotEmpty, reason: '${t.name} has no unlocking technology and is not listed as free');
        }
      }
    });

    test('canTrain is true without an unlocker, for a player who has researched nothing', () {
      final s = stateWith({});
      for (final t in free.keys) {
        expect(ResearchRules.canTrain(s, 'p', t), isTrue, reason: t.name);
      }
    });

    test('canTrain is false for a unit with an unlocker until the first of its technologies is done', () {
      for (final t in UnitType.values.where((t) => !free.containsKey(t))) {
        final unlockers = [for (final tech in TechTree.standard.technologies) if (tech.unlocksUnits.contains(t)) tech.id];
        expect(ResearchRules.canTrain(stateWith({}), 'p', t), isFalse, reason: t.name);
        expect(ResearchRules.canTrain(stateWith({unlockers.first}), 'p', t), isTrue, reason: t.name);
      }
    });
  });
}
