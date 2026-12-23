import '../models/buildings/building.dart';
import 'city_area.dart';
import 'claim_balance.dart';

/// The order in which the claims of a [Territory] are resolved (concept ConceptBorder.md, section 6.2): a tile goes to the first
/// tier that reaches it. Cities come first (their core, then their countryside, nearest city wins), then fortresses and towers,
/// then outposts and harbours; a building that claims nothing around itself only holds the tile it stands on.
enum SourceTier {
  /// A city centre: its core and its countryside.
  city,

  /// A fortress or a defensive tower.
  fortification,

  /// A mine, a lumber camp, a farm or a harbour.
  outpost,

  /// Every other building: radius 0, only its own tile.
  site,
}

/// A building as a source of claims: every building is one (a wall or a barracks claims a radius of 0, only the tile it stands
/// on). Built from a [Building]; the position in the building list is its age ([order]): the older one comes first.
final class TerritorySource {
  const TerritorySource._({
    required this.id,
    required this.ownerId,
    required this.type,
    required this.x,
    required this.y,
    required this.radius,
    required this.tier,
  });

  /// The source of [building]. Its age is the place of the building in the list of buildings (the older first), which is also
  /// the place of the source in [Territory.sources].
  factory TerritorySource.of(Building building) => building.territorySource;

  /// Works the source of [building] out anew: what [Building.territorySource] keeps. Ask [TerritorySource.of].
  factory TerritorySource.fresh(Building building) {
    final (tier, radius) = claimOf(building);
    return TerritorySource._(
      id: building.id,
      ownerId: building.ownerID,
      type: building.type,
      x: building.position.x,
      y: building.position.y,
      radius: radius,
      tier: tier,
    );
  }

  final String id;
  final String ownerId;
  final BuildingType type;
  final int x, y;

  /// The Manhattan radius of the claim; for a city the radius of its countryside ([CityArea.claimRadiusFor]), whose core is
  /// the one of [CityArea].
  final int radius;
  final SourceTier tier;

  /// Whether this source is [building] as far as claims go: same id, owner, type, tile and radius (health and the like do not
  /// matter).
  bool describes(Building building) =>
      id == building.id &&
      ownerId == building.ownerID &&
      type == building.type &&
      x == building.position.x &&
      y == building.position.y &&
      radius == claimOf(building).$2;

  /// What [b] claims: its tier and the radius, by its type and its effective level (a city by its level, like [CityArea]). The one
  /// exhaustive switch over [BuildingType]: a new building type has to say what it claims.
  static (SourceTier, int) claimOf(Building b) => claimFor(b.type, level: b.level, effectiveLevel: b.effectiveLevel);

  /// What a building of [type] claims at [level] ([effectiveLevel]: the level that counts for outposts and towers). Needs no
  /// building: the build preview asks it for a building that does not exist yet.
  static (SourceTier, int) claimFor(BuildingType type, {int level = 1, int effectiveLevel = 1}) {
    return switch (type) {
      BuildingType.cityCenter => (SourceTier.city, CityArea.claimRadiusFor(level)),
      BuildingType.fortress => (SourceTier.fortification, ClaimBalance.fortressRadius),
      BuildingType.defensiveTower => (
          SourceTier.fortification,
          ClaimBalance.grown(ClaimBalance.towerRadius, ClaimBalance.towerGrowthLevels, effectiveLevel)
        ),
      BuildingType.harbour => (SourceTier.outpost, ClaimBalance.harbourRadius),
      BuildingType.farm || BuildingType.mine || BuildingType.lumberCamp => (
          SourceTier.outpost,
          ClaimBalance.grown(ClaimBalance.outpostRadius, ClaimBalance.outpostGrowthLevels, effectiveLevel)
        ),
      BuildingType.warehouse ||
      BuildingType.barracks ||
      BuildingType.library ||
      BuildingType.university ||
      BuildingType.sawmill ||
      BuildingType.mill ||
      BuildingType.masonsLodge ||
      BuildingType.market ||
      BuildingType.dam ||
      BuildingType.wall ||
      BuildingType.airfield ||
      BuildingType.flakTower ||
      BuildingType.housing ||
      BuildingType.greatLibrary ||
      BuildingType.arena ||
      BuildingType.granary ||
      BuildingType.lighthouse ||
      BuildingType.missileSilo ||
      BuildingType.missileDefence ||
      BuildingType.manhattanProject ||
      BuildingType.laserDefence ||
      BuildingType.dataCentre ||
      BuildingType.spaceCentre =>
        (SourceTier.site, 0),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is TerritorySource &&
      id == other.id &&
      ownerId == other.ownerId &&
      type == other.type &&
      x == other.x &&
      y == other.y &&
      radius == other.radius;

  @override
  int get hashCode => Object.hash(id, ownerId, type, x, y, radius);

  @override
  String toString() => 'TerritorySource($id, $ownerId, ${type.name} at $x,$y, radius $radius)';
}
