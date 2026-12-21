import 'building.dart';

/// How a kind of building is shown: one table instead of a switch in every
/// screen. A new building needs an entry here, its costs in
/// [baseBuildingCosts], and its rules.
class BuildingSpec {
  final String name;
  final String emoji;

  /// ARGB colour of the building's tile.
  final int color;

  const BuildingSpec(this.name, this.emoji, this.color);
}

class BuildingSpecs {
  BuildingSpecs._();

  static BuildingSpec of(BuildingType type) => _specs[type]!;

  static const _specs = <BuildingType, BuildingSpec>{
    BuildingType.cityCenter: BuildingSpec('City Center', '🏛️', 0xFF5D4037),
    BuildingType.farm: BuildingSpec('Farm', '🌾', 0xFF8BC34A),
    BuildingType.mine: BuildingSpec('Mine', '⛏️', 0xFF607D8B),
    BuildingType.lumberCamp: BuildingSpec('Lumber Camp', '🪓', 0xFF795548),
    BuildingType.warehouse: BuildingSpec('Warehouse', '🏭', 0xFF9E9E9E),
    BuildingType.barracks: BuildingSpec('Barracks', '🏰', 0xFFBDB76B),
    BuildingType.defensiveTower: BuildingSpec('Defensive Tower', '🗼', 0xFF4A148C),
    BuildingType.wall: BuildingSpec('Wall', '🧱', 0xFF424242),
    BuildingType.library: BuildingSpec('Library', '📚', 0xFF6D4C41),
    BuildingType.university: BuildingSpec('University', '🎓', 0xFF283593),
    BuildingType.sawmill: BuildingSpec('Sawmill', '🪚', 0xFF8D6E63),
    BuildingType.mill: BuildingSpec('Mill', '🌬️', 0xFFAED581),
    BuildingType.masonsLodge: BuildingSpec("Mason's Lodge", '🧱', 0xFF78909C),
    BuildingType.market: BuildingSpec('Market', '⚖️', 0xFFFFB74D),
    BuildingType.fortress: BuildingSpec('Fortress', '🏯', 0xFF37474F),
    BuildingType.harbour: BuildingSpec('Harbour', '⚓', 0xFF0277BD),
    BuildingType.dam: BuildingSpec('Dam', '🌉', 0xFF6D4C41),
    BuildingType.airfield: BuildingSpec('Airfield', '🛩️', 0xFF546E7A),
    BuildingType.flakTower: BuildingSpec('Flak Tower', '🎯', 0xFF6A1B9A),
    BuildingType.housing: BuildingSpec('Housing', '🏘️', 0xFFC0A080),
    BuildingType.greatLibrary: BuildingSpec('Great Library', '📜', 0xFF5E35B1),
    BuildingType.arena: BuildingSpec('Arena', '🏟️', 0xFFB71C1C),
    BuildingType.granary: BuildingSpec('Granary', '🌽', 0xFFF9A825),
    BuildingType.lighthouse: BuildingSpec('Lighthouse', '🗼', 0xFF0288D1),
    BuildingType.missileSilo: BuildingSpec('Missile Silo', '🚀', 0xFF495363),
    BuildingType.manhattanProject: BuildingSpec('Manhattan Project', '☢️', 0xFF495363),
    BuildingType.missileDefence: BuildingSpec('Missile Defence', '🛡️', 0xFF526783),
    BuildingType.spaceCentre: BuildingSpec('Space Centre', '🛰️', 0xFF526783),
    BuildingType.dataCentre: BuildingSpec('Data Centre', '🖥️', 0xFF00838F),
    BuildingType.laserDefence: BuildingSpec('Laser Defence', '🔦', 0xFF00695C),
  };
}
