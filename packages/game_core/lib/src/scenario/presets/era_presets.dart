import '../../models/research/technology.dart';

/// What a faction knows when it starts in an era: a central table, so that "start in era III" means the same everywhere.
///
/// All technologies of the lower eras (the unlock test counts every technology of the previous era, the ones that are not
/// built yet too: the same denominator) and a part of the start era, in the order of the tree, closed under `requires`, with
/// the key technology of the era first. The part stays below the share that opens the next era, so the faction stands in its
/// era and not in the next (`EraRules.eraOf` of a preset is its era).
abstract final class EraPresets {
  /// The ids of the technologies known by a faction that starts in [era] (1: none).
  static Set<String> techsFor(int era, {TechTree tree = TechTree.standard}) {
    if (era <= 1) return const {};
    final known = <String>{
      for (final t in tree.technologies)
        if (t.era < era) t.id,
    };
    final inEra = [for (final t in tree.technologies) if (t.era == era) t];
    // One short of the share that opens the next era, the key technology counted.
    final room = (inEra.length * TechTree.eraProgress).ceil() - 1;
    final ofEra = <String>{};

    /// Adds [id] and what it requires if all of it fits; false (nothing added) when it does not.
    bool add(String id) {
      final needed = <String>{};
      void walk(String t) {
        if (known.contains(t) || ofEra.contains(t) || !needed.add(t)) return;
        for (final r in tree.byId(t)?.requires ?? const <String>[]) {
          walk(r);
        }
      }

      walk(id);
      final newInEra = [for (final t in needed) if (tree.byId(t)?.era == era) t];
      if (ofEra.length + newInEra.length > room) return false;
      // (a requirement of a later era cannot be satisfied by a start in this one)
      if (needed.any((t) => (tree.byId(t)?.era ?? 0) > era)) return false;
      known.addAll(needed.where((t) => (tree.byId(t)?.era ?? 0) < era));
      ofEra.addAll(newInEra);
      return true;
    }

    final key = TechTree.eraKeys[era];
    if (key != null) add(key);
    for (final t in inEra) {
      add(t.id);
    }
    return {...known, ...ofEra};
  }
}
