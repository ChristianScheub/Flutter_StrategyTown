import '../resource/resource.dart';

/// What an output bonus applies to.
enum YieldKind { food, wood, minerals }

/// One thing that can be researched.
class Technology {
  final String id;
  final String name;
  final String description;

  /// Rounds a university needs for it.
  final int turns;

  /// Resources paid when the research starts.
  final Map<ResourceType, int> cost;

  /// Technologies that must be researched first.
  final List<String> requires;

  // ---- effects ---------------------------------------------------------------

  /// Extra output of all farms (food), lumber camps (wood) or mines (minerals),
  /// e.g. 0.10 for +10%.
  final Map<YieldKind, double> yieldBonus;

  /// Rounds every research of the player becomes shorter (at least 2 remain).
  final int researchTurnsSaved;

  /// Share of maximum health units recover per round (null: no change).
  final double? healFraction;

  const Technology({
    required this.id,
    required this.name,
    required this.description,
    required this.turns,
    this.cost = const {},
    this.requires = const [],
    this.yieldBonus = const {},
    this.researchTurnsSaved = 0,
    this.healFraction,
  });
}

/// The research tree.
class TechTree {
  final List<Technology> technologies;
  const TechTree(this.technologies);

  /// Era I so far: the economy branch, writing and medicine. The rest of the
  /// proposal (docs/tech-tree-proposal.md) follows step by step.
  static const TechTree standard = TechTree([
    Technology(
      id: 'tools',
      name: 'Tools',
      description: '+10% output of all farms, lumber camps and mines.',
      turns: 3,
      cost: {ResourceType.wood: 60, ResourceType.stone: 20},
      yieldBonus: {YieldKind.food: 0.10, YieldKind.wood: 0.10, YieldKind.minerals: 0.10},
    ),
    Technology(
      id: 'sawmilling',
      name: 'Sawmilling',
      description: 'Unlocks the sawmill: +15% wood from all lumber camps per sawmill (max 3).',
      turns: 4,
      cost: {ResourceType.wood: 80, ResourceType.stone: 40},
      requires: ['tools'],
    ),
    Technology(
      id: 'milling',
      name: 'Milling',
      description: 'Unlocks the mill: +15% food from all farms per mill (max 3).',
      turns: 4,
      cost: {ResourceType.wood: 80, ResourceType.stone: 40},
      requires: ['tools'],
    ),
    Technology(
      id: 'quarrying',
      name: 'Quarrying',
      description: "Unlocks the mason's lodge: +15% stone and iron from all mines per lodge (max 3).",
      turns: 4,
      cost: {ResourceType.wood: 80, ResourceType.stone: 40},
      requires: ['tools'],
    ),
    Technology(
      id: 'writing',
      name: 'Writing',
      description: 'Every research takes one round less (at least 2).',
      turns: 3,
      cost: {ResourceType.wood: 60, ResourceType.stone: 30},
      researchTurnsSaved: 1,
    ),
    Technology(
      id: 'medicine',
      name: 'Medicine',
      description: 'Wounded units recover 30% of their health per round instead of 20%.',
      turns: 4,
      cost: {ResourceType.wood: 60, ResourceType.stone: 40, ResourceType.iron: 20},
      requires: ['writing'],
      healFraction: 0.3,
    ),
  ]);

  Technology? byId(String id) {
    for (final t in technologies) {
      if (t.id == id) return t;
    }
    return null;
  }
}
