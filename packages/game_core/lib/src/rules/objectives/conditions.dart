import '../../models/buildings/building.dart';
import '../../models/game/diplomacy.dart';
import '../../models/game/game_events.dart';
import '../../models/game/objective_state.dart';
import '../../models/map/position.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../city_area.dart';
import '../diplomacy_rules.dart';
import '../fog_of_war.dart';
import '../income_statement.dart';
import '../stealth_rules.dart';
import '../territory.dart';
import 'objectives.dart';

/// A rectangle of tiles, corners included.
final class Area {
  const Area(this.left, this.top, this.right, this.bottom);
  final int left, top, right, bottom;
  bool contains(Position p) => p.x >= left && p.x <= right && p.y >= top && p.y <= bottom;
}

/// The player id of the side [side] of a mission (its faction id); null means the mission side.
String playerOfSide(ObjectiveView view, String? side) {
  if (side == null) return view.side;
  final factions = view.state.scenario!.factionOf;
  return factions.keys.firstWhere((id) => factions[id] == side, orElse: () => throw StateError('no side "$side"'));
}

final class Not implements Condition {
  const Not(this.of);
  final Condition of;
  @override
  bool holds(ObjectiveView view) => !of.holds(view);
}

final class AllOf implements Condition {
  const AllOf(this.of);
  final List<Condition> of;
  @override
  bool holds(ObjectiveView view) => of.every((c) => c.holds(view));
}

final class AnyOf implements Condition {
  const AnyOf(this.of);
  final List<Condition> of;
  @override
  bool holds(ObjectiveView view) => of.any((c) => c.holds(view));
}

/// At least [min] buildings of [type] (of [minLevel] or more, within [area]) owned by [side].
final class Buildings implements Condition {
  const Buildings(this.type, {this.min = 1, this.minLevel = 1, this.area, this.side});
  final BuildingType type;
  final int min, minLevel;
  final Area? area;
  final String? side;

  @override
  bool holds(ObjectiveView view) {
    final owner = playerOfSide(view, side);
    var n = 0;
    for (final b in view.state.buildings) {
      if (b.ownerID == owner && b.type == type && b.level >= minLevel && (area?.contains(b.position) ?? true)) n++;
    }
    return n >= min;
  }
}

/// At least [min] units of one of [types] (any fighter when empty), within [area], owned by [side].
final class Units implements Condition {
  const Units({this.types = const {}, this.min = 1, this.area, this.side});
  final Set<UnitType> types;
  final int min;
  final Area? area;
  final String? side;

  @override
  bool holds(ObjectiveView view) {
    final owner = playerOfSide(view, side);
    var n = 0;
    for (final u in view.state.units) {
      if (u.ownerID != owner || !(types.isEmpty ? u.isCombatUnit : types.contains(u.type))) continue;
      if (area?.contains(u.position) ?? true) n++;
    }
    return n >= min;
  }
}

/// A building of [side] stands at the place.
final class HeldPlace implements Condition {
  const HeldPlace(this.x, this.y, {this.side});
  final int x, y;
  final String? side;

  @override
  bool holds(ObjectiveView view) {
    final owner = playerOfSide(view, side);
    return view.state.buildings.any((b) => b.position.x == x && b.position.y == y && b.ownerID == owner);
  }
}

/// The group [tag] has been placed or spawned and none of its units is left.
final class GroupBeaten implements Condition {
  const GroupBeaten(this.tag);
  final String tag;

  @override
  bool holds(ObjectiveView view) {
    final ids = view.progress.tags[tag];
    if (ids == null || ids.isEmpty) return false;
    final group = ids.toSet();
    return !view.state.units.any((u) => group.contains(u.id));
  }
}

/// The ids of the living units of all [groups].
Set<String> _living(ObjectiveView view, Set<String> groups) {
  final ids = {for (final g in groups) ...?view.progress.tags[g]};
  return {for (final u in view.state.units) if (ids.contains(u.id)) u.id};
}

/// At least [min] units of [groups] stand within [area].
final class GroupIn implements Condition {
  const GroupIn(this.groups, this.area, {this.min = 1});
  final Set<String> groups;
  final Area area;
  final int min;

  @override
  bool holds(ObjectiveView view) {
    final ids = {for (final g in groups) ...?view.progress.tags[g]};
    var n = 0;
    for (final u in view.state.units) {
      if (ids.contains(u.id) && area.contains(u.position)) n++;
    }
    return n >= min;
  }
}

