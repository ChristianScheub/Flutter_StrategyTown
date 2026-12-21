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
  /// One map tile is one unit and the models are made in tiles, so a scale of 1
  /// is the size as modelled.
  final double scaleMin;
  final double scaleMax;

  /// Whether the prop sways in the wind (the layer reads this later).
  final bool sways;

  /// The far version of this model (about a quarter of the triangles), or null.
  /// The far models carry no textures: the layer draws them with the materials of [file].
  String? get farFile => farModels.contains(file) ? file.replaceFirst('.glb', '_far.glb') : null;

  /// The third level of this model (about a fifth of the triangles of the near model), or null. It only throws shadows, for
  /// plants far from the camera. Like the far model it carries no textures.
  String? get far2File => farModels.contains(file) ? file.replaceFirst('.glb', '_far2.glb') : null;

  /// Models that have a far version (trees and bushes).
  static const Set<String> farModels = {
    'spruce_a.glb',
    'spruce_b.glb',
    'pine_a.glb',
    'spruce_snow.glb',
    'oak_a.glb',
    'oak_b.glb',
    'oak_c.glb',
    'birch_a.glb',
    'birch_b.glb',
    'bush_a.glb',
    'bush_b.glb',
    'bush_c.glb',
  };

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

  /// The default table of the realistic map. Every kind has several models, so a
  /// forest does not look cloned; the placer picks one by the position hash and the
  /// weights. The models are made by `tools/models/build_vegetation.py` and already
  /// have the size of the map (a tree about 1.1 to 1.6 tiles high, a bush 0.3 to 0.5,
  /// a rock 0.25 to 0.6 wide), so the scale ranges only add a little variation.
  static const VegetationTable standard = VegetationTable([
    // Forest: 3 to 4 trees per forest tile: spruces and a pine, oaks and birches.
    PropRule(
      name: 'forest',
      tileType: TileType.forest,
      anyResource: true,
      minCount: 3,
      maxCount: 4,
      variants: [
        PropVariant(id: 'spruce_a', file: 'spruce_a.glb', weight: 0.22, scaleMin: 0.8, scaleMax: 1.0, sways: true),
        PropVariant(id: 'spruce_b', file: 'spruce_b.glb', weight: 0.16, scaleMin: 0.8, scaleMax: 1.0, sways: true),
        PropVariant(id: 'pine_a', file: 'pine_a.glb', weight: 0.1, scaleMin: 0.85, scaleMax: 1.05, sways: true),
        PropVariant(id: 'oak_a', file: 'oak_a.glb', weight: 0.14, scaleMin: 0.8, scaleMax: 1.0, sways: true),
        PropVariant(id: 'oak_b', file: 'oak_b.glb', weight: 0.1, scaleMin: 0.8, scaleMax: 1.0, sways: true),
        PropVariant(id: 'oak_c', file: 'oak_c.glb', weight: 0.04, scaleMin: 0.8, scaleMax: 1.0, sways: true),
        PropVariant(id: 'birch_a', file: 'birch_a.glb', weight: 0.12, scaleMin: 0.8, scaleMax: 1.0, sways: true),
        PropVariant(id: 'birch_b', file: 'birch_b.glb', weight: 0.12, scaleMin: 0.8, scaleMax: 1.0, sways: true),
      ],
    ),
    // Forest floor: half of the forest tiles get a fern or a bush.
    PropRule(
      name: 'forest_floor',
      tileType: TileType.forest,
      anyResource: true,
      chance: 0.5,
      minCount: 1,
      maxCount: 2,
      variants: [
        PropVariant(id: 'fern', file: 'fern.glb', weight: 0.6, scaleMin: 0.8, scaleMax: 1.2),
        PropVariant(id: 'forest_bush', file: 'bush_a.glb', weight: 0.4, scaleMin: 0.8, scaleMax: 1.0, sways: true),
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
        PropVariant(id: 'oak_single_a', file: 'oak_a.glb', weight: 0.3, scaleMin: 0.95, scaleMax: 1.2, sways: true),
        PropVariant(id: 'oak_single_b', file: 'oak_b.glb', weight: 0.2, scaleMin: 0.95, scaleMax: 1.2, sways: true),
        PropVariant(id: 'oak_single_c', file: 'oak_c.glb', weight: 0.1, scaleMin: 0.95, scaleMax: 1.2, sways: true),
        PropVariant(id: 'birch_single_a', file: 'birch_a.glb', weight: 0.2, scaleMin: 0.95, scaleMax: 1.2, sways: true),
        PropVariant(id: 'birch_single_b', file: 'birch_b.glb', weight: 0.2, scaleMin: 0.95, scaleMax: 1.2, sways: true),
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
        PropVariant(id: 'bush_a', file: 'bush_a.glb', weight: 0.4, scaleMin: 0.8, scaleMax: 1.0, sways: true),
        PropVariant(id: 'bush_b', file: 'bush_b.glb', weight: 0.3, scaleMin: 0.8, scaleMax: 1.0, sways: true),
        PropVariant(id: 'bush_c', file: 'bush_c.glb', weight: 0.3, scaleMin: 0.8, scaleMax: 1.0, sways: true),
      ],
    ),
    // Grass: dense tufts of tall grass, reed and small flowers on nearly every tile.
    PropRule(
      name: 'grass_tufts',
      tileType: TileType.grass,
      chance: 0.95,
      minCount: 5,
      maxCount: 10,
      variants: [
        PropVariant(id: 'grass_tall', file: 'grass_tall.glb', weight: 0.4, scaleMin: 0.7, scaleMax: 1.1, sways: true),
        PropVariant(id: 'grass_dry', file: 'grass_dry.glb', weight: 0.25, scaleMin: 0.7, scaleMax: 1.1, sways: true),
        PropVariant(id: 'reed', file: 'reed.glb', weight: 0.07, scaleMin: 0.7, scaleMax: 1.0, sways: true),
        PropVariant(id: 'flowers_white', file: 'flowers_white.glb', weight: 0.14, scaleMin: 0.8, scaleMax: 1.1, sways: true),
        PropVariant(id: 'flowers_pink', file: 'flowers_pink.glb', weight: 0.14, scaleMin: 0.8, scaleMax: 1.1, sways: true),
      ],
    ),
    // Mountain without resource: 35 % of the tiles get one rock, 12 % a snow-covered spruce.
    PropRule(
      name: 'mountain_rock',
      tileType: TileType.mountain,
      chance: 0.35,
      minCount: 1,
      maxCount: 1,
      variants: [
        PropVariant(id: 'rock_a', file: 'rock_a.glb', weight: 0.3, scaleMin: 0.85, scaleMax: 1.25),
        PropVariant(id: 'rock_b', file: 'rock_b.glb', weight: 0.25, scaleMin: 0.85, scaleMax: 1.25),
        PropVariant(id: 'rock_cluster', file: 'rock_cluster.glb', weight: 0.15, scaleMin: 0.85, scaleMax: 1.15),
        PropVariant(id: 'rock_snow', file: 'rock_snow.glb', weight: 0.2, scaleMin: 0.85, scaleMax: 1.25),
        PropVariant(id: 'rock_mossy', file: 'rock_mossy.glb', weight: 0.1, scaleMin: 0.85, scaleMax: 1.25),
      ],
    ),
    PropRule(
      name: 'mountain_snow_tree',
      tileType: TileType.mountain,
      chance: 0.12,
      minCount: 1,
      maxCount: 1,
      variants: [
        PropVariant(id: 'spruce_snow', file: 'spruce_snow.glb', scaleMin: 0.8, scaleMax: 1.05, sways: true),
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
        PropVariant(id: 'rock_stone_a', file: 'rock_a.glb', weight: 0.4, scaleMin: 0.8, scaleMax: 1.2),
        PropVariant(id: 'rock_stone_b', file: 'rock_b.glb', weight: 0.35, scaleMin: 0.8, scaleMax: 1.2),
        PropVariant(id: 'rock_stone_cluster', file: 'rock_cluster.glb', weight: 0.25, scaleMin: 0.8, scaleMax: 1.1),
      ],
    ),
    PropRule(
      name: 'iron_rocks',
      tileType: TileType.mountain,
      resourceType: ResourceType.iron,
      minCount: 3,
      maxCount: 3,
      variants: [
        PropVariant(id: 'rock_iron_a', file: 'rock_a.glb', weight: 0.4, scaleMin: 0.8, scaleMax: 1.2),
        PropVariant(id: 'rock_iron_b', file: 'rock_b.glb', weight: 0.35, scaleMin: 0.8, scaleMax: 1.2),
        PropVariant(id: 'rock_iron_cluster', file: 'rock_cluster.glb', weight: 0.25, scaleMin: 0.8, scaleMax: 1.1),
      ],
    ),
  ]);
}
