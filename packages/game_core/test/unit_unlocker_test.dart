import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_core/testing/unit_unlocker.dart' show free;

GameState stateWith(Set<String> done) => GameState.empty().copyWith(
      research: {'p': PlayerResearch(completed: done)},
    );

void main() {
  group('unit unlockers', () {
    test('every unit type has an unlocking technology or is on the list of free types (and not both)', () {
      for (final t in UnitType.values) {
        final unlockers = [for (final tech in TechTree.standard.technologies) if (tech.unlocksUnits.contains(t)) tech.id];
        if (free.containsKey(t)) {
          expect(unlockers, isEmpty, reason: '${t.name} is listed as free but $unlockers unlock it');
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
