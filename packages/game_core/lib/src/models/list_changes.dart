/// Which entries a list replaced in the list it was copied from.
///
/// A state's lists are never changed: a move or a hit copies the unit list
/// and replaces one entry. Views that keep an answer for the last list then
/// compare the new list with it entry by entry to see what changed. When the
/// rule that made the copy notes the entries it replaced, those comparisons
/// only look at these entries instead of the whole list.
class ListChanges {
  ListChanges._();

  /// Per copied list: the copy and the list it was copied from (both held
  /// weakly) and the indices it replaced, in a slot picked by the copy's
  /// identity. A later copy in the same slot pushes the note out: a lost note
  /// only means that a comparison looks at every entry. (An [Expando] made
  /// every note cost more than the comparisons it saves.)
  static const _slots = 2048;
  static final List<WeakReference<List<Object?>>?> _copies = List.filled(_slots, null);
  static final List<WeakReference<List<Object?>>?> _froms = List.filled(_slots, null);
  static final List<List<int>?> _indices = List.filled(_slots, null);

  static int _slot(List<Object?> list) => identityHashCode(list) % _slots;

  /// Notes that [copy] is [from] with only the entries at [indices] replaced
  /// (same length, every other entry the same object).
  static void replaced(List<Object?> copy, List<Object?> from, List<int> indices) {
    if (copy.length != from.length) return;
    final i = _slot(copy);
    _copies[i] = WeakReference(copy);
    _froms[i] = WeakReference(from);
    _indices[i] = indices;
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
      final i = _slot(list);
      if (!identical(_copies[i]?.target, list)) return null;
      final from = _froms[i]!.target;
      if (from == null) return null;
      final indices = _indices[i]!;
      if (one == null) {
        one = indices;
      } else {
        (more ??= {...one}).addAll(indices);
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
