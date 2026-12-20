import 'dart:typed_data';

/// A table from ids (strings) to numbers of 0 or more, with open addressing:
/// made for tables that are filled in one go and then read. A map of the
/// same kind cost several times as much to fill (an entry object, a growing
/// index, and a rehash on the way).
final class IdTable {
  IdTable(int expected) : this._(_capacityFor(expected));

  IdTable._(int capacity)
      : _keys = List<String?>.filled(capacity, null),
        _values = Int32List(capacity),
        _mask = capacity - 1;

  static int _capacityFor(int expected) {
    var cap = 8;
    while (cap < expected * 2) {
      cap *= 2;
    }
    return cap;
  }

  final List<String?> _keys;
  final Int32List _values;
  final int _mask;

  /// How many different ids are in the table.
  int length = 0;

  /// Puts [value] for [id] (instead of an earlier one of the same id). The
  /// table holds up to the number it was made for.
  void put(String id, int value) {
    final keys = _keys, mask = _mask;
    var i = id.hashCode & mask;
    while (true) {
      final k = keys[i];
      if (k == null) {
        keys[i] = id;
        _values[i] = value;
        length++;
        return;
      }
      if (identical(k, id) || k == id) {
        _values[i] = value;
        return;
      }
      i = (i + 1) & mask;
    }
  }

  /// The number for [id], or -1.
  int get(String id) {
    final keys = _keys, mask = _mask;
    var i = id.hashCode & mask;
    while (true) {
      final k = keys[i];
      if (k == null) return -1;
      if (identical(k, id) || k == id) return _values[i];
      i = (i + 1) & mask;
    }
  }

  bool containsKey(String id) => get(id) >= 0;
}