/// At least [min] units of [groups] are still alive, wherever they are.
final class GroupLeft implements Condition {
  const GroupLeft(this.groups, {this.min = 1});
  final Set<String> groups;
  final int min;

  @override
  bool holds(ObjectiveView view) => _living(view, groups).length >= min;
}

/// Fewer than [fewerThan] units of [groups] are left. False as long as one of them was never placed or spawned.
final class GroupBroken implements Condition {
  const GroupBroken(this.groups, {required this.fewerThan});
  final Set<String> groups;
  final int fewerThan;

  @override
  bool holds(ObjectiveView view) =>
      groups.every((g) => view.progress.tags[g]?.isNotEmpty ?? false) && _living(view, groups).length < fewerThan;
}

/// A unit of [groups] has been wounded or has fallen. Healing takes it back: what should stay true fires a trigger.
final class GroupStruck implements Condition {
  const GroupStruck(this.groups);
  final Set<String> groups;

  @override
  bool holds(ObjectiveView view) {
    final ids = {for (final g in groups) ...?view.progress.tags[g]};
    var alive = 0;
    for (final u in view.state.units) {
      if (!ids.contains(u.id)) continue;
      if (u.currentHealth < u.maxHealth) return true;
      alive++;
    }
    return alive < ids.length;
  }
}

/// A unit or building of [side] is wounded, damaged or has been lost. Healing and repair take the first two back: what
/// should stay true fires a trigger.
final class SideStruck implements Condition {
  const SideStruck(this.side);
  final String side;

  @override
  bool holds(ObjectiveView view) {
    final owner = playerOfSide(view, side);
    return (view.progress.lost[owner]?.isNotEmpty ?? false) ||
        view.state.units.any((u) => u.ownerID == owner && u.currentHealth < u.maxHealth) ||
        view.state.buildings.any((b) => b.ownerID == owner && b.currentHealth < b.maxHealth);
  }
}

/// A unit at war with [side], and not hidden from it by stealth, stands within [tiles] tiles (|dx| + |dy|) of one of
/// its units. It does not matter who came closer.
final class EnemyNear implements Condition {
  const EnemyNear(this.side, this.tiles);
  final String side;
  final int tiles;

  @override
  bool holds(ObjectiveView view) {
    final state = view.state;
    final owner = playerOfSide(view, side);
    final mine = [for (final u in state.units) if (u.ownerID == owner) u.position];
    if (mine.isEmpty) return false;
    Set<String>? sight;
    for (final u in state.units) {
      if (u.ownerID == owner || !DiplomacyRules.atWar(state, owner, u.ownerID)) continue;
      final at = u.position;
      if (!mine.any((p) => p.manhattanDistance(at) <= tiles)) continue;
      // (asked only for an enemy that is close enough: most are far away)
      if (!StealthRules.isConcealed(state, u, sight ??= Vision.sideOf(state, owner))) return true;
    }
    return false;
  }
}

/// A flight of [side] scouted [area]: a scouting order aimed at a tile of it. It holds as long as what the flight
/// uncovered is in sight (until the side's next turn), so it is for a goal or a trigger that is met once.
final class Scouted implements Condition {
  const Scouted(this.area, {this.side});
  final Area area;
  final String? side;

  @override
  bool holds(ObjectiveView view) {
    final owner = playerOfSide(view, side);
    return view.state.reveals.any((r) => r.playerId == owner && area.contains(r.centre));
  }
}

/// The trigger [trigger] has fired.
final class Fired implements Condition {
  const Fired(this.trigger);
  final String trigger;
  @override
  bool holds(ObjectiveView view) => view.progress.fired.contains(trigger);
}

/// The trigger [trigger] has given notice and not fired yet; with [within], at most so many rounds before it fires.
final class Announced implements Condition {
  const Announced(this.trigger, {this.within});
  final String trigger;
  final int? within;
  @override
  bool holds(ObjectiveView view) {
    final due = view.progress.due[trigger];
    return due != null && (within == null || due - view.state.turn <= within!);
  }
}

/// The stage [stage] is the current one.
final class InStage implements Condition {
  const InStage(this.stage);
  final String stage;
  @override
  bool holds(ObjectiveView view) => view.progress.stage == stage;
}

