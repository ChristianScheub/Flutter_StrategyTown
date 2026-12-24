import '../list_changes.dart';
import 'building.dart';
import '../same_entry.dart';

/// The buildings of each owner, in the order of their list: worked out once per list (a state's lists are never changed)
/// and, where a list only replaced a few buildings of the list asked before (see [ListChanges]), put one up or lost one,
/// from that one.
///
/// A group whose buildings are the same objects as in the list asked before is **the same list object** as there, so an
/// answer that depends on one player's buildings alone can be kept per group: what others build or lose leaves it.
class BuildingsByOwner {
  BuildingsByOwner._();

  static final Expando<Map<String, List<Building>>> _byOwner = Expando();
  static List<Building>? _last;
  static Map<String, List<Building>> _lastGroups = const {};

  static const List<Building> _none = [];

  /// The buildings of [owner] in [buildings] (read only).
  static List<Building> of(List<Building> buildings, String owner) =>
      (_byOwner[buildings] ??= _fromLast(buildings))[owner] ?? _none;

  static Map<String, List<Building>> _fromLast(List<Building> buildings) {
    final groups = _patched(buildings) ?? _oneMoreOrLess(buildings) ?? _grouped(buildings);
    _last = buildings;
    return _lastGroups = groups;
  }

  /// The groups of the list asked before with the replaced buildings put in their places; null when the lists differ in
  /// more than a few replaced entries of unchanged owners.
  static Map<String, List<Building>>? _patched(List<Building> now) {
    final before = _last;
    if (before == null || before.length != now.length) return null;
    final changed = ListChanges.between(before, now);
    if (changed == null || changed.length > 64) return null;
    Map<String, List<Building>>? out;
    final copied = <String>{};
    for (final i in changed) {
      final was = before[i], is_ = now[i];
      if (sameEntry(was, is_)) continue;
      final owner = was.ownerID;
      if (is_.ownerID != owner) return null;
      out ??= Map.of(_lastGroups);
      var group = out[owner]!;
      if (copied.add(owner)) group = out[owner] = group.sublist(0);
      // By identity (buildings compare by value).
      var at = -1;
      for (var k = 0; k < group.length; k++) {
        if (!sameEntry(group[k], was)) continue;
        if (at >= 0) return null;
        at = k;
      }
      if (at < 0) return null;
      group[at] = is_;
    }
    return out ?? _lastGroups;
  }

  /// The groups of the list asked before when [now] has one building more at the end (one put up) or one taken out, every
  /// other one the same object in the same order: only that owner's group is made anew. Null otherwise.
  static Map<String, List<Building>>? _oneMoreOrLess(List<Building> now) {
    final before = _last;
    if (before == null) return null;
    final n = before.length;
    if (now.length == n + 1) {
      for (var i = 0; i < n; i++) {
        if (!sameEntry(before[i], now[i])) return null;
      }
      final added = now[n];
      final out = Map.of(_lastGroups);
      out[added.ownerID] = [...?out[added.ownerID], added];
      return out;
    }
    if (now.length != n - 1) return null;
    var gone = 0;
    while (gone < now.length && sameEntry(before[gone], now[gone])) {
      gone++;
    }
    for (var i = gone; i < now.length; i++) {
      if (!sameEntry(before[i + 1], now[i])) return null;
    }
    final removed = before[gone];
    final group = _lastGroups[removed.ownerID]!;
    var at = -1;
    for (var k = 0; k < group.length; k++) {
      if (!sameEntry(group[k], removed)) continue;
      if (at >= 0) return null;
      at = k;
    }
    if (at < 0) return null;
    final out = Map.of(_lastGroups);
    if (group.length == 1) {
      out.remove(removed.ownerID);
    } else {
      out[removed.ownerID] = group.sublist(0)..removeAt(at);
    }
    return out;
  }

  static Map<String, List<Building>> _grouped(List<Building> buildings) {
    final out = <String, List<Building>>{};
    String? owner;
    List<Building>? group;
    for (var i = 0; i < buildings.length; i++) {
      final b = buildings[i];
      // Buildings of one owner mostly stand together.
      if (!identical(b.ownerID, owner)) group = out[owner = b.ownerID] ??= [];
      group!.add(b);
    }
    // Groups that did not change stay the objects they were.
    for (final e in out.entries) {
      final old = _lastGroups[e.key];
      if (old != null && _same(old, e.value)) out[e.key] = old;
    }
    return out;
  }

  static bool _same(List<Building> a, List<Building> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!sameEntry(a[i], b[i])) return false;
    }
    return true;
  }
}
