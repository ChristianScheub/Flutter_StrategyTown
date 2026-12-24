import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/list_changes.dart';
import '../models/units/unit.dart';

/// What happened to a building or a unit between two states.
enum ChangeKind { gone, captured, damaged, starved }

sealed class GameChange {
  const GameChange(this.kind);
  final ChangeKind kind;
}

final class BuildingChange extends GameChange {
  const BuildingChange(super.kind, this.before, [this.after]);
  final Building before;
  final Building? after;
}

final class UnitChange extends GameChange {
  const UnitChange(super.kind, this.before, [this.after]);
  final Unit before;
  final Unit? after;
}

/// The one comparison of two states, for the event log and for the objectives of a mission.
abstract final class GameChanges {
  /// Buildings that changed owner, lost health or disappeared, then units that lost health or disappeared.
  /// [starved] holds the ids of units that deserted for want of food.
  static List<GameChange> between(GameState before, GameState after, {Set<String>? starved}) {
    final out = <GameChange>[];
    // The same list (most commands leave the buildings or the units alone)
    // has nothing to tell.
    final buildingsChanged = !identical(before.buildings, after.buildings);
    final unitsChanged = !identical(before.units, after.units);
    // Most commands change one or two entries, or add one at the end: where the
    // entries of [before] stand at the same places (by id), each is compared
    // with its counterpart only (same lines as the look-up by id, without
    // building maps). One entry gone from between them: compared by place too.
    final sameBuildings = !buildingsChanged || _keepsPlaces(before.buildings, after.buildings, (b) => b.id);
    final goneBuilding =
        sameBuildings || !buildingsChanged ? -1 : _goneAt(before.buildings, after.buildings, (b) => b.id);
    final afterBuildings = sameBuildings || goneBuilding >= 0
        ? const <String, Building>{}
        : {for (final b in after.buildings) b.id: b};
    for (var i = 0; buildingsChanged && i < before.buildings.length; i++) {
      final b = before.buildings[i];
      if (sameBuildings && identical(b, after.buildings[i])) continue;
      final now = sameBuildings
          ? after.buildings[i]
          : goneBuilding >= 0
              ? (i == goneBuilding ? null : after.buildings[i < goneBuilding ? i : i - 1])
              : afterBuildings[b.id];
      if (now == null) {
        out.add(BuildingChange(ChangeKind.gone, b));
      } else if (now.ownerID != b.ownerID) {
        out.add(BuildingChange(ChangeKind.captured, b, now));
      } else if (now.currentHealth < b.currentHealth) {
        out.add(BuildingChange(ChangeKind.damaged, b, now));
      }
    }
    // Where the units were copied with a few entries replaced, only those
    // can tell anything (the others are the same objects).
    final known = unitsChanged ? ListChanges.between(before.units, after.units) : null;
    if (known != null && known.every((i) => before.units[i].id == after.units[i].id)) {
      for (final i in known) {
        final u = before.units[i], now = after.units[i];
        if (identical(u, now)) continue;
        if (now.currentHealth < u.currentHealth) {
          out.add(UnitChange(ChangeKind.damaged, u, now));
        }
      }
      return out;
    }
    final sameUnits = !unitsChanged || _keepsPlaces(before.units, after.units, (u) => u.id);
    // One unit gone (fallen) and the others in the same order: each entry is
    // compared with its counterpart by place as well.
    final gone = sameUnits || !unitsChanged ? -1 : _goneAt(before.units, after.units, (u) => u.id);
    final afterUnits =
        sameUnits || gone >= 0 ? const <String, Unit>{} : {for (final u in after.units) u.id: u};
    for (var i = 0; unitsChanged && i < before.units.length; i++) {
      final u = before.units[i];
      if (sameUnits && identical(u, after.units[i])) continue;
      final now = sameUnits
          ? after.units[i]
          : gone >= 0
              ? (i == gone ? null : after.units[i < gone ? i : i - 1])
              : afterUnits[u.id];
      if (now == null && starved != null && starved.contains(u.id)) {
        out.add(UnitChange(ChangeKind.starved, u));
      } else if (now == null) {
        out.add(UnitChange(ChangeKind.gone, u));
      } else if (now.currentHealth < u.currentHealth) {
        out.add(UnitChange(ChangeKind.damaged, u, now));
      }
    }
    return out;
  }

  /// The place in [before] of the one entry not in [now] when every other
  /// entry stands in [now] in the same order (by id); -1 otherwise.
  static int _goneAt<T>(List<T> before, List<T> now, String Function(T) id) {
    final n = now.length;
    if (before.length != n + 1) return -1;
    bool same(T a, T b) => identical(a, b) || id(a) == id(b);
    var gone = 0;
    while (gone < n && same(before[gone], now[gone])) {
      gone++;
    }
    for (var i = gone; i < n; i++) {
      if (!same(before[i + 1], now[i])) return -1;
    }
    return gone;
  }

  /// Whether every entry of [a] has its id at the same place in [b], which may
  /// hold more after them (ids are unique within a list).
  static bool _keepsPlaces<T>(List<T> a, List<T> b, String Function(T) id) {
    if (a.length > b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i]) && id(a[i]) != id(b[i])) return false;
    }
    return true;
  }
}
