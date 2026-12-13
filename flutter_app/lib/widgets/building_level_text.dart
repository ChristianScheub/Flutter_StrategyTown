import 'package:game_core/game_core.dart';

/// What the level of a building does, in words, for the action panels (2D
/// and 3D): now and after the next upgrade. Only for the types whose level
/// has a bonus that is easy to miss (bonus buildings, barracks, harbour,
/// airfield); null for the others.
class BuildingLevelText {
  BuildingLevelText._();

  static String _pct(double share) => '${(share * 100).round()}%';

  /// The bonus of [b] at its level, e.g. "Boats 10% cheaper".
  static String? now(Building b) => _effect(b);

  /// The upgrade's effect, e.g. "Boats 10% → 15% cheaper"; null at the
  /// highest level or for types without such a bonus.
  static String? next(Building b) {
    if (b.atMaxLevel) return null;
    final up = b.upgrade();
    return switch (b) {
      Harbour h => 'Boats ${_pct(h.boatDiscount)} → ${_pct((up as Harbour).boatDiscount)} cheaper',
      Barracks k => 'Training ${_pct(k.trainingDiscount)} → ${_pct((up as Barracks).trainingDiscount)} cheaper',
      _ when b.type == BuildingType.airfield => _fuelStep(b, up),
      _ when _bonusKind(b.type) != null =>
        '${_bonusKind(b.type)} +${_pct(_bonusShare(b))} → +${_pct(_bonusShare(up))}',
      _ => null,
    };
  }

  /// "Max level (N)" for a building at its highest level ("No upgrades" for
  /// one whose level has no effect), else null.
  static String? maxLevel(Building b) {
    if (!b.atMaxLevel) return null;
    if (b.maxLevel == 1) return 'No upgrades';
    // Without a highest level of its own: its next upgrade would cost more
    // than a store holds.
    return b.maxLevel == null || b.level < b.maxLevel! ? 'Max level' : 'Max level (${b.maxLevel})';
  }

  static String? _effect(Building b) => switch (b) {
        Harbour h => 'Boats trained here ${_pct(h.boatDiscount)} cheaper',
        Barracks k => 'Training ${_pct(k.trainingDiscount)} cheaper',
        _ when b.type == BuildingType.airfield => 'Aircraft fuel range +${AirRules.fuelBonus(b)} around this airfield',
        _ when _bonusKind(b.type) != null => '${_bonusKind(b.type)} +${_pct(_bonusShare(b))} (the best 3 count)',
        _ => null,
      };

  static String _fuelStep(Building b, Building up) {
    final now = AirRules.fuelBonus(b), then = AirRules.fuelBonus(up);
    if (then > now) return 'Aircraft fuel range +$now → +$then';
    return 'Aircraft fuel range +$now (+${now + 1} at level ${(now + 1) * 2})';
  }

  static String? _bonusKind(BuildingType t) => switch (t) {
        BuildingType.mill => 'Food',
        BuildingType.sawmill => 'Wood',
        BuildingType.masonsLodge => 'Stone and iron',
        _ => null,
      };

  /// What one bonus building adds at its level (research boosts left out).
  static double _bonusShare(Building b) =>
      ResearchRules.bonusPerBuilding + ResearchRules.bonusPerLevel * (b.effectiveLevel - 1);
}
