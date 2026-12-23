/// Finds the items of a new list again in the list before it, by identity: a state of the game has thousands of buildings and a
/// round changes few of them, so most stand where they stood. No hashing while the lists run alongside: an item that is new (a
/// wall that was hit is a new object) costs a short look ahead, and a table is made only when many in a row are not where they
/// were expected.
class ListMatch<T extends Object> {
  ListMatch(this.before);

  final List<T> before;
  int _next = 0, _missed = 0;
  Map<T, int>? _places;

  /// How far ahead of the last match an item is looked for (that many may have gone in a row), and how many in a row may be
  /// missed before the table is made.
  static const near = 8;

  /// The place of [item] itself in [before], or -1. Ask for the items of the new list in their order.
  int find(T item) {
    for (var i = _next; i < before.length && i < _next + near; i++) {
      if (identical(before[i], item)) return _found(i);
    }
    var places = _places;
    if (places == null) {
      if (++_missed <= near) return -1;
      places = _places = Map<T, int>.identity();
      for (var i = 0; i < before.length; i++) {
        places[before[i]] = i;
      }
    }
    final at = places[item];
    return at == null ? -1 : _found(at);
  }

  int _found(int at) {
    _next = at + 1;
    _missed = 0;
    return at;
  }
}
