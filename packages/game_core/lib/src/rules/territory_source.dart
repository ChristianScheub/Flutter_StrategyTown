import '../models/buildings/building.dart';
import '../models/map/position.dart';
import 'city_area.dart';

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

/// How far each kind of building claims land around itself. The one place of these numbers (the knobs of Q-03 in the concept),
/// like [CityGrowth] for the city and [TowerBalance] for the towers.
abstract final class ClaimBalance {
  /// A fortress claims a diamond of this radius.
  static const int fortressRadius = 4;

  /// A harbour claims a diamond of this radius.
  static const int harbourRadius = 2;

  /// A defensive tower claims 2 tiles around it, one more from level 5 and one more from level 10 (at most 4).
  static const int towerRadius = 2;
  static const List<int> towerGrowthLevels = [5, 10];

  /// A mine, lumber camp or farm claims 1 tile around it, 2 from level 5 and 3 from level 10 (they have no level cap, so the
  /// radius has one).
  static const int outpostRadius = 1;
  static const List<int> outpostGrowthLevels = [5, 10];

  /// [base] plus one for each of [levels] that [level] has reached.
  static int grown(int base, List<int> levels, int level) {
    var r = base;
    for (final l in levels) {
      if (level >= l) r++;
    }
    return r;
  }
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
    required this.order,
  });

  /// The source of [building], which stands at [order] in the building list.
  factory TerritorySource.of(Building building, int order) {
    final (tier, radius) = claimOf(building);
    return TerritorySource._(
      id: building.id,
      ownerId: building.ownerID,
      type: building.type,
      x: building.position.x,
      y: building.position.y,
      radius: radius,
      tier: tier,
      order: order,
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

  /// The position in the building list of the true state: the age (older first).
  final int order;

  Position get position => Position(x: x, y: y);

  /// Whether this source is [building] as far as claims go: same id, owner, type, tile and radius (health and the like do not
  /// matter).
  bool describes(Building building) =>
      id == building.id &&
      ownerId == building.ownerID &&
      type == building.type &&
      x == building.position.x &&
      y == building.position.y &&
      radius == claimOf(building).$2;

  /// What [b] claims: its tier and the radius, by its type and its effective level. The one exhaustive switch over
  /// [BuildingType]: a new building type has to say what it claims.
  static (SourceTier, int) claimOf(Building b) {
    final level = b.effectiveLevel;
    return switch (b.type) {
      BuildingType.cityCenter => (SourceTier.city, CityArea.claimRadiusFor(b.level)),
      BuildingType.fortress => (SourceTier.fortification, ClaimBalance.fortressRadius),
      BuildingType.defensiveTower => (
          SourceTier.fortification,
          ClaimBalance.grown(ClaimBalance.towerRadius, ClaimBalance.towerGrowthLevels, level)
        ),
      BuildingType.harbour => (SourceTier.outpost, ClaimBalance.harbourRadius),
      BuildingType.farm || BuildingType.mine || BuildingType.lumberCamp => (
          SourceTier.outpost,
          ClaimBalance.grown(ClaimBalance.outpostRadius, ClaimBalance.outpostGrowthLevels, level)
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
      BuildingType.lighthouse =>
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
      radius == other.radius &&
      order == other.order;

  @override
  int get hashCode => Object.hash(id, ownerId, type, x, y, radius, order);

  @override
  String toString() => 'TerritorySource($id, $ownerId, ${type.name} at $x,$y, radius $radius)';
}
