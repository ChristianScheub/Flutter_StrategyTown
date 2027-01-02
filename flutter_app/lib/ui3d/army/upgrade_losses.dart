import 'package:game_core/game_core.dart';

/// Range, attack, defence and health.
typedef _Values = (int, int, int, int);

/// What a unit gets worse at when it becomes its successor. An upgrade cannot be undone, so its button and its row in the
/// army overview say it.
abstract final class UpgradeLosses {
  /// The few old types whose values are not in the unit table, made once.
  static final Map<UnitType, _Values?> _made = {};

  static _Values? _valuesOf(UnitType type) {
    final spec = UnitSpecs.of(type);
    if (spec.builtFromSpec) return (spec.range, spec.attack, spec.defense, spec.health);
    return _made.putIfAbsent(type, () {
      final c = UnitFactory.createUnit(type, const Position(x: 0, y: 0), ownerID: '').combatCapability;
      return c == null ? null : (c.attackRange, c.attackValue, c.defenseValue, c.maxHealth);
    });
  }

  /// The values that fall from [from] to [to], each as the key of its text with both numbers.
  static List<(String, Map<String, Object>)> of(UnitType from, UnitType to) {
    final a = _valuesOf(from), b = _valuesOf(to);
    if (a == null || b == null) return const [];
    return [
      for (final (key, before, after) in [
        ('actionCards:upgradeRange', a.$1, b.$1),
        ('actionCards:upgradeAttack', a.$2, b.$2),
        ('actionCards:upgradeDefence', a.$3, b.$3),
        ('actionCards:upgradeHealth', a.$4, b.$4),
      ])
        if (after < before) (key, {'from': before, 'to': after}),
    ];
  }
}
