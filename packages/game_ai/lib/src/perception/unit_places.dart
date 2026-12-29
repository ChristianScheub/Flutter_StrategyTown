import 'package:game_core/ai_support.dart';

/// Where a unit asked for by id was last found, to find it again.
///
/// The computer players ask for their own units one by one, after every
/// command of the list they know the game by. With stealth units about that
/// list is another one each time, so the index `GameState.unitById` keeps per
/// list was built anew over thousands of units for one question. A unit mostly
/// stands where it stood, or near it (units before it died, or went out of or
/// came into sight): it is looked for from there outwards.
class UnitPlaces {
  UnitPlaces._();

  static final Map<String, int> _last = {};

  /// How far down the first look goes.
  static const _near = 512;

  /// The unit with [id] in [units] (ids are unique in a game), or null.
  static Unit? find(List<Unit> units, String id) {
    final n = units.length;
    final noted = _last[id];
    if (noted == null) {
      // Not asked before: most often a new unit, at the end. The whole list is looked through from there for the very string
      // first, as comparing text costs a call per unit passed (thousands before a new one is reached from the front).
      for (var at = n - 1; at >= 0; at--) {
        if (identical(units[at].id, id)) {
          _last[id] = at;
          return units[at];
        }
      }
    }
    var from = noted ?? 0;
    if (from >= n) from = n - 1;
    // Nearly always it is where it was, or a little further down (units before
    // it died), and the id asked for is the very string of the unit: look there
    // first without comparing text, which costs a call per unit passed.
    for (var at = from; at >= 0 && at > from - _near; at--) {
      if (identical(units[at].id, id)) {
        _last[id] = at;
        return units[at];
      }
    }
    for (var step = 0; from - step >= 0 || from + step < n; step++) {
      var at = from - step;
      if (at >= 0 && units[at].id == id) {
        _last[id] = at;
        return units[at];
      }
      at = from + step;
      if (step > 0 && at < n && units[at].id == id) {
        _last[id] = at;
        return units[at];
      }
    }
    _last.remove(id);
    return null;
  }
}
