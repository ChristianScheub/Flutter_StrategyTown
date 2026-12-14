/// Calls a simulated game that is over in all but name, so that it does not
/// have to be played to the last city.
///
/// A side (a player with its allies) is called the winner when it has held at
/// least [share] of all cities **and** of all army strength without a break for
/// [hold] rounds, not before round [from]. Deliberately strict: a side on an
/// island or behind walls can hold out for a very long time and still turn a
/// game.
class EarlyCall {
  final double share;
  final int hold;
  final int from;

  /// A side needs at least this many cities to be called.
  final int minCities;

  List<int> _leader = const [];
  int _since = 0;

  EarlyCall({this.share = 0.8, this.hold = 150, this.from = 400, this.minCities = 6});

  /// One look at the game in round [turn]: [cities] and [army] per seat, and
  /// for every seat the seats that win together with it ([sides], the seat
  /// itself included; an empty list for a player who is out). Looks should be
  /// close together (every few rounds). Returns the seats of the winning side
  /// once it has led long enough, else null.
  List<int>? look(int turn, List<int> cities, List<double> army, List<List<int>> sides) {
    final allCities = cities.fold(0, (a, b) => a + b);
    final allArmy = army.fold(0.0, (a, b) => a + b);
    var leader = const <int>[];
    if (allCities > 0 && allArmy > 0) {
      for (final side in sides) {
        if (side.isEmpty) continue;
        final c = side.fold(0, (a, i) => a + cities[i]);
        final s = side.fold(0.0, (a, i) => a + army[i]);
        if (c >= minCities && c >= share * allCities && s >= share * allArmy) {
          leader = [...side]..sort();
          break;
        }
      }
    }
    if (leader.join(',') != _leader.join(',')) {
      _leader = leader;
      _since = turn;
    }
    // Rounds before [from] do not count towards [hold] at all.
    final start = _since < from - hold ? from - hold : _since;
    return _leader.isNotEmpty && turn >= from && turn - start >= hold ? _leader : null;
  }
}
