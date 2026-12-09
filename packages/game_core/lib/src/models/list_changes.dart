/// Which entries a list replaced in the list it was copied from.
///
/// A state's lists are never changed: a move or a hit copies the unit list
/// and replaces one entry. Views that keep an answer for the last list then
/// compare the new list with it entry by entry to see what changed. When the
/// rule that made the copy notes the entries it replaced, those comparisons
/// only look at these entries instead of the whole list.
class ListChanges {
  ListChanges._();

  /// Per copied list: the list it was copied from (held weakly) and the
  /// indices it replaced.
  static final Expando<(WeakReference<List<Object?>>, List<int>)> _madeFrom = Expando();

  /// Notes that [copy] is [from] with only the entries at [indices] replaced
  /// (same length, every other entry the same object).
  static void replaced(List<Object?> copy, List<Object?> from, List<int> indices) {
    if (copy.length != from.length) return;
    _madeFrom[copy] = (WeakReference(from), indices);
  }

  /// The indices, in ascending order, at which [now] may hold another entry
  /// than [before]: every other index holds the same object in both. Null
  /// when this is not known (then every index has to be compared).
  static List<int>? between(List<Object?> before, List<Object?> now) {
    if (identical(before, now)) return const [];
    if (before.length != now.length) return null;
    var list = now;
    List<int>? one;
    Set<int>? more;
    for (var steps = 0; steps < 16; steps++) {
      final step = _madeFrom[list];
      if (step == null) return null;
      final from = step.$1.target;
      if (from == null) return null;
      if (one == null) {
        one = step.$2;
      } else {
        (more ??= {...one}).addAll(step.$2);
      }
      if (identical(from, before)) {
        if (more == null) return one;
        return more.toList()..sort();
      }
      list = from;
    }
    return null;
  }
}
