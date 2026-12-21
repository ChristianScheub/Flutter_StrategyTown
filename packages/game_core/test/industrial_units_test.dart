import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('airships can build and use a base before flight', () {
    for (final tech in ['', 'airships', 'flight']) {
      final s = GameState.empty().copyWith(research: {'p': PlayerResearch(completed: {tech})});
      expect(ResearchRules.canBuild(s, 'p', BuildingType.airfield), tech.isNotEmpty);
      expect(ResearchRules.canTrain(s, 'p', UnitType.airship), tech == 'airships');
      expect(ResearchRules.canTrain(s, 'p', UnitType.bomber), isFalse);
    }
  });

  test('protective equipment gives only the infantry line ten percent defence', () {
    final bonus = TechTree.standard.byId('protective_equipment')!.defenceBonus;
    expect(bonus, {for (final t in MasteryRules.unitsOf(MasteryLine.infantry)) t: 0.1});
  });
}
