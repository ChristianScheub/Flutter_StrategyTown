import 'package:game_core/game_core.dart';

/// One model a prop can be drawn with.
class PropVariant {
  /// Stable id, used in [PropInstance.kind] and in the logs.
  final String id;

  /// Model file under `assets/models/vegetation/` (a glb, cooked by the build hook).
  final String file;

  /// Relative chance of this variant when a rule places a prop.
  final double weight;

  /// Scale range; each prop draws a random scale in [scaleMin, scaleMax].
  /// One map tile is one unit, so a tree of 10.5 units high at scale 0.12 stands
  /// about 1.3 tiles high.
  final double scaleMin;
  final double scaleMax;

  /// Whether the prop sways in the wind (the layer reads this later).
  final bool sways;

  const PropVariant({
    required this.id,
    required this.file,
    this.weight = 1,
    required this.scaleMin,
    required this.scaleMax,
    this.sways = false,
  });
}

/// A rule: which tiles get which props, and how many.
class PropRule {
  /// Name for logs and tests.
  final String name;

  /// The tile type the rule applies to.
  final TileType tileType;

  /// The resource the tile must carry (null: a tile without resource). Ignored when
  /// [anyResource] is true.
  final ResourceType? resourceType;

  /// When true, the rule applies whatever resource the tile has.
  final bool anyResource;

  /// Share of the matching tiles that get this rule (0 to 1). Decided per tile.
  final double chance;

  /// Props placed on a tile the rule applies to: a random count in
  /// [minCount, maxCount]. Each prop picks one of [variants] by weight.
  final int minCount;
  final int maxCount;

  final List<PropVariant> variants;

  const PropRule({
    required this.name,
    required this.tileType,
    this.resourceType,
    this.anyResource = false,
    this.chance = 1,
    required this.minCount,
    required this.maxCount,
    required this.variants,
  });

  /// Whether the rule applies to a tile of this type and resource.
  bool matches(TileType type, ResourceType? resource) {
    if (type != tileType) return false;
    return anyResource || resource == resourceType;
  }
}

/// The table of prop kinds: where each kind grows, how dense it is and which model
/// it uses. Plain data: change a row to change the look; no code depends on the
/// rows. The placer reads the rules in order, and every rule is decided on its own.
///
/// To add a kind, add a [PropVariant] to an existing rule or a new [PropRule]:
/// give it an id, the model file (put the glb in `assets/models/vegetation/` and
/// add a line to its `SOURCES.md`), the tile type, the chance and the count.
/// Densities: [PropRule.minCount]..[PropRule.maxCount] props per tile that the
/// rule applies to; [PropRule.chance] is the share of such tiles.
class VegetationTable {
  final List<PropRule> rules;

  const VegetationTable(this.rules);

  /// Every variant of every rule, by id (first wins when two rows share an id).
  Map<String, PropVariant> get variantsById {
    final out = <String, PropVariant>{};
    for (final r in rules) {
      for (final v in r.variants) {
        out.putIfAbsent(v.id, () => v);
      }
    }
    return out;
  }

  /// The default table of the realistic map.
  static const VegetationTable standard = VegetationTable([
    // Forest: about 10 trees per forest tile, 62 % pines and 38 % broadleaf.
    PropRule(
      name: 'forest',
      tileType: TileType.forest,
      anyResource: true,
      minCount: 8,
      maxCount: 12,
      variants: [
        PropVariant(id: 'pine', file: 'pine_tree.glb', weight: 0.62, scaleMin: 0.11, scaleMax: 0.13, sways: true),
        PropVariant(id: 'broadleaf_forest', file: 'broadleaf_tree.glb', weight: 0.38, scaleMin: 0.13, scaleMax: 0.16, sways: true),
      ],
    ),
    // Grass: 5 % of the tiles get one single broadleaf tree.
    PropRule(
      name: 'grass_tree',
      tileType: TileType.grass,
      chance: 0.05,
      minCount: 1,
      maxCount: 1,
      variants: [
        PropVariant(id: 'broadleaf_single', file: 'broadleaf_tree.glb', scaleMin: 0.13, scaleMax: 0.16, sways: true),
      ],
    ),
    // Grass: 22 % of the tiles get two bushes.
    PropRule(
      name: 'grass_bush',
      tileType: TileType.grass,
      chance: 0.22,
      minCount: 2,
      maxCount: 2,
      variants: [
        PropVariant(id: 'bush', file: 'bush_green.glb', scaleMin: 0.3, scaleMax: 0.4, sways: true),
      ],
    ),
    // Mountain without resource: 35 % of the tiles get one rock.
    PropRule(
      name: 'mountain_rock',
      tileType: TileType.mountain,
      chance: 0.35,
      minCount: 1,
      maxCount: 1,
      variants: [
        PropVariant(id: 'rock', file: 'rock.glb', scaleMin: 0.3, scaleMax: 0.45),
      ],
    ),
    // Stone and iron resource tiles: three rocks each.
    PropRule(
      name: 'stone_rocks',
      tileType: TileType.mountain,
      resourceType: ResourceType.stone,
      minCount: 3,
      maxCount: 3,
      variants: [
        PropVariant(id: 'rock_stone', file: 'rock.glb', scaleMin: 0.3, scaleMax: 0.45),
      ],
    ),
    PropRule(
      name: 'iron_rocks',
      tileType: TileType.mountain,
      resourceType: ResourceType.iron,
      minCount: 3,
      maxCount: 3,
      variants: [
        PropVariant(id: 'rock_iron', file: 'rock.glb', scaleMin: 0.3, scaleMax: 0.45),
      ],
    ),
  ]);
}
