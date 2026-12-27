import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';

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
      Harbour h => tr('buildingLevelText:harbourNext',
          args: {'from': _pct(h.boatDiscount), 'to': _pct((up as Harbour).boatDiscount)}),
      Barracks k => tr('buildingLevelText:barracksNext',
          args: {'from': _pct(k.trainingDiscount), 'to': _pct((up as Barracks).trainingDiscount)}),
      _ when b.type == BuildingType.airfield => _seatStep(b, up),
      _ when _bonusKind(b.type) != null => tr('buildingLevelText:bonusNext', args: {
          'kind': _bonusKind(b.type)!,
          'from': _pct(_bonusShare(b)),
          'to': _pct(_bonusShare(up)),
        }),
      _ => null,
    };
  }

  /// "Max level (N)" for a building at its highest level ("No upgrades" for
  /// one whose level has no effect), else null.
  static String? maxLevel(Building b) {
    if (!b.atMaxLevel) return null;
    if (b.maxLevel == 1) return tr('buildingLevelText:noUpgrades');
    // Without a highest level of its own: its next upgrade would cost more
    // than a store holds.
    return b.maxLevel == null || b.level < b.maxLevel!
        ? tr('buildingLevelText:maxLevel')
        : tr('buildingLevelText:maxLevelOf', args: {'level': b.maxLevel!});
  }

  static String? _effect(Building b) => switch (b) {
        Harbour h => tr('buildingLevelText:harbourNow', args: {'discount': _pct(h.boatDiscount)}),
        Barracks k => tr('buildingLevelText:barracksNow', args: {'discount': _pct(k.trainingDiscount)}),
        _ when b.type == BuildingType.airfield =>
          tr('buildingLevelText:airfieldNow', args: {'seats': _seats(b)}),
        _ when _bonusKind(b.type) != null => tr('buildingLevelText:bonusNow', args: {
            'kind': _bonusKind(b.type)!,
            'share': _pct(_bonusShare(b)),
          }),
        _ => null,
      };

  static int _seats(Building airfield) => AirBases.airfieldSeats + airfield.effectiveLevel - 1;

  /// The level from which an airfield has a flak of its own.
  static const int _flakLevel = 8;

  static String _seatStep(Building b, Building up) {
    final args = {'from': _seats(b), 'to': _seats(up), 'level': _flakLevel};
    return tr(b.effectiveLevel < _flakLevel ? 'buildingLevelText:seatsFlak' : 'buildingLevelText:seatsNext', args: args);
  }

  static String? _bonusKind(BuildingType t) => switch (t) {
        BuildingType.mill => tr('buildingLevelText:bonusFood'),
        BuildingType.sawmill => tr('buildingLevelText:bonusWood'),
        BuildingType.masonsLodge => tr('buildingLevelText:bonusStoneIron'),
        _ => null,
      };

  /// What one bonus building adds at its level (research boosts left out).
  static double _bonusShare(Building b) =>
      ResearchRules.bonusPerBuilding + ResearchRules.bonusPerLevel * (b.effectiveLevel - 1);
}
