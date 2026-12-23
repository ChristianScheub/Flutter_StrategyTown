import 'dart:typed_data';

import '../buildings/building.dart';
import '../list_changes.dart';
import '../units/unit.dart';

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

  static _Counts _counted(List<Object?> list, _Counts? last, int types, String Function(Object?) owner,
      int Function(Object?) type) {
    if (last != null && last.list.length == list.length) {
      final before = last.list;
      final hint = ListChanges.between(before, list);
      if (hint != null && hint.length <= 32) {
        // Counts are never changed once made: the rows no entry moved in or out
        // of are shared with [last] (most changes, a move or a hit, keep all).
        Map<String, Int32List>? changed;
        void add(String owner, int type, int n) {
          final next = changed ??= {...last.byOwner};
          var row = next[owner];
          if (row == null) {
            row = next[owner] = Int32List(types);
          } else if (identical(row, last.byOwner[owner])) {
            row = next[owner] = Int32List.fromList(row);
          }
          row[type] += n;
        }

        for (final i in hint) {
          final a = before[i], b = list[i];
          if (identical(a, b)) continue;
          final ownerA = owner(a), ownerB = owner(b);
          final typeA = type(a), typeB = type(b);
          if (ownerA == ownerB && typeA == typeB) continue;
          add(ownerA, typeA, -1);
          add(ownerB, typeB, 1);
        }
        return _Counts(list, types, changed ?? last.byOwner);
      }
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
}

final class _Counts {
  final List<Object?> list;
  final int types;
  final Map<String, Int32List> byOwner;
  _Counts(this.list, this.types, this.byOwner);

  int of(String owner, int type) => byOwner[owner]?[type] ?? 0;
}
