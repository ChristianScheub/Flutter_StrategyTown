import 'dart:typed_data';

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

  /// Notes that [copy], a list that is noted as a copy of another (see
  /// [replaced]), has also had the entries at [more] replaced (in place, by the
  /// rule that made the copy, before anyone else has seen it). A list that is
  /// not noted stays so: a comparison then looks at every entry.
  static void replacedMore(List<Object?> copy, List<int> more) {
    final i = _slot(copy);
    if (!identical(_copies[i]?.target, copy)) return;
    final all = <int>{..._indices[i]!, ...more}.toList()..sort();
    _indices[i] = all;
  }

  /// The indices, in ascending order, at which [now] may hold another entry
  /// than [before]: every other index holds the same object in both. Null
  /// when this is not known (then every index has to be compared).
  static List<int>? between(List<Object?> before, List<Object?> now) {
    if (identical(before, now)) return const [];
    if (before.length != now.length) return null;
    var list = now;
    final chain = _chain;
    var steps = 0;
    var total = 0;
    while (true) {
      if (steps == 16) return null;
      final i = _slot(list);
      if (!identical(_copies[i]?.target, list)) return null;
      final from = _froms[i]!.target;
      if (from == null) return null;
      final indices = _indices[i]!;
      chain[steps++] = indices;
      total += indices.length;
      if (identical(from, before)) break;
      list = from;
    }
    if (steps == 1) return chain[0];
    // Every index of any step once, ascending: put into one array in place
    // (a few indices) or through a set (many).
    if (total > 64) {
      final all = <int>{};
      for (var k = 0; k < steps; k++) {
        all.addAll(chain[k]);
      }
      return all.toList()..sort();
    }
    final buf = _merge;
    var n = 0;
    for (var k = 0; k < steps; k++) {
      final indices = chain[k];
      for (var m = 0; m < indices.length; m++) {
        final x = indices[m];
        var j = n;
        while (j > 0 && buf[j - 1] > x) {
          j--;
        }
        if (j > 0 && buf[j - 1] == x) continue;
        for (var q = n; q > j; q--) {
          buf[q] = buf[q - 1];
        }
        buf[j] = x;
        n++;
      }
    }
    return buf.sublist(0, n);
  }

  static final List<List<int>> _chain = List.filled(16, const <int>[]);
  static final Int32List _merge = Int32List(80);
}
