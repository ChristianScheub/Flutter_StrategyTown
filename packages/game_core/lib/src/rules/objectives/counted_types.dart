import '../../models/units/unit.dart';
import '../../models/units/unit_spec.dart';
import 'conditions.dart';
import 'objectives.dart';

/// The types with a successor that a mission counts by name, so that an upgrade can neither lose a mission, nor put a goal
/// out of reach, nor hide or add a loss.
final class CountedTypes {
  const CountedTypes._(this.needed, this.bound);

  /// Counted by a condition that does not count the successor.
  final Set<UnitType> needed;

  /// [needed], and the types whose successor alone is counted among the losses.
  final Set<UnitType> bound;

  static CountedTypes of(Objectives mission) {
    final needed = <UnitType>{}, bound = <UnitType>{};
    void read(Iterable<UnitType> types, {required bool losses}) {
      final counted = types.toSet();
      for (final type in UnitType.values) {
        final next = UnitSpecs.of(type).successor;
        if (next == null || counted.contains(type) == counted.contains(next)) continue;
        if (counted.contains(type)) needed.add(type);
        if (losses || counted.contains(type)) bound.add(type);
      }
    }

    void walk(Condition condition) {
      switch (condition) {
        case Not(:final of):
          walk(of);
        case AllOf(:final of) || AnyOf(:final of):
          of.forEach(walk);
        case Lasting():
          walk(condition.when);
          if (condition.paused case final paused?) walk(paused);
        case Units(:final types) when types.isNotEmpty:
          read(types, losses: false);
        case LostAtMost(:final units) when units.isNotEmpty:
          read(units, losses: true);
      }
    }

    conditionsOf(mission).forEach(walk);
    return CountedTypes._(needed, bound);
  }

  /// Every condition that decides something in [mission]: goals, stars, defeats, triggers and orders.
  static Iterable<Condition> conditionsOf(Objectives mission) sync* {
    for (final stage in mission.stages) {
      yield* stage.goals.map((g) => g.when);
      yield* stage.triggers.map((t) => t.when);
    }
    yield* mission.triggers.map((t) => t.when);
    yield* mission.defeat;
    yield* mission.stars.map((g) => g.when);
    for (final order in mission.orders) {
      if (order.when case final condition?) yield condition;
      if (order.until case final condition?) yield condition;
    }
  }
}
