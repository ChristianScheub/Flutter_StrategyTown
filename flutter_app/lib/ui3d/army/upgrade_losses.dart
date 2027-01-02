import 'package:game_core/game_core.dart';

/// What units get worse at when they become their successor. An upgrade cannot be undone, so its button and its row in the
/// army overview say it.
abstract final class UpgradeLosses {
  /// The values that fall when [units], all of one type, become [next], each as the key of its text with both numbers. The
  /// numbers before are those of the units themselves (the highest of them): a unit of an older game keeps its values. The
  /// health counts with the bonuses of research on both sides, as the upgrade gives them.
  static List<(String, Map<String, Object>)> of(GameState state, List<Unit> units, UnitType next) {
    final to = UnitSpecs.of(next);
    int most(int? Function(Unit u) value) => units.fold(0, (m, u) {
          final v = value(u) ?? 0;
          return v > m ? v : m;
        });
    return [
      for (final (key, before, after) in [
        ('actionCards:upgradeRange', most((u) => u.combatCapability?.attackRange), to.range),
        ('actionCards:upgradeAttack', most((u) => u.combatCapability?.attackValue), to.attack),
        ('actionCards:upgradeDefence', most((u) => u.combatCapability?.defenseValue), to.defense),
        ('actionCards:upgradeHealth', most((u) => u.combatCapability?.maxHealth), UnitUpgradeRules.healthOf(state, units.first.ownerID, next)),
      ])
        if (after < before) (key, {'from': before, 'to': after}),
    ];
  }

  /// The actions a round that fall, for the row of the army overview. The button of the unit always tells how far it walks.
  static List<(String, Map<String, Object>)> actions(Iterable<Unit> units, UnitType next) {
    final before = units.fold(0, (m, u) => u.maxActions > m ? u.maxActions : m), after = UnitSpecs.of(next).actions;
    return [if (after < before) ('armyOverview:upgradeActions', {'from': before, 'to': after})];
  }
}
