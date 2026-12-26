import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../utils/unit_names.dart';
import '../auto_harvest/auto_harvest_service.dart';
import '../auto_harvest/auto_travel_service.dart';

/// Why a tile cannot be a building's rally point.
enum RallyRefusal {
  /// Boats gather on water.
  needsWater,

  /// Land units gather on land they can stand on.
  needsLand,

  /// The land of a player at peace.
  closedLand,

  /// Farther than a unit can be sent.
  tooFar,

  /// No way leads there from the building.
  noWay,

  /// The building itself (that is "no rally point").
  here,
}

/// New units on their way to their rally point.
class RallyDeparture {
  final List<String> unitIds;

  /// The turns until the last of them arrives (null: not known).
  final int? turns;

  /// The type, when they are all of one.
  final UnitType? type;

  const RallyDeparture(this.unitIds, this.turns, this.type);
}

/// The rally points (app only): one per building that trains units. A unit that is trained there, by the player or by the
/// training autopilot, gets an ordinary travel order to the point and waits there (the orders and the waiting units are kept by
/// the order runner, see `AutoHarvestRunner.sendToRally`). Aircraft and missiles stay at their base.
class RallyRunner extends ChangeNotifier {
  RallyRunner({
    required this.read,
    required this.send,
    required this.turnsOf,
    required this.trainedIn,
    this.ownAutopilot,
    this.computerPlays,
    void Function(void Function())? schedule,
  }) : _schedule = schedule ?? scheduleMicrotask;

  final GameState Function() read;

  /// Gives the unit its order to the point of the building (null: done).
  final TravelRefusal? Function(String unitId, Position goal, String buildingId) send;

  /// The building the change being told is a training in (null: it is none).
  final String? Function() trainedIn;

  /// The turns until a unit sent arrives.
  final int? Function(GameState state, Unit unit) turnsOf;

  /// Whether an autopilot of its own takes care of the unit (settlers, workers, architects): it goes before the rally point.
  final bool Function(Unit unit)? ownAutopilot;

  /// Whether the computer player plays the player's side: the rally points rest.
  final bool Function()? computerPlays;

  final void Function(void Function()) _schedule;

  void Function(RallyDeparture departure)? onDeparture;
  void Function(List<AutoNotice> notices)? onNotices;

  /// Building id -> its rally point.
  final Map<String, Position> _points = {};
  Map<String, Position> get points => Map.unmodifiable(_points);
  Position? pointOf(String buildingId) => _points[buildingId];

  /// Units that are new and not yet sent.
  final List<(String, String)> _fresh = [];

  // ---- which buildings ------------------------------------------------------------

  /// Whether units trained in [building] can walk (or sail) to a point.
  static bool offers(Building building) =>
      building is UnitTrainer && building.type != BuildingType.airfield && building.type != BuildingType.missileSilo;

  /// A boat yard's point is on water, every other one on land.
  static bool isNaval(Building building) => building.type == BuildingType.harbour;

  /// The other buildings of the city of [building] that could share its point.
  static List<Building> siblings(GameState state, Building building) {
    final area = CityArea.of(state);
    final city = area.cityAt(building.position)?.id;
    if (city == null) return const [];
    return [
      for (final b in state.buildings)
        if (b.id != building.id &&
            b.ownerID == building.ownerID &&
            offers(b) &&
            isNaval(b) == isNaval(building) &&
            area.cityAt(b.position)?.id == city)
          b,
    ]..sort((a, b) => a.id.compareTo(b.id));
  }

  // A unit to ask the movement rules with: one per type, made once (making one draws an id).
  static final Map<UnitType, Unit> _probes = {};

  /// A stand-in for a unit [building] trains, on the tile it would appear on (null: none can appear).
  static Unit? probeFor(GameState state, Building building) {
    if (!offers(building)) return null;
    final naval = isNaval(building);
    final types = (building as UnitTrainer).trainableUnits;
    final type = types.where((t) => UnitSpecs.of(t).domain == (naval ? UnitDomain.water : UnitDomain.land)).firstOrNull;
    if (type == null) return null;
    final from = naval ? NavalRules.spawnTile(state, building.position, building.ownerID) : building.position;
    if (from == null) return null;
    final proto = _probes[type] ??= UnitFactory.createUnit(type, from, ownerID: building.ownerID);
    final json = proto.toJson()
      ..['id'] = 'rally-probe-${building.id}'
      ..['ownerID'] = building.ownerID
      ..['position'] = from.toJson();
    return UnitFactory.fromJson(json);
  }

  /// Why [goal] cannot be the rally point of [building], or null.
  static RallyRefusal? check(GameState state, Building building, Position goal) {
    if (goal == building.position) return RallyRefusal.here;
    final probe = probeFor(state, building);
    if (probe == null) return RallyRefusal.noWay;
    if (probe.position == goal) return null;
    // A rally point is no boarding order: a tile the unit cannot stand on stays refused, a ship there or not.
    if (!AutoTravelService.canStandOn(state, probe, goal)) return isNaval(building) ? RallyRefusal.needsWater : RallyRefusal.needsLand;
    switch (AutoTravelService.check(state, probe, goal)) {
      case TravelRefusal.cannotEnter:
        return isNaval(building) ? RallyRefusal.needsWater : RallyRefusal.needsLand;
      case TravelRefusal.closedLand:
        return RallyRefusal.closedLand;
      case TravelRefusal.tooFar:
        return RallyRefusal.tooFar;
      case TravelRefusal.notYours:
      case TravelRefusal.notSupported:
        return RallyRefusal.noWay;
      case TravelRefusal.alreadyThere:
      case TravelRefusal.shipFull:
      case TravelRefusal.shipOutOfReach:
      case null:
        break;
    }
    return AutoTravelService.estimate(state, probe, goal).steps == null ? RallyRefusal.noWay : null;
  }

