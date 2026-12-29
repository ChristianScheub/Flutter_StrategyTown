import 'conditions.dart';
import 'objectives.dart';

/// The triggers a mission has without writing them down: they only remember, so that what has ended stays ended, also
/// after a save. They have no effect, belong to every stage and are checked like every other trigger.
///
/// - `until:<order id>` ends the order for good (`Order.until`).
/// - `quiet:<side>` ends the quiet start of a side with a `SideBrief`.
abstract final class ImpliedTriggers {
  static const String _until = 'until:', _quiet = 'quiet:';

  static String until(String orderId) => '$_until$orderId';

  static String quiet(String side) => '$_quiet$side';

  static List<Trigger> of(Objectives mission) => [
        for (final order in mission.orders)
          if (order.until case final condition?) Trigger(until(order.id!), condition, const []),
        for (final MapEntry(key: side, value: brief) in mission.briefs.entries)
          if (brief.quietRounds > 0)
            Trigger(quiet(side),
                AnyOf([SideStruck(side), EnemyNear(side, brief.near), RoundReached(brief.quietRounds + 1)]), const []),
      ];
}
