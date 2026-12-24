import 'package:equatable/equatable.dart';

import 'dart:typed_data';

import '../buildings/building.dart';
import '../list_changes.dart';
import '../units/unit.dart';
import '../same_entry.dart';

/// How many buildings (or units) of each type every owner has in a list:
/// counted once per list (a state's lists are never changed). A list that
/// replaces a few entries of the last one counted takes its counts with those
/// entries swapped (whole numbers, the same as counting again).
class TypeCounts {
  TypeCounts._();

  /// The number of [owner]'s buildings of [type] in [buildings].
  static int buildings(List<Building> buildings, String owner, BuildingType type) =>
      _buildingCounts(buildings).of(owner, type.index);

  /// The number of [owner]'s units of [type] in [units].
  static int units(List<Unit> units, String owner, UnitType type) =>
      _unitCounts(units).of(owner, type.index);

  /// The number of [owner]'s units of every type in [units], by the index of the type (read only), or null when it has none.
  static Int32List? unitsOf(List<Unit> units, String owner) => _unitCounts(units).byOwner[owner];

  static final Expando<_Counts> _byBuildings = Expando();
  static final Expando<_Counts> _byUnits = Expando();
  static _Counts? _lastBuildings, _lastUnits;

  // The list asked last is checked before the expandos.
  static List<Building>? _askedBuildings;
  static List<Unit>? _askedUnits;
  static _Counts? _askedBuildingCounts, _askedUnitCounts;

  static _Counts _buildingCounts(List<Building> list) {
    if (identical(list, _askedBuildings)) return _askedBuildingCounts!;
    _askedBuildings = list;
    return _askedBuildingCounts = _buildingCounts0(list);
  }

  static _Counts _unitCounts(List<Unit> list) {
    if (identical(list, _askedUnits)) return _askedUnitCounts!;
    _askedUnits = list;
    return _askedUnitCounts = _unitCounts0(list);
  }

  static _Counts _buildingCounts0(List<Building> list) {
    final known = _byBuildings[list];
    if (known != null) return known;
    final counts = _counted(list, _lastBuildings, BuildingType.values.length,
        (Object? e) => (e as Building).ownerID, (Object? e) => (e as Building).type.index);
    _byBuildings[list] = counts;
    return _lastBuildings = counts;
  }

  static _Counts _unitCounts0(List<Unit> list) {
    final known = _byUnits[list];
    if (known != null) return known;
    final counts = _counted(list, _lastUnits, UnitType.values.length,
        (Object? e) => (e as Unit).ownerID, (Object? e) => (e as Unit).type.index);
    _byUnits[list] = counts;
    return _lastUnits = counts;
  }

  static _Counts _counted(List<Equatable> list, _Counts? last, int types, String Function(Object?) owner,
      int Function(Object?) type) {
    if (last != null) {
      final followed = _followed(list, last, types, owner, type);
      if (followed != null) return followed;
    }
    final counts = _Counts(list, types, {});
    String? lastOwner;
    Int32List? row;
    for (var i = 0; i < list.length; i++) {
      final e = list[i];
      final o = owner(e);
      if (!identical(o, lastOwner)) {
        lastOwner = o;
        row = counts.byOwner[o] ??= Int32List(types);
      }
      row![type(e)]++;
    }
    return counts;
  }

  /// The counts of [list] worked out from those of [last]: when it replaces
  /// entries of that list, or has one more at its end, or one taken out (a
  /// unit trained or fallen, a building put up); null when it differs
  /// otherwise. Counts are never changed once made: the rows no entry moved in
  /// or out of are shared with [last] (most changes, a move or a hit, keep all).
  static _Counts? _followed(List<Equatable> list, _Counts last, int types, String Function(Object?) owner,
      int Function(Object?) type) {
    final before = last.list;
    final n = before.length, length = list.length;
    if (length < n - 1 || length > n + 1) return null;
    Map<String, Int32List>? changed;
    void add(String owner, int type, int by) {
      final next = changed ??= {...last.byOwner};
      var row = next[owner];
      if (row == null) {
        row = next[owner] = Int32List(types);
      } else if (identical(row, last.byOwner[owner])) {
        row = next[owner] = Int32List.fromList(row);
      }
      row[type] += by;
    }

    if (length == n) {
      final hint = ListChanges.between(before, list);
      var replaced = 0;
      for (var k = 0, count = hint?.length ?? n; k < count; k++) {
        final i = hint == null ? k : hint[k];
        final a = before[i], b = list[i];
        if (sameEntry(a, b)) continue;
        // A list made another way: counted afresh.
        if (++replaced > 64) return null;
        final ownerA = owner(a), ownerB = owner(b);
        final typeA = type(a), typeB = type(b);
        if (ownerA == ownerB && typeA == typeB) continue;
        add(ownerA, typeA, -1);
        add(ownerB, typeB, 1);
      }
    } else if (length == n + 1) {
      for (var i = 0; i < n; i++) {
        if (!sameEntry(before[i], list[i])) return null;
      }
      final added = list[n];
      add(owner(added), type(added), 1);
    } else {
      var gone = 0;
      while (gone < length && sameEntry(before[gone], list[gone])) {
        gone++;
      }
      for (var i = gone; i < length; i++) {
        if (!sameEntry(before[i + 1], list[i])) return null;
      }
      add(owner(before[gone]), type(before[gone]), -1);
    }
    return _Counts(list, types, changed ?? last.byOwner);
  }
}

final class _Counts {
  final List<Equatable> list;
  final int types;
  final Map<String, Int32List> byOwner;
  _Counts(this.list, this.types, this.byOwner);

  int of(String owner, int type) => byOwner[owner]?[type] ?? 0;
}
