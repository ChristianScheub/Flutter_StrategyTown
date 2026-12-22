import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:test/test.dart';

import 'modernisation_test.dart' show at, field, me, other, unit;

void main() {
  test('shared sight ends when the alliance ends', () {
    final s = field(research: {other: const PlayerResearch(completed: {'agi_1'})});
    final shared = s.copyWith(diplomacy: s.diplomacy.withRelation(
        me, other, const Relation(DiplomaticStatus.alliance, since: 1)));
    expect(Vision.agiSight(shared, me), isTrue);
    expect(Vision.agiSight(s, me), isFalse);
  });

  for (final fog in [true, false]) {
    for (final victory in [true, false]) {
      test('AGI sight follows research and movement, fog=$fog victory=$victory',
          () {
        final scout = unit(UnitType.specialForces, x: 70, owner: other);
        final sub = unit(UnitType.submarine, x: 72, owner: other);
        final city =
            Building.create(BuildingType.cityCenter, at(80), ownerID: other);
        final base = field(units: [
          scout,
          sub
        ], buildings: [
          Building.create(BuildingType.cityCenter, at(0), ownerID: me),
          city,
        ]).copyWith(fogOfWar: fog, researchVictory: victory, turn: 37);
        final tracker = PerceptionTracker(me);
        expect(tracker.of(base).units, isEmpty);
        final state = base.copyWith(research: {
          me: const PlayerResearch(completed: {'agi_1'})
        });
        expect(Vision.of(state, me).sees(at(500)), isTrue);
        expect(Vision.of(state, other).sees(at(500)), isFalse);
        expect(Perception.of(state, me).buildings, contains(city));
        expect(tracker.of(state).units, containsAll([scout, sub]));
        expect(AiView(tracker.of(state), me).visibleEnemyUnits,
            containsAll([scout, sub]));
        expect(StealthRules.detectedAt(state, {me}, at(90), sub.spec.stealth!),
            isTrue);
        final moved = state.copyWith(units: [scout.copyWith(position: at(83))]);
        expect(tracker.of(moved).units.single.position, at(83));
        final loaded = GameState.fromJson(moved.toJson());
        expect(Perception.of(loaded, me).units.single.position, at(83));
        expect(tracker.of(moved.copyWith(research: {})).units, isEmpty);
      });
    }
  }
}
