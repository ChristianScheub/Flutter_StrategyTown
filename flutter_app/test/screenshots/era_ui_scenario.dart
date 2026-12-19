import 'package:game_core/game_core.dart';

import 'scenario.dart';

/// The game of the era screens: the deep-diplomacy game of the screenshots
/// (seed 5, the player's seat "You" and three computer players, 100 rounds),
/// with the research of every seat set by hand so that every screen has
/// something to show: the player stands in the Gunpowder Age (III) without
/// having crossed its gate, Rival 3 (an ally) is level with it and ahead in
/// technologies, Rival 1 (a pact) is one era behind, Rival 2 (peace) is far
/// behind.
class EraScenario {
  static const me = 'ai_player_1';
  static const rival1 = 'ai_player_2';
  static const rival2 = 'ai_player_3';
  static const rival3 = 'ai_player_4';

  static List<String> _ids(int era) => [
        for (final t in TechTree.standard.technologies)
          if (t.era == era && t.implemented) t.id,
      ];

  static GameState _set(GameState s, String id, Iterable<String> ids) {
    final r = s.researchOf(id);
    return s.copyWith(research: {...s.research, id: r.copyWith(completed: ids.toSet(), active: const {})});
  }

  /// [base] with the research of the four seats set (and the player human).
  static GameState of(GameState base) {
    final one = _ids(1), two = _ids(2), three = _ids(3);
    // Without the key technology of the third era (engineering): the gate to IV stays shut.
    final threeNoKey = three.where((t) => t != 'engineering').toList();
    var s = withHuman(base, me);
    s = _set(s, me, [...one, ...two, ...threeNoKey.take(5)]);
    s = _set(s, rival3, [...one, ...two, 'engineering', ...threeNoKey.take(6)]);
    s = _set(s, rival1, [...one, ...two.take(5)]);
    s = _set(s, rival2, one.take(4));
    return _withLibraries(s);
  }

  /// Every seat needs a library: without one the end of a round makes a seat
  /// forget everything it has researched.
  static GameState _withLibraries(GameState s) {
    final added = <Building>[];
    for (final id in [me, rival1, rival2, rival3]) {
      if (s.buildings.any((b) => b.ownerID == id && b.type == BuildingType.library)) continue;
      final home = s.buildings.firstWhere((b) => b.ownerID == id && b.type == BuildingType.cityCenter);
      Position? spot;
      for (var d = 2; d <= 8 && spot == null; d++) {
        for (final (dx, dy) in [(d, 0), (0, d), (-d, 0), (0, -d), (d, d), (-d, -d)]) {
          final p = Position(x: home.position.x + dx, y: home.position.y + dy);
          final taken = s.buildings.any((b) => b.position == p) || added.any((b) => b.position == p);
          if (!taken && s.map.getTile(p).isWalkable) {
            spot = p;
            break;
          }
        }
      }
      if (spot != null) added.add(Building.create(BuildingType.library, spot, ownerID: id));
    }
    return added.isEmpty ? s : s.copyWith(buildings: [...s.buildings, ...added]);
  }

  /// [s] with the player one technology short of the gate to era IV: seven
  /// technologies of era III but not its key technology. Add [engineering] to
  /// cross the gate.
  static GameState beforeGate(GameState s) {
    final three = _ids(3).where((t) => t != 'engineering').toList();
    return _set(s, me, [..._ids(1), ..._ids(2), ...three.take(7)]);
  }

  /// The research of the player with the key technology of era III added.
  static GameState crossGate(GameState s) =>
      _set(s, me, {...s.researchOf(me).completed, 'engineering'});

  /// [s] with [id] being researched by the player at the first university,
  /// finishing after [left] rounds.
  static GameState researching(GameState s, String id, int left) {
    final uni = s.buildings.firstWhere((b) => b.ownerID == me && b.type == BuildingType.university);
    final r = s.researchOf(me);
    return s.copyWith(research: {
      ...s.research,
      me: r.copyWith(active: {uni.id: ActiveResearch(id, left)})
    });
  }

  /// Technologies that every seat of this scenario can be told apart by.
  static List<String> era(int n) => _ids(n);
}