/// The round [round] has begun.
final class RoundReached implements Condition {
  const RoundReached(this.round);
  final int round;
  @override
  bool holds(ObjectiveView view) => view.state.turn >= round;
}

/// The check counts for round [round] or an earlier one (for stars: "by round N").
final class ByRound implements Condition {
  const ByRound(this.round);
  final int round;
  @override
  bool holds(ObjectiveView view) => view.round <= round;
}

/// [rounds] rounds have passed since the current stage began.
final class StageAge implements Condition {
  const StageAge(this.rounds);
  final int rounds;
  @override
  bool holds(ObjectiveView view) => view.state.turn >= view.progress.since + rounds;
}

/// [when] has held at the end of [rounds] rounds in a row. A round at whose end [paused] holds neither counts nor
/// breaks the row. Only counted as a goal of the current stage (see [ObjectiveRules]); [id] names its counter.
final class Lasting implements Condition {
  const Lasting(this.id, this.rounds, this.when, {this.paused});
  final String id;
  final int rounds;
  final Condition when;
  final Condition? paused;

  /// The rounds counted so far.
  int count(ObjectiveView view) => view.progress.streaks[id] ?? 0;

  @override
  bool holds(ObjectiveView view) => count(view) >= rounds;
}

/// [side] has lost at most [max] units of [units] or buildings of [buildings] together.
final class LostAtMost implements Condition {
  const LostAtMost(this.max, {this.units = const {}, this.buildings = const {}, this.side});
  final int max;
  final Iterable<UnitType> units;
  final Iterable<BuildingType> buildings;
  final String? side;

  @override
  bool holds(ObjectiveView view) {
    final lost = view.progress.lost[playerOfSide(view, side)] ?? const <String, int>{};
    var n = 0;
    for (final t in units) {
      n += lost[t.name] ?? 0;
    }
    for (final t in buildings) {
      n += lost[t.name] ?? 0;
    }
    return n <= max;
  }
}

final class Happened implements Condition {
  const Happened(this.what);
  final Counter what;
  @override
  bool holds(ObjectiveView view) => view.progress.done.contains(what);
}

/// The mission side knows at least [min] technologies.
final class Researched implements Condition {
  const Researched(this.min);
  final int min;
  @override
  bool holds(ObjectiveView view) => view.state.researchOf(view.side).completed.length >= min;
}

/// The mission side and [side] have the relation [status].
final class RelationIs implements Condition {
  const RelationIs(this.side, this.status);
  final String side;
  final DiplomaticStatus status;
  @override
  bool holds(ObjectiveView view) => view.state.diplomacy.relation(view.side, playerOfSide(view, side)).status == status;
}

/// The cities of the mission side hold at least [min] people.
final class People implements Condition {
  const People(this.min);
  final int min;
  @override
  bool holds(ObjectiveView view) {
    final area = CityArea.of(view.state);
    var people = 0;
    for (final b in view.state.buildings) {
      if (b.ownerID == view.side && b.type == BuildingType.cityCenter) people += area.peopleOf(view.state, b.id);
    }
    return people >= min;
  }
}

final class FoodAtLeast implements Condition {
  const FoodAtLeast(this.amount);
  final int amount;
  @override
  bool holds(ObjectiveView view) => view.state.getPlayerResources(view.side).getAmount(ResourceType.food) >= amount;
}

/// The food of the mission side does not shrink: its income covers what its units eat.
final class FoodBalanced implements Condition {
  const FoodBalanced();
  @override
  bool holds(ObjectiveView view) {
    return IncomeRules.of(view.state, view.side, ResourceType.food).net >= 0;
  }
}

/// The ruin at the place has been found.
final class RuinFound implements Condition {
  const RuinFound(this.x, this.y);
  final int x, y;
  @override
  bool holds(ObjectiveView view) => !view.state.events.sites.any((FindSite s) => s.x == x && s.y == y);
}

/// No enemy unit stands on land of the mission side.
final class LandClear implements Condition {
  const LandClear();
  @override
  bool holds(ObjectiveView view) {
    final territory = Territory.of(view.state);
    return !view.state.units.any((u) =>
        u.ownerID != view.side &&
        view.state.diplomacy.relation(view.side, u.ownerID).status == DiplomaticStatus.war &&
        territory.ownerAt(u.position) == view.side);
  }
}
