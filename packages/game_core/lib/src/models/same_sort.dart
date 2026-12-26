import 'dart:collection';

/// Whether this is compiled to JavaScript (only there is a whole number identical to a fraction).
const bool _javaScript = identical(0, 0.0);

/// The same order of entries that compare as equal on the web as on Android and iOS.
///
/// The native build sorts with Dart's own sort, which keeps equal entries in their order only up to 32 of them; the web
/// build hands a list to the browser's sort, which always keeps it. Every sort by a comparison in the game goes through
/// [sortSame], so that the computer players and the rules choose the same everywhere.
extension SameSort<E> on List<E> {
  void sortSame(int Function(E a, E b) compare) {
    if (_javaScript && length > 32) {
      // A list that is not a JavaScript array is sorted by Dart's own sort.
      _Plain<E>(this).sort(compare);
    } else {
      sort(compare);
    }
  }
}

class _Plain<E> extends ListBase<E> {
  _Plain(this._list);

  final List<E> _list;

  @override
  int get length => _list.length;

  @override
  set length(int value) => _list.length = value;

  @override
  E operator [](int index) => _list[index];

  @override
  void operator []=(int index, E value) => _list[index] = value;
}
