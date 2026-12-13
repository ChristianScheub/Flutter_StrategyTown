import 'package:game_core/game_core.dart';

/// Game states for the pictures of random events, built from a real played
/// game ([base]): the human seat is [me].
const me = 'ai_player_1';

/// The round (from [from]) in which [pick] likes the forecast the player gets.
int roundWhere(GameState base, bool Function(List<EventForecast> forecast) pick, {int from = 62, int to = 600}) {
  final s = base.copyWith(eventFrequency: EventFrequency.wild);
  for (var t = from; t < to; t++) {
    if (pick(EventRules.upcoming(s.copyWith(turn: t), me))) return t;
  }
  throw StateError('no such round');
}

/// A free, walkable tile near [at] (spiralling out), not taken by a unit or building.
Position freeNear(GameState s, Position at, {int skip = 0, int minDistance = 1}) {
  var seen = 0;
  for (var d = minDistance; d < 20; d++) {
    for (var dx = -d; dx <= d; dx++) {
      for (final dy in {d - dx.abs(), -(d - dx.abs())}) {
        final p = Position(x: at.x + dx, y: at.y + dy);
        if (!s.map.getTile(p).isWalkable || s.map.getTile(p).hasBuilding) continue;
        if (s.units.any((u) => u.position == p) || s.buildings.any((b) => b.position == p)) continue;
        if (seen++ >= skip) return p;
      }
    }
  }
  throw StateError('no free tile');
}

Unit unitOf(UnitType type, Position p, {String owner = me}) => UnitFactory.createUnit(type, p, ownerID: owner);

/// [s] with [units] added.
GameState withUnits(GameState s, List<Unit> units) => s.copyWith(units: [...s.units, ...units]);

/// [s] with a library and a market of the player in its capital's land
/// (the buildings the remedies need), if it has none.
GameState withBuildings(GameState s, Position near, List<BuildingType> types) {
  var out = s;
  var i = 0;
  for (final t in types) {
    if (out.buildings.any((b) => b.ownerID == me && b.type == t)) continue;
    final p = freeNear(out, near, skip: 3 + i++, minDistance: 2);
    out = out.copyWith(buildings: [...out.buildings, Building.create(t, p, ownerID: me)]);
  }
  return out;
}
