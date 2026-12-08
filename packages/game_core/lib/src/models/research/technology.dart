import '../resource/resource.dart';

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

  const Technology({
    required this.id,
    required this.name,
    required this.description,
    required this.turns,
    this.cost = const {},
    this.requires = const [],
  });
}

/// The research tree. It is empty for now: the mechanics (library,
/// universities, queue, progress, loss of knowledge) come first, the
/// technologies follow.
class TechTree {
  final List<Technology> technologies;
  const TechTree(this.technologies);

  static const TechTree standard = TechTree([]);

  Technology? byId(String id) {
    for (final t in technologies) {
      if (t.id == id) return t;
    }
    return null;
  }
}
