import 'package:game_core/game_core.dart';

/// Puts a mission into the age of its chapter: every side knows what a start in that era knows, on top of what its file
/// gives it, and has a library to keep it in.

/// What a side of [age] knows that also knows [own]: [own] and, of every earlier era, as many technologies as open the
/// next one, its key first. Those that change no fight are taken before the others, so that a mission plays as its file
/// balances it.
Set<String> knowledgeOf(int age, Set<String> own, {TechTree tree = TechTree.standard}) {
  final known = {...own};
  // How much a technology changes a fight: the units it strengthens (and longer towers), before the units it opens.
  int weight(Technology t) =>
      10 * (t.attackBonus.length + t.defenceBonus.length + t.healthBonus.length + t.towerRange) + t.unlocksUnits.length;

  void learn(String id) {
    final t = tree.byId(id)!;
    t.requires.forEach(learn);
    known.add(id);
  }

  for (var era = 1; era < age; era++) {
    final all = [for (final t in tree.technologies) if (t.era == era) t];
    final enough = (all.length * TechTree.eraProgress).ceil();
    final key = TechTree.eraKeys[era];
    if (key != null) learn(key);
    // What changes a fight least first.
    for (final t in [...all]..sort((a, b) => weight(a) - weight(b))) {
      if (all.where((t) => known.contains(t.id)).length >= enough) break;
      learn(t.id);
    }
  }
  // Nothing is known without what it builds on.
  own.forEach(learn);
  return known;
}

/// What a mission of [age] closes whose sides know [own]: every later era, and the units that only the technologies
/// added to fill the earlier ones would open.
Locks ageLocks(int age, Set<String> own, {TechTree tree = TechTree.standard}) {
  final added = knowledgeOf(age, own).difference(own);
  final opened = {for (final id in own) ...tree.byId(id)!.unlocksUnits};
  return Locks(
    techs: {for (final t in tree.technologies) if (t.era > age) t.id},
    units: {for (final id in added) ...tree.byId(id)!.unlocksUnits}.difference(opened),
  );
}

/// [sides] in [age] on the map [rows]. A side without a library gets one in the corner nearest to its pieces.
List<Side> inAge(int age, List<String> rows, List<Side> sides) {
  if (age <= 1) return sides;
  final taken = {for (final side in sides) for (final p in side.pieces) (p.x, p.y)};
  final width = rows.first.length, height = rows.length;
  (int, int) place(List<Piece> pieces) {
    final cx = pieces.isEmpty ? 0 : pieces.map((p) => p.x).reduce((a, b) => a + b) ~/ pieces.length;
    final cy = pieces.isEmpty ? 0 : pieces.map((p) => p.y).reduce((a, b) => a + b) ~/ pieces.length;
    final right = cx > width ~/ 2, bottom = cy > height ~/ 2;
    for (var d = 0; d < width + height; d++) {
      for (var i = 0; i <= d; i++) {
        final x = right ? width - 2 - i : 1 + i, y = bottom ? height - 2 - (d - i) : 1 + d - i;
        if (x < 1 || y < 1 || x >= width - 1 || y >= height - 1) continue;
        if (rows[y][x] != '.' || taken.contains((x, y))) continue;
        taken.add((x, y));
        return (x, y);
      }
    }
    throw StateError('no room for a library');
  }

  return [
    for (final side in sides)
      Side(
        side.seat,
        [
          ...side.pieces,
          if (!side.pieces.any((p) => p.building == BuildingType.library))
            () {
              final (x, y) = place(side.pieces);
              return Piece.building(BuildingType.library, x, y);
            }(),
        ],
        role: side.role,
        brief: side.brief,
        techs: knowledgeOf(age, side.techs),
        stock: side.stock,
      ),
  ];
}