  // ---- the player's edits ------------------------------------------------------------

  /// Sets the point of [buildingId] (and, with [wholeCity], of its city's other buildings that can use it). Returns what the
  /// changed buildings had before (null: no point), for "Undo"; null when [goal] is refused for the building itself.
  Map<String, Position?>? set(String buildingId, Position goal, {bool wholeCity = false}) {
    final state = read();
    final building = state.buildings.where((b) => b.id == buildingId).firstOrNull;
    if (building == null || building.ownerID != state.currentPlayerId || check(state, building, goal) != null) return null;
    final before = <String, Position?>{};
    void put(String id) {
      if (_points[id] == goal) return;
      before[id] = _points[id];
      _points[id] = goal;
    }
    put(buildingId);
    if (wholeCity) {
      for (final other in siblings(state, building)) {
        if (check(state, other, goal) == null) put(other.id);
      }
    }
    notifyListeners();
    return before;
  }

  /// Removes the point of [buildingId]; returns what it had, for "Undo".
  Map<String, Position?> remove(String buildingId) {
    final old = _points.remove(buildingId);
    if (old == null) return const {};
    notifyListeners();
    return {buildingId: old};
  }

  /// "Undo": gives the buildings named what they had; the other points stay.
  void revert(Map<String, Position?> before) {
    for (final e in before.entries) {
      final at = e.value;
      at == null ? _points.remove(e.key) : _points[e.key] = at;
    }
    notifyListeners();
  }

  void clearAll() {
    _fresh.clear();
    if (_points.isEmpty) return;
    _points.clear();
    notifyListeners();
  }

  // ---- saving -------------------------------------------------------------------------

  /// What is saved: the points and the waiting units (null: nothing). [game] is the game itself, not what the current player
  /// knows of it: with fog of war another player's waiting units are out of its sight and are saved all the same.
  Map<String, dynamic>? toJson(Set<String> waiting, GameState game) {
    final alive = {for (final u in game.units) u.id};
    final ids = waiting.where(alive.contains).toList()..sort();
    if (_points.isEmpty && ids.isEmpty) return null;
    return {
      'points': {for (final e in _points.entries) e.key: {'x': e.value.x, 'y': e.value.y}},
      if (ids.isNotEmpty) 'waiting': ids,
    };
  }

  /// Takes over the points of [json]; returns the waiting units it names.
  List<String> restore(Object? json) {
    _points.clear();
    _fresh.clear();
    var waiting = <String>[];
    if (json is Map) {
      final points = json['points'];
      if (points is Map) {
        for (final e in points.entries) {
          final v = e.value;
          if (e.key is String && v is Map && v['x'] is int && v['y'] is int) {
            _points[e.key as String] = Position(x: v['x'] as int, y: v['y'] as int);
          }
        }
      }
      if (json['waiting'] is List) waiting = (json['waiting'] as List).whereType<String>().toList();
    }
    notifyListeners();
    return waiting;
  }

  // ---- the game -----------------------------------------------------------------------

  /// To be called on every change of the game state: points of buildings that are gone or taken go with them, and units
  /// trained in a building with a point set off.
  void observe(GameState? before, GameState next) {
    if (before == null) return;
    if (_points.isNotEmpty && !identical(before.buildings, next.buildings)) _prune(before, next);
    final me = next.currentPlayerId;
    if (_points.isEmpty || identical(before.units, next.units) || !next.isHumanPlayer(me) || next.isGameOver) return;
    if (next.units.length <= before.units.length || (computerPlays?.call() ?? false)) return;
    final from = trainedIn();
    if (from == null || !_points.containsKey(from)) return;
    final known = {for (final u in before.units) u.id};
    for (final u in next.units) {
      if (u.ownerID != me || known.contains(u.id) || u.isAir || u.spec.expendable) continue;
      _fresh.add((u.id, from));
      // One run for all that came with this change and the ones right after it.
      if (_fresh.length == 1) _schedule(_sendFresh);
    }
  }

  void _prune(GameState before, GameState next) {
    final owners = {for (final b in before.buildings) b.id: b.ownerID};
    final now = {for (final b in next.buildings) b.id: b.ownerID};
    final gone = [
      for (final id in _points.keys)
        if (owners.containsKey(id) && now[id] != owners[id]) id,
    ];
    if (gone.isEmpty) return;
    for (final id in gone) {
      _points.remove(id);
    }
    notifyListeners();
  }

  void _sendFresh() {
    final fresh = List.of(_fresh);
    _fresh.clear();
    final sent = <String>[];
    final types = <UnitType>{};
    int? turns;
    final notices = <AutoNotice>[];
    for (final (unitId, buildingId) in fresh) {
      final goal = _points[buildingId];
      final state = read();
      final unit = GameState.unitById(state.units, unitId);
      if (goal == null || unit == null || unit.ownerID != state.currentPlayerId) continue;
      if (ownAutopilot?.call(unit) ?? false) continue;
      final refused = send(unitId, goal, buildingId);
      if (refused != null) {
        notices.add(AutoNotice(unitId, AutoNoticeKind.blocked, tr('rally:cannotGo', args: {'name': nameOfUnits(null, state, unit.type, [unit])}), at: unit.position));
        continue;
      }
      final now = read();
      final walking = GameState.unitById(now.units, unitId);
      if (walking == null || walking.position == goal) continue;
      sent.add(unitId);
      types.add(walking.type);
      final t = turnsOf(now, walking);
      if (t != null && (turns == null || t > turns)) turns = t;
    }
    if (sent.isNotEmpty) onDeparture?.call(RallyDeparture(sent, turns, types.length == 1 ? types.single : null));
    if (notices.isNotEmpty) onNotices?.call(notices);
  }
}
