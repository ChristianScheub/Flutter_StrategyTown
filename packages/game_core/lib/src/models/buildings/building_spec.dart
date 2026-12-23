import 'building.dart';

/// How a kind of building is shown: one table instead of a switch in every
/// screen. A new building needs an entry here, its costs in
/// [baseBuildingCosts], and its rules.
class BuildingSpec {
  /// Where the app finds the texts of this building: `building.<textKey>.name`
  /// and `.description` in `flutter_app/assets/i18n/translations.json`.
  final String textKey;

  /// The English name: what saves, logs and the backend use.
  final String name;
  final String emoji;

  /// ARGB colour of the building's tile.
  final int color;

  const BuildingSpec(this.name, this.emoji, this.color, {required this.textKey});
}

class BuildingSpecs {
  BuildingSpecs._();

  static BuildingSpec of(BuildingType type) => _specs[type]!;

  static const _specs = <BuildingType, BuildingSpec>{
    BuildingType.cityCenter: BuildingSpec('City Center', '🏛️', 0xFF5D4037, textKey: 'cityCenter'),
    BuildingType.farm: BuildingSpec('Farm', '🌾', 0xFF8BC34A, textKey: 'farm'),
    BuildingType.mine: BuildingSpec('Mine', '⛏️', 0xFF607D8B, textKey: 'mine'),
    BuildingType.lumberCamp: BuildingSpec('Lumber Camp', '🪓', 0xFF795548, textKey: 'lumberCamp'),
    BuildingType.warehouse: BuildingSpec('Warehouse', '🏭', 0xFF9E9E9E, textKey: 'warehouse'),
    BuildingType.barracks: BuildingSpec('Barracks', '🏰', 0xFFBDB76B, textKey: 'barracks'),
    BuildingType.defensiveTower: BuildingSpec('Defensive Tower', '🗼', 0xFF4A148C, textKey: 'defensiveTower'),
    BuildingType.wall: BuildingSpec('Wall', '🧱', 0xFF424242, textKey: 'wall'),
    BuildingType.library: BuildingSpec('Library', '📚', 0xFF6D4C41, textKey: 'library'),
    BuildingType.university: BuildingSpec('University', '🎓', 0xFF283593, textKey: 'university'),
    BuildingType.sawmill: BuildingSpec('Sawmill', '🪚', 0xFF8D6E63, textKey: 'sawmill'),
    BuildingType.mill: BuildingSpec('Mill', '🌬️', 0xFFAED581, textKey: 'mill'),
    BuildingType.masonsLodge: BuildingSpec("Mason's Lodge", '🧱', 0xFF78909C, textKey: 'masonsLodge'),
    BuildingType.market: BuildingSpec('Market', '⚖️', 0xFFFFB74D, textKey: 'market'),
    BuildingType.fortress: BuildingSpec('Fortress', '🏯', 0xFF37474F, textKey: 'fortress'),
    BuildingType.harbour: BuildingSpec('Harbour', '⚓', 0xFF0277BD, textKey: 'harbour'),
    BuildingType.dam: BuildingSpec('Dam', '🌉', 0xFF6D4C41, textKey: 'dam'),
    BuildingType.airfield: BuildingSpec('Airfield', '🛩️', 0xFF546E7A, textKey: 'airfield'),
    BuildingType.flakTower: BuildingSpec('Flak Tower', '🎯', 0xFF6A1B9A, textKey: 'flakTower'),
    BuildingType.housing: BuildingSpec('Housing', '🏘️', 0xFFC0A080, textKey: 'housing'),
    BuildingType.greatLibrary: BuildingSpec('Great Library', '📜', 0xFF5E35B1, textKey: 'greatLibrary'),
    BuildingType.arena: BuildingSpec('Arena', '🏟️', 0xFFB71C1C, textKey: 'arena'),
    BuildingType.granary: BuildingSpec('Granary', '🌽', 0xFFF9A825, textKey: 'granary'),
    BuildingType.lighthouse: BuildingSpec('Lighthouse', '🗼', 0xFF0288D1, textKey: 'lighthouse'),
    BuildingType.missileSilo: BuildingSpec('Missile Silo', '🚀', 0xFF495363, textKey: 'missileSilo'),
    BuildingType.manhattanProject: BuildingSpec('Manhattan Project', '☢️', 0xFF495363, textKey: 'manhattanProject'),
    BuildingType.missileDefence: BuildingSpec('Missile Defence', '🛡️', 0xFF526783, textKey: 'missileDefence'),
    BuildingType.spaceCentre: BuildingSpec('Space Centre', '🛰️', 0xFF526783, textKey: 'spaceCentre'),
    BuildingType.dataCentre: BuildingSpec('Data Centre', '🖥️', 0xFF00838F, textKey: 'dataCentre'),
    BuildingType.laserDefence: BuildingSpec('Laser Defence', '🔦', 0xFF00695C, textKey: 'laserDefence'),
  };
}
