// Small worlds and helpers of the tests (`stealth_rules_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

/// The detection rules of the arsenal concept (6.2.2, stage 2, PR 2.1): range minus signature with a minimum of 1, adjacency, the sharing of
/// a side, the technology bonus, the building detectors, the exposure window, the fast path and the one-slot-per-side cache of 11.4 (2).
/// The filtered perception (`Perception.of`, the tracker) is PR 2.2 and has its own tests.
const me = 'me', foe = 'foe', friend = 'friend';

Position pos(int x, int y) => Position(x: x, y: y);

Unit make(UnitType t, int x, int y, String owner) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

/// A state of three players: [me] and [friend] allied (when [allied]), [foe] at peace with both, with the given units, buildings and research.
GameState world({
  List<Unit> units = const [],
  List<Building> buildings = const [],
  Map<String, Set<String>> done = const {},
  bool allied = false,
  int turn = 5,
}) {
  var s = GameState.empty().copyWith(
    turn: turn,
    units: units,
    buildings: buildings,
    research: {for (final e in done.entries) e.key: PlayerResearch(completed: e.value)},
  );
  if (allied) s = s.copyWith(diplomacy: s.diplomacy.withRelation(me, friend, const Relation(DiplomaticStatus.alliance, since: 0)));
  return s;
}
