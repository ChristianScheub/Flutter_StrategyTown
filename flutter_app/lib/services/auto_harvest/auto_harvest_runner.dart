import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import 'auto_explore_service.dart';
import 'auto_harvest_service.dart';
import 'auto_order.dart';
import 'auto_travel_service.dart';
import 'march_service.dart';
import 'worker_autopilot.dart';
import '../autopilot/hub_settings.dart';
import '../autopilot/savings.dart';
import '../../utils/unit_names.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';

/// Keeps the human player's auto-harvest orders and carries them out.
///
/// The orders are carried out with the ordinary commands ([MoveUnit],
/// [Harvest]) through [dispatch], the same path the buttons use, so the rules,
/// costs, events and the recording see exactly what a click would give. Only
/// units of the current player are touched, and only when that player is
/// human: AI players are never affected.
class AutoHarvestRunner extends ChangeNotifier {
  AutoHarvestRunner({
    required this.read,
    required this.dispatch,
    this.seen,
    GameState Function(GameState)? asKnown,
    void Function(void Function())? schedule,
    this.maxUnitsPerTurn = AutoHarvestService.maxUnitsPerTurn,
  }) : asKnown = asKnown ?? ((s) => s),
        _schedule = schedule ?? scheduleMicrotask;

  /// At most this many units that can still act are planned for in one turn
  /// (see [AutoHarvestService.maxUnitsPerTurn]).
  final int maxUnitsPerTurn;

  /// The current game state.
  final GameState Function() read;

  /// A state of the game as the player knows it (with fog of war without what it cannot see): the lines and turns shown are worked
  /// out on it, as the orders are.
  final GameState Function(GameState) asKnown;

  /// Gives a command to the game (the game controller's dispatch).
  final ActionResult Function(GameCommand command) dispatch;

  /// Tiles the player has seen (null: all): only those are walked to.
  bool Function(Position)? seen;

  /// Messages for the player (set by the screen).
  void Function(List<AutoNotice> notices)? onNotices;

  final void Function(void Function()) _schedule;

  final Map<String, AutoOrder> _orders = {};

  /// The orders, by unit id (read only).
  Map<String, AutoOrder> get orders => Map.unmodifiable(_orders);

  /// What the workers do by themselves when they have no order (off by
  /// default; it is saved with the game).
  WorkerAutopilot _autopilot = WorkerAutopilot.off;
  WorkerAutopilot get autopilot => _autopilot;

  /// "Stop all" of the hub: the autopilot gives no new orders while it is set.
  bool paused = false;

  /// What saving areas above an area keep from it (set by the hub): for the buildings that the autopilot's workers and
  /// architects put up on arrival. A building the player ordered is never held back.
  Map<ResourceType, int> Function(AutopilotArea area, GameState state, String me)? held;

  /// The next building a worker of the autopilot is on its way to put up, for saving up.
  SavingTarget? savingTarget(GameState state, String me) {
    if (!_autopilot.isOn) return null;
    for (final id in _orders.keys.toList()..sort()) {
      final order = _orders[id]!;
      final type = order.build;
      if (!order.auto || type == null) continue;
      final unit = GameState.unitById(state.units, id);
      if (unit == null || unit.ownerID != me || WorkerAutopilot.resourceFor(unit.type) == null) continue;
      return SavingTarget(type.nameIn(null), ResearchRules.buildCost(state, me, type));
    }
    return null;
  }

  /// The game as the order of [unitId] may spend from it.
  GameState _spendable(GameState state, String playerId, String unitId, AutoOrder order) {
    if (!order.auto || order.build == null || held == null) return state;
    final unit = GameState.unitById(state.units, unitId);
    if (unit == null) return state;
    final area = unit.type == UnitType.architect ? AutopilotArea.architects : AutopilotArea.workers;
    return Savings.stateWithout(state, playerId, held!(area, state, playerId));
  }

  /// Where the player could pay but the saving keeps the money, the unit says that instead of naming what is missing.
  AutoNotice _whyWaiting(AutoNotice notice, GameState real, GameState spendable, AutoOrder order) {
    final type = order.build;
    if (notice.kind != AutoNoticeKind.waitingToBuild || identical(real, spendable) || type == null) return notice;
    final unit = GameState.unitById(real.units, notice.unitId);
    if (unit == null || !real.getPlayerResources(unit.ownerID).hasEnoughMultiple(ResearchRules.buildCost(real, unit.ownerID, type))) {
      return notice;
    }
    return AutoNotice(
        notice.unitId,
        notice.kind,
        tr('savings:waits', args: {
          'name': unit.type.nameIn(null),
          'what': type.nameIn(null),
          'at': '(${order.destination!.x}, ${order.destination!.y})',
        }));
  }

  /// The autopilot conductor starts the turn (in the order of the hub): [observe]
  /// then does not run the orders itself.
  bool deferTurn = false;

  /// Workers the player took over by hand (moved them or switched their order
  /// off): the autopilot leaves them alone until the player gives them an
  /// order again.
  final Set<String> _handsOff = {};

  /// The tiles the harvesting units have chosen, so they spread over the
  /// fields (see [HarvestMemory]).
  final HarvestMemory _harvest = HarvestMemory();

  /// The fields the harvesting units have chosen, by unit id (read only).
  Map<String, Position> get harvestTargets => _harvest.targets;

  /// Whether the autopilot left [unitId] alone because the player took it over.
  bool isHandsOff(String unitId) => _handsOff.contains(unitId);

  /// Sets the autopilot and lets it start at once with the actions the
  /// workers have.
  void setAutopilot(WorkerAutopilot autopilot) {
    if (autopilot == _autopilot) return;
    _autopilot = autopilot;
    // Its own autopilot goes before a rally point.
    final state = read();
    // (not while the autopilots rest: then the point applies; they take the units over once they go on)
    if (!paused) {
      endRally([
        for (final u in state.units)
          if (u.ownerID == state.currentPlayerId && autopilot.modeOf(u.type) != WorkerMode.off) u.id,
      ]);
    }
    notifyListeners();
    if (autopilot.isOn && state.isHumanPlayer(state.currentPlayerId) && !state.isGameOver) {
      _runUnits(state.currentPlayerId);
    }
  }

  /// What [unit] does for the chip on its panel: harvest, build, or nothing
  /// (the player has it). Not a worker type: [WorkerMode.off].
  WorkerMode unitMode(Unit unit) {
    if (WorkerAutopilot.resourceFor(unit.type) == null) return WorkerMode.off;
    final order = _orders[unit.id];
    if (order != null) return order.build != null ? WorkerMode.build : WorkerMode.harvest;
    if (_handsOff.contains(unit.id) || paused) return WorkerMode.off;
    return _autopilot.modeOf(unit.type);
  }

  /// Sets what only this worker does, whatever its type's autopilot says:
  /// harvest, build the nearest free site (it waits there and builds when it
  /// can pay), or nothing (by hand). False when it has no site to go to.
  bool setUnitMode(String unitId, WorkerMode mode) {
    final state = read();
    final unit = GameState.unitById(state.units, unitId);
    final resource = unit == null ? null : WorkerAutopilot.resourceFor(unit.type);
    if (unit == null || resource == null || unit.ownerID != state.currentPlayerId) return false;
    if (mode == WorkerMode.off) {
      clearOrder(unitId);
      _handsOff.add(unitId);
      notifyListeners();
      return true;
    }
    if (mode == WorkerMode.build) {
      final type = WorkerAutopilot.buildingFor(unit.type)!;
      if (!ResearchRules.canBuild(state, unit.ownerID, type)) return false;
      final claimed = <Position>{
        for (final e in _orders.entries)
          if (e.key != unitId && e.value.build != null && e.value.destination != null) e.value.destination!,
      };
      final site = AutoWorkerService.site(state, unit.ownerID, unit, type, claimed, seen: seen);
      if (site == null || (site != unit.position && AutoTravelService.check(state, unit, site) != null)) return false;
      _replace(unitId, AutoOrder.travel(site, build: type));
      _routes.forget(unitId);
      _harvest.forget(unitId);
    } else {
      _replace(unitId, AutoOrder(resource));
      _routes.forget(unitId);
    }
    notifyListeners();
    if (state.isHumanPlayer(state.currentPlayerId) && !state.isGameOver) _runUnits(state.currentPlayerId, only: unitId);
    return true;
  }

  /// Sends [unitId] (an architect) to [site] to build [type] there: it waits at
  /// the site and builds as soon as the building can be paid. False when it
  /// cannot go there. Used by the architect autopilot.
  bool assignBuild(String unitId, Position site, BuildingType type) => assignTravel(unitId, site, build: type);

  /// Sends [unitId] to [site] as an order of the autopilot (with [build]: it
  /// builds there on arrival). Never replaces an order of the player. False
  /// when the unit cannot go, or the player has an order for it.
  bool assignTravel(String unitId, Position site, {BuildingType? build}) {
    final state = read();
    final unit = GameState.unitById(state.units, unitId);
    if (unit == null || unit.ownerID != state.currentPlayerId) return false;
    final existing = _orders[unitId];
    if (existing != null && !existing.auto) return false;
    final refusal = AutoTravelService.check(state, unit, site, attack: false);
    if (refusal != null && !(build != null && refusal == TravelRefusal.alreadyThere)) return false;
    if (build != null && BuildRules.zoneError(state, unit.ownerID, build, site) != null) return false;
    _replace(unitId, AutoOrder.travel(site, build: build, auto: true));
    _routes.forget(unitId);
    _harvest.forget(unitId);
    notifyListeners();
    if (state.isHumanPlayer(state.currentPlayerId) && !state.isGameOver) _runUnits(state.currentPlayerId, only: unitId);
    return true;
  }

  /// Gives the workers of [type] that the player took over back to the autopilot.
  void giveBack(UnitType type) {
    final state = read();
    final back = [
      for (final id in _handsOff)
        if (GameState.unitById(state.units, id)?.type == type) id,
    ];
    if (back.isEmpty) return;
    _handsOff.removeAll(back);
    notifyListeners();
    if (_autopilot.modeOf(type) != WorkerMode.off && state.isHumanPlayer(state.currentPlayerId) && !state.isGameOver) {
      final notices = <AutoNotice>[];
      final adopted = _adopt(state, state.currentPlayerId, only: back.toSet(), notices: notices);
      for (final id in adopted) {
        _runUnits(state.currentPlayerId, only: id);
      }
      if (notices.isNotEmpty) onNotices?.call(notices);
    }
  }

  /// The autopilot's own bookkeeping as JSON (what is saved next to the game):
  /// the settings and the workers left alone, nothing when it is off.
  Map<String, dynamic>? workersToJson() {
    if (!_autopilot.isOn) return null;
    final ids = {for (final u in read().units) u.id};
    List<String> keep(Set<String> s) => [
          for (final id in s.toList()..sort())
            if (ids.contains(id)) id,
        ];
    return {
      'modes': _autopilot.toJson(),
      if (_handsOff.isNotEmpty) 'handsOff': keep(_handsOff),
    };
  }

  /// Takes over what [workersToJson] gave (null or unreadable: off).
  void restoreWorkers(Object? json) {
    _handsOff.clear();
    if (json is! Map) {
      _autopilot = WorkerAutopilot.off;
    } else {
      _autopilot = WorkerAutopilot.fromJson(json['modes']);
      final list = json['handsOff'];
      if (list is List) _handsOff.addAll(list.whereType<String>());
    }
    notifyListeners();
  }

  AutoOrder? orderOf(String unitId) => _orders[unitId];
  bool hasOrder(String unitId) => _orders.containsKey(unitId);

  /// The unit whose order is being carried out right now (its order may be gone already).
  String? _acting;
  bool isActing(String unitId) => _acting == unitId;

  // ---- rally points (see `RallyRunner`) ------------------------------------------------

  /// Units that reached their rally point and wait there: they have no order, the autopilots leave them alone, and they are
  /// free again as soon as the player moves, commands or releases them.
  final Set<String> _posted = {};
  Set<String> get waitingAtRally => Set.unmodifiable(_posted);
  bool isWaitingAtRally(String unitId) => _posted.contains(unitId);

  /// Walking to a rally point or waiting there.
  bool onRally(String unitId) => _posted.contains(unitId) || (_orders[unitId]?.rally ?? false);

  /// Sends the new unit [unitId] to the rally point [goal]; it waits there. Never replaces an order. Returns why it cannot go,
  /// or null (also when it already has an order, and is left alone).
  TravelRefusal? sendToRally(String unitId, Position goal, String buildingId) {
    final state = read();
    final unit = GameState.unitById(state.units, unitId);
    if (unit == null) return TravelRefusal.notYours;
    if (_orders.containsKey(unitId)) return null;
    final refused = AutoTravelService.check(state, unit, goal, attack: false);
    if (refused == TravelRefusal.alreadyThere) {
      if (_posted.add(unitId)) notifyListeners();
      return null;
    }
    if (refused != null) return refused;
    _replace(unitId, AutoOrder.travel(goal, rallyFrom: buildingId));
    _routes.forget(unitId);
    notifyListeners();
    _runUnits(state.currentPlayerId, only: unitId);
    return null;
  }

  /// A walking unit follows its building's point to [goal]. Where it cannot be sent there now (not its owner's turn, no way),
  /// it keeps the order it has.
  void redirectRally(String unitId, Position goal, String buildingId) {
    final state = read();
    final unit = GameState.unitById(state.units, unitId);
    if (unit == null || !(_orders[unitId]?.rally ?? false) || _orders[unitId]!.destination == goal) return;
    final refused = AutoTravelService.check(state, unit, goal, attack: false);
    if (refused != null && refused != TravelRefusal.alreadyThere) return;
    endRally([unitId]);
    sendToRally(unitId, goal, buildingId);
  }

  /// Ends the rally business of [unitIds] ("Release", "Keep here"): they stay where they are and are free, also for the
  /// autopilots. Units that are not on a rally are left as they are.
  void endRally(Iterable<String> unitIds) {
    var changed = false;
    for (final id in unitIds.toList()) {
      changed |= _posted.remove(id);
      if (_orders[id]?.rally ?? false) {
        _orders.remove(id);
        _routes.forget(id);
        _stuck.remove(id);
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  /// The waiting units a save brought.
  void restoreWaiting(Iterable<String> unitIds, GameState state) {
    _posted
      ..clear()
      ..addAll([
        for (final id in unitIds)
          if (GameState.unitById(state.units, id) case final u? when state.isHumanPlayer(u.ownerID) && !_orders.containsKey(id)) id,
      ]);
    notifyListeners();
  }

  /// A waiting unit that was moved, used, captured or lost is no longer waiting.
  void _releaseChanged(GameState before, GameState next, {required bool own}) {
    var changed = false;
    for (final id in _posted.toList()) {
      final was = GameState.unitById(before.units, id);
      final now = GameState.unitById(next.units, id);
      final gone = now == null || !next.isHumanPlayer(now.ownerID) || (was != null && was.ownerID != now.ownerID);
      final used = !own &&
          was != null &&
          now != null &&
          (now.position != was.position || (next.turn == before.turn && now.actionsLeft < was.actionsLeft));
      if (gone || used) changed |= _posted.remove(id);
    }
    if (changed) notifyListeners();
  }

  /// True while the runner gives its own commands.
  bool _running = false;

  /// The states the runner's own commands produced (not the player's doing).
  final Set<GameState> _own = Set.identity();

  /// The (turn, player) pairs the orders were already carried out for.
  final Set<(int, String)> _done = {};

  /// What exploring units remember between turns.
  final ExploreMemory _explore = ExploreMemory();

  /// The goals of the exploring units, for the map (read only).
  Map<String, Position> get exploreTargets => Map.unmodifiable(_explore.targets);

  /// Gives [unitId] the order to explore as [mode] says and lets it start at
  /// once. Only for a unit of the current, human player that is offered it
  /// (see [AutoExploreService.offerFor]); [mode] must be one of its
  /// [AutoExploreService.modesFor]. False if refused.
  bool setExplore(String unitId, ExploreMode mode) {
    final state = read();
    final unit = GameState.unitById(state.units, unitId);
    if (unit == null ||
        !AutoExploreService.canExplore(state, unit) ||
        !AutoExploreService.modesFor(unit).contains(mode)) {
      return false;
    }
    // Two units that search the circle of the starts go opposite ways round.
    var way = 1;
    if (mode == ExploreMode.rivals) {
      final others = _orders.entries.where((e) => e.key != unitId && e.value.explore == ExploreMode.rivals).length;
      way = others.isEven ? 1 : -1;
    }
    _explore.forget(unitId);
    _routes.forget(unitId);
    _replace(unitId, AutoOrder.explore(mode, way: way));
    notifyListeners();
    _runUnits(state.currentPlayerId, only: unitId);
    return true;
  }

  /// Switches the order of [unitId] on (harvesting [resource]) and lets the
  /// unit start at once with the actions it still has. Only for a unit of the
  /// current, human player that can harvest [resource]. False if refused.
  bool setOrder(String unitId, ResourceType resource) {
    final state = read();
    final unit = GameState.unitById(state.units, unitId);
    if (unit == null ||
        unit.ownerID != state.currentPlayerId ||
        !state.isHumanPlayer(unit.ownerID) ||
        !AutoHarvestService.resourcesOf(unit).contains(resource) ||
        ObjectiveLibrary.namedTagOf(state, unitId) != null) {
      return false;
    }
    _replace(unitId, AutoOrder(resource));
    notifyListeners();
    _runUnits(state.currentPlayerId, only: unitId);
    return true;
  }

  /// Sends [unitId] to [destination]: it walks there by itself over as many
  /// turns as it takes, starting at once with the actions it still has, and
  /// builds [build] there on arrival if one is given. Any other order of the
  /// unit is replaced. Returns why it was refused, or null.
  TravelRefusal? setTravel(String unitId, Position destination, {BuildingType? build}) {
    final state = read();
    final unit = GameState.unitById(state.units, unitId);
    if (unit == null) return TravelRefusal.notYours;
    final refused = AutoTravelService.check(state, unit, destination);
    if (refused != null) return refused;
    final free = AutoTravelService.canStandOn(state, unit, destination);
    final foe = free ? null : CombatRules.hostileBuildingAt(asKnown(state), unit.ownerID, destination);
    final ship = free || foe != null ? null : AutoTravelService.shipAt(state, unit, destination);
    _replace(unitId, AutoOrder.travel(destination, build: build, boat: ship?.id, assault: foe != null));
    _waiting.remove(unitId);
    _stuck.remove(unitId);
    _routes.forget(unitId);
    notifyListeners();
    _runUnits(state.currentPlayerId, only: unitId);
    return null;
  }

  /// The enemy a sent unit waits for (null: it walks on).
  Unit? travelWaitsFor(GameState state, Unit unit) {
    final order = orderOf(unit.id);
    return order == null ? null : AutoTravelService.waitsFor(asKnown(state), unit, order, routes: _routes);
  }

  /// "Go anyway": the sent unit walks on although enemies are in reach, at
  /// once with the actions it has.
  void goAnyway(String unitId) {
    final order = orderOf(unitId);
    final goal = order?.destination;
    if (order == null || goal == null) return;
    // Who attacks the same building goes with it (a stack is one decision).
    final all = order.assault
        ? [for (final e in _orders.entries) if (e.value.assault && e.value.destination == goal) e.key]
        : [unitId];
    for (final id in all..sort()) {
      final o = _orders[id]!;
      _replace(id, AutoOrder.travel(goal, build: o.build, group: o.group, anyway: true, rallyFrom: o.rallyFrom, boat: o.boat, assault: o.assault));
      _stuck.remove(id);
      _risky.remove(id);
    }
    notifyListeners();
    _runUnits(read().currentPlayerId, these: all.toSet());
  }

  /// "Stop" of a sent unit: its order ends; who attacks the same building stops with it (a stack is one decision).
  void stopTravel(String unitId) {
    final order = orderOf(unitId);
    if (order == null || !order.assault) return clearOrder(unitId);
    final all = [for (final e in _orders.entries) if (e.value.assault && e.value.destination == order.destination) e.key];
    for (final id in all) {
      clearOrder(id);
      _risky.remove(id);
    }
  }

  /// What an attacker among [unitIds] waits for, in the words told when it began to wait (null: none waits).
  String? attackWaits(Iterable<String> unitIds) {
    final state = read();
    for (final id in unitIds) {
      final unit = GameState.unitById(state.units, id);
      if (unit == null || !(orderOf(id)?.assault ?? false)) continue;
      final name = unitNameIn(null, read(), unit);
      if (travelRisky(state, unit)) return tr('autoTravel:tooRisky', args: {'name': name});
      if (travelWaitsFor(state, unit) != null) return tr('autoTravel:waitsInReach', args: {'name': name});
    }
    return null;
  }

  /// Sends [unitIds] together to [destination]: they march there over as
  /// many turns as it takes at the pace of the slowest, starting at once with
  /// the actions they still have. A land march onto an enemy building ends on
  /// the free tile next to it. Units that cannot march (aircraft, units on
  /// board, units already there) are left out; their other orders are
  /// replaced. See [MarchStart] for what happened.
  MarchStart setMarch(List<String> unitIds, Position destination) {
    final state = read();
    final units = [
      for (final id in unitIds)
        ?GameState.unitById(state.units, id),
    ];
    final lead = MarchService.pacer(units, state: state) ?? units.firstOrNull;
    if (lead == null) return const MarchStart(null, 0, null, TravelRefusal.notYours);
    // Onto a building of an enemy the player knows: each unit attacks it (as one unit sent alone: it waits where it would be
    // destroyed, and one already beside it strikes at once).
    if (CombatRules.hostileBuildingAt(asKnown(state), lead.ownerID, destination) != null) {
      final sent = [for (final u in units) if (AutoTravelService.check(state, u, destination) == null) u.id];
      if (sent.isNotEmpty) {
        // All orders first, then one run: who is left once it is taken has nothing to walk to, and each thing is told once.
        for (final id in sent) {
          _replace(id, AutoOrder.travel(destination, assault: true));
          _waiting.remove(id);
          _stuck.remove(id);
          _routes.forget(id);
        }
        notifyListeners();
        _runUnits(state.currentPlayerId, these: sent.toSet());
        return MarchStart(null, sent.length, destination, null, attacking: sent);
      }
    }
    final goal = MarchService.destinationFor(state, lead, destination, lead.position);
    if (goal == null) return const MarchStart(null, 0, null, TravelRefusal.cannotEnter);
    final members = <String>[];
    TravelRefusal? refused;
    for (final u in units) {
      // A march is no boarding order: who cannot stand on the goal stays out, a ship there or not.
      final why = AutoTravelService.canStandOn(state, u, goal) ? AutoTravelService.check(state, u, goal) : TravelRefusal.cannotEnter;
      if (why == null) {
        members.add(u.id);
      } else {
        refused ??= why;
      }
    }
    if (members.isEmpty) return MarchStart(null, 0, goal, refused ?? TravelRefusal.notSupported);
    String group;
    do {
      group = 'march-${state.turn}-${_marchCount++}';
    } while (_orders.values.any((o) => o.group == group) ||
        _stops.containsKey(group) ||
        _ignore.containsKey(group) ||
        _stuck.containsKey(group));
    for (final id in members) {
      _replace(id, AutoOrder.travel(goal, group: group));
      _waiting.remove(id);
      _stuck.remove(id);
      _routes.forget(id);
    }
    notifyListeners();
    _runUnits(state.currentPlayerId, onlyGroup: group);
    return MarchStart(group, members.length, goal, null);
  }

  /// The marching units, by march.
  Map<String, List<String>> get marches {
    final out = <String, List<String>>{};
    for (final e in _orders.entries) {
      final g = e.value.group;
      if (g != null) (out[g] ??= []).add(e.key);
    }
    for (final ids in out.values) {
      ids.sort();
    }
    return out;
  }

  /// The march [unitId] belongs to, if any.
  String? marchOf(String unitId) => _orders[unitId]?.group;

  /// Why the march [group] waits for the player, if it does.
  MarchStop? stopOf(String group) => _stops[group];

  /// The marches that wait for the player, by march.
  Map<String, MarchStop> get stops => Map.unmodifiable(_stops);

  /// Where the march [group] goes (null: no such march).
  Position? marchGoal(String group) {
    for (final o in _orders.values) {
      if (o.group == group) return o.destination;
    }
    return null;
  }

  /// The way the march [group] is expected to take, worked out for the unit
  /// that sets its pace (null: no march or no route found).
  TravelRoute? marchRoute(GameState state, String group) {
    final goal = marchGoal(group);
    if (goal == null) return null;
    final members = [
      for (final id in marches[group] ?? const <String>[])
        if (GameState.unitById(state.units, id) case final u? when u.position != goal) u,
    ];
    final lead = MarchService.pacer(members, state: state) ??
        (members.isEmpty ? null : members.reduce((a, b) => MovementRules.fullReach(state, a) <= MovementRules.fullReach(state, b) ? a : b));
    if (lead == null) return null;
    return MarchService.together(state, members, () => AutoTravelService.plannedRoute(asKnown(state), lead, goal, _routes));
  }

  /// The march [group] walks on past the enemies that stopped it ("Go on"):
  /// at once with the actions left, and it stops again only for others.
  void goOn(String group) {
    final stop = _stops.remove(group);
    if (stop == null) return;
    (_ignore[group] ??= {}).addAll(stop.enemyIds);
    notifyListeners();
    _runUnits(read().currentPlayerId, onlyGroup: group);
  }

  /// Ends the march [group]: its units stay where they are.
  void cancelMarch(String group) {
    final ids = [
      for (final e in _orders.entries)
        if (e.value.group == group) e.key
    ];
    for (final id in ids) {
      _orders.remove(id);
      _routes.forget(id);
    }
    _forgetMarch(group);
    notifyListeners();
  }

  /// Ends all marches.
  void cancelAllMarches() {
    final groups = {
      for (final o in _orders.values)
        if (o.group != null) o.group!
    };
    _orders.removeWhere((_, o) => o.isMarch);
    for (final g in groups) {
      _forgetMarch(g);
    }
    _stops.clear();
    notifyListeners();
  }

  /// Ends the auto-harvest orders for [resource] of all units.
  void clearHarvest(ResourceType resource) {
    final before = _orders.length;
    _orders.removeWhere((_, o) => o.resource == resource);
    if (_orders.length != before) notifyListeners();
  }

  /// The destination of a boarding order is where the ship lies now: it follows the ship.
  void _followShips(GameState state) {
    for (final e in _orders.entries.toList()) {
      final order = e.value;
      if (order.boat == null) continue;
      final at = GameState.unitById(state.units, order.boat!)?.position;
      if (at == null || at == order.destination) continue;
      _orders[e.key] = AutoOrder.travel(at, boat: order.boat, anyway: order.anyway, auto: order.auto);
      _routes.forget(e.key);
    }
  }

  /// Gives [unitId] the order [order]; a march the unit leaves behind empty
  /// is forgotten.
  void _replace(String unitId, AutoOrder order) {
    final old = _orders[unitId]?.group;
    _orders[unitId] = order;
    _posted.remove(unitId);
    _handsOff.remove(unitId);
    if (old != null && old != order.group && !_orders.values.any((o) => o.group == old)) _forgetMarch(old);
  }

  void _forgetMarch(String group) {
    _stops.remove(group);
    _ignore.remove(group);
    _stuck.remove(group);
  }

  /// Marches named so far (a new march never takes an old one's name).
  int _marchCount = 0;

  /// Marches that wait for the player, by march.
  final Map<String, MarchStop> _stops = {};

  /// Enemies a march walks on past ("Go on"), by march.
  final Map<String, Set<String>> _ignore = {};

  /// Turns in a row a travelling unit (or a march, by its group) got no
  /// closer to its destination.
  final Map<String, int> _stuck = {};

  /// The long routes of travelling units (see [AutoTravelService]).
  final TravelRoutes _routes = TravelRoutes();

  /// Where the next round of orders starts: after this unit id (null: from
  /// the first). Set when a round was cut at [maxUnitsPerTurn].
  String? _resumeAfter;

  /// Units waiting at their destination for the resources to build: the
  /// player is told once, not every turn.
  final Set<String> _waiting = {};

  /// Drops the order of [unitId] without taking the unit over: another order of the player's (a blueprint) replaces it.
  void dropOrder(String unitId) {
    final handed = _handsOff.contains(unitId);
    clearOrder(unitId);
    if (!handed) _handsOff.remove(unitId);
  }

  /// Switches the order of [unitId] off.
  void clearOrder(String unitId) {
    _routes.forget(unitId);
    _explore.forget(unitId);
    _waiting.remove(unitId);
    final order = _orders.remove(unitId);
    if (order != null) _handsOff.add(unitId);
    final group = order?.group;
    if (group != null && !_orders.values.any((o) => o.group == group)) _forgetMarch(group);
    if (order != null) notifyListeners();
  }

  /// Turns until a travelling unit arrives, as the chip, the message and the
  /// numbered stops on the map give them: from its planned route ([travelRoute]).
  /// Null: no travel order or no route found.
  int? travelTurns(GameState state, Unit unit) {
    final boat = _orders[unit.id]?.boat;
    final known = asKnown(state);
    if (_orders[unit.id]?.assault ?? false) return AutoTravelService.assaultTurns(known, unit, _orders[unit.id]!.destination!);
    if (boat == null) return travelRoute(state, unit)?.turns;
    final ship = GameState.unitById(known.units, boat);
    return ship == null ? null : AutoTravelService.boardingTurns(known, unit, ship);
  }

  /// The way a travelling unit is expected to walk from where it stands to
  /// its destination (null: no travel order, or no route found). Uses the
  /// route the unit follows, worked out once and kept.
  TravelRoute? travelRoute(GameState state, Unit unit) {
    final goal = _orders[unit.id]?.destination;
    if (goal == null) return null;
    return AutoTravelService.plannedRoute(asKnown(state), unit, goal, _routes);
  }

  /// Forgets all orders (a new game).
  void clearAll() {
    _done.clear();
    _risky.clear();
    _own.clear();
    _stuck.clear();
    _stops.clear();
    _ignore.clear();
    _routes.clear();
    _waiting.clear();
    _explore.clear();
    _harvest.clear();
    _handsOff.clear();
    _posted.clear();
    _resumeAfter = null;
    final wasOn = _autopilot.isOn;
    _autopilot = WorkerAutopilot.off;
    if (_orders.isEmpty && !wasOn) return;
    _orders.clear();
    notifyListeners();
  }

  /// Takes over [orders] (a loaded game): orders of units that are not in
  /// [state], or not of a human player, are left out.
  void restore(Map<String, AutoOrder> orders, GameState state) {
    _orders.clear();
    _done.clear();
    _risky.clear();
    _own.clear();
    _stuck.clear();
    _stops.clear();
    _ignore.clear();
    _routes.clear();
    _waiting.clear();
    _explore.clear();
    _harvest.clear();
    _posted.clear();
    _resumeAfter = null;
    final ids = orders.keys.toList()..sort();
    for (final id in ids) {
      final unit = GameState.unitById(state.units, id);
      final order = orders[id]!;
      if (unit == null || !state.isHumanPlayer(unit.ownerID)) continue;
      if (order.isExplore) {
        if (!AutoExploreService.modesFor(unit).contains(order.explore) || AutoExploreService.offerFor(unit) == ExploreOffer.no) continue;
      } else if (order.isTravel) {
        if (unit.isAir || (order.boat == null && !order.assault && !AutoTravelService.canStandOn(state, unit, order.destination!))) continue;
      } else if (!AutoHarvestService.resourcesOf(unit).contains(order.resource)) {
        continue;
      }
      _orders[id] = order;
    }
    notifyListeners();
  }

  /// To be called on every change of the game state. Removes the orders of
  /// units that are gone or changed hands, removes the order of a unit the
  /// player moved or commanded by hand, and carries out the orders when a new
  /// turn of a human player begins.
  void observe(GameState? before, GameState next) {
    if (before == null) return;
    _followShips(next);
    final own = _running || _own.contains(next);
    if (_posted.isNotEmpty) _releaseChanged(before, next, own: own);
    if (_orders.isNotEmpty) {
      final notices = <AutoNotice>[];
      // Units that left a march, told once per march: (lost, captured, by hand).
      final left = <String, List<int>>{};
      final ids = _orders.keys.toList()..sort();
      for (final id in ids) {
        final was = GameState.unitById(before.units, id);
        final now = GameState.unitById(next.units, id);
        final unit = was ?? now;
        final name = unit == null ? tr('autoHarvestNotes:unitFallback') : unitNameIn(null, read(), unit);
        final group = _orders[id]?.group;
        void leave(int why) => (left[group!] ??= [0, 0, 0])[why]++;
        if (now == null) {
          _orders.remove(id);
          if (group != null) {
            leave(0);
          } else if (was != null) {
            notices.add(AutoNotice(id, AutoNoticeKind.removed, tr('autoHarvestNotes:lostRemoved', args: {'name': name})));
          }
        } else if (was != null && now.ownerID != was.ownerID) {
          _orders.remove(id);
          if (group != null) {
            leave(1);
          } else {
            notices.add(AutoNotice(id, AutoNoticeKind.removed, tr('autoHarvestNotes:capturedRemoved', args: {'name': name})));
          }
        } else if (!next.isHumanPlayer(now.ownerID)) {
          _orders.remove(id);
        } else if (!own &&
            was != null &&
            next.turn == before.turn &&
            (now.position != was.position || now.actionsLeft < was.actionsLeft)) {
          // Manual control wins.
          final build = _orders.remove(id)?.build;
          _handsOff.add(id);
          _waiting.remove(id);
          if (group != null) {
            leave(2);
          } else {
            notices.add(AutoNotice(
                id,
                AutoNoticeKind.cancelled,
                build == null
                    ? tr('autoHarvestNotes:handOffOff', args: {'name': name})
                    : tr('autoHarvestNotes:handOffBuild', args: {'name': name})));
          }
        }
      }
      for (final e in left.entries) {
        final rest = _orders.values.where((o) => o.group == e.key).length;
        if (rest == 0) _forgetMarch(e.key);
        final [lost, captured, byHand] = e.value;
        final parts = [
          if (lost > 0) tr('autoHarvestNotes:marchLost', args: {'count': lost}),
          if (captured > 0) tr('autoHarvestNotes:marchCaptured', args: {'count': captured}),
          if (byHand > 0) tr('autoHarvestNotes:marchByHand', args: {'count': byHand}),
        ];
        final what = rest == 0 ? tr('autoHarvestNotes:marchEnded') : tr('autoHarvestNotes:marchOn', args: {'count': rest});
        notices.add(AutoNotice(
            '', AutoNoticeKind.cancelled, tr('autoHarvestNotes:marchNotice', args: {'parts': parts.join(', '), 'what': what})));
      }
      if (notices.isNotEmpty || left.isNotEmpty) {
        notifyListeners();
        onNotices?.call(notices);
      }
    }
    if (own) return;
    // Workers trained during the turn start at once.
    if (_autopilot.isOn &&
        next.turn == before.turn &&
        next.currentPlayerId == before.currentPlayerId &&
        next.isHumanPlayer(next.currentPlayerId) &&
        !next.isGameOver &&
        next.units.length > before.units.length) {
      final known = {for (final u in before.units) u.id};
      final fresh = {
        for (final u in next.units)
          if (u.ownerID == next.currentPlayerId && !known.contains(u.id)) u.id,
      };
      if (fresh.isNotEmpty) _schedule(() => _startNew(next.currentPlayerId, fresh));
    }
    // A new turn of a human player: the units have their actions back.
    final player = next.currentPlayerId;
    final newTurn = next.turn != before.turn || player != before.currentPlayerId;
    if (newTurn && (_orders.isNotEmpty || _autopilot.isOn) && next.isHumanPlayer(player) && !next.isGameOver) {
      final key = (next.turn, player);
      if (!deferTurn && _done.add(key)) _schedule(() => _runUnits(player));
    }
  }

  /// The conductor's step for this area at the start of a turn.
  void startTurn(String playerId) {
    final state = read();
    if (!(_orders.isNotEmpty || _autopilot.isOn) || !state.isHumanPlayer(playerId) || state.isGameOver) return;
    if (_done.add((state.turn, playerId))) _runUnits(playerId);
  }

  /// Carries out the orders of [playerId] now (normally done by [observe] at
  /// the start of a turn).
  void runTurn() {
    final state = read();
    _done.add((state.turn, state.currentPlayerId));
    _runUnits(state.currentPlayerId);
  }

  void _runUnits(String playerId, {String? only, String? onlyGroup, Set<String>? these}) {
    if (_running) return;
    final start = read();
    // The player's turn only, and never for an AI player.
    if (start.currentPlayerId != playerId || !start.isHumanPlayer(playerId) || start.isGameOver) return;
    _running = true;
    _own.clear();
    final notices = <AutoNotice>[];
    var changed = false;
    try {
      if (only == null && onlyGroup == null && these == null) {
        _harvest.keepOnly({
          for (final e in _orders.entries)
            if (e.value.isHarvest) e.key,
        });
        _adopt(start, playerId, notices: notices);
      }
      // In the order of their ids, starting after the unit the last round
      // stopped at: with more orders than one turn plans for, every unit
      // gets its turn (not always the same first ones).
      final all = <String>{
        for (final u in start.units)
          if (u.ownerID == playerId &&
              _orders.containsKey(u.id) &&
              (only == null || u.id == only) &&
              (these == null || these.contains(u.id)) &&
              (onlyGroup == null || _orders[u.id]!.group == onlyGroup))
            u.id,
      }.toList()
        ..sort();
      final whole = only == null && onlyGroup == null && these == null;
      final after = whole ? _resumeAfter : null;
      final from = after == null ? 0 : all.indexWhere((id) => id.compareTo(after) > 0);
      final ids = from <= 0 ? all : [...all.sublist(from), ...all.sublist(0, from)];
      final marched = <String>{};
      // Units that reached their rally point in this run, by the point: told once per point.
      final rallied = <Position, List<String>>{};
      var count = 0;
      String? last;
      var cut = false;
      // What the attack orders of this run did, by the building: told once for all of them.
      final assaults = <Position, (GameState, List<String>)>{};
      // Targets said to be gone, or destroyed in this run: the others for them end without a word of their own.
      final gone = <Position>{};
      for (final id in ids) {
        final order = _orders[id];
        if (order == null) continue;
        final group = order.group;
        final before = read();
        if (group != null) {
          // A march is planned as one: it counts once, if any of it can act.
          if (!marched.add(group)) continue;
          final acts = _orders.entries.any((e) =>
              e.value.group == group && (GameState.unitById(before.units, e.key)?.canAct ?? false));
          if (acts) {
            if (count >= maxUnitsPerTurn) {
              cut = true;
              break;
            }
            count++;
          }
          last = id;
          if (_runMarch(playerId, group, notices, fresh: whole)) changed = true;
          continue;
        }
        // Only units that can still act cost a search; the others are only
        // checked (arrived, gone).
        if (GameState.unitById(before.units, id)?.canAct ?? false) {
          if (count >= maxUnitsPerTurn) {
            cut = true;
            break;
          }
          count++;
        }
        last = id;
        if (order.assault && gone.contains(order.destination)) {
          _orders.remove(id);
          _routes.forget(id);
          changed = true;
          continue;
        }
        final spendable = _spendable(before, playerId, id, order);
        final plan = order.isExplore
            ? AutoExploreService.planUnit(before, playerId, id, order,
                seen: seen,
                memory: _explore,
                routes: _routes,
                claimed: {
                  for (final e in _explore.targets.entries)
                    if (e.key != id) e.value,
                })
            : order.isTravel
                ? AutoTravelService.planUnit(spendable, playerId, id, order, routes: _routes)
                : AutoHarvestService.planUnit(before, playerId, id, order, seen: seen, memory: _harvest);
        for (final n in plan.notices) {
          if (order.rally && n.kind == AutoNoticeKind.arrived) continue;
          // Waiting for resources is told once.
          if (n.kind == AutoNoticeKind.waitingToBuild && !_waiting.add(n.unitId)) continue;
          // (several attackers with one name say it once)
          if (n.kind == AutoNoticeKind.tooRisky && notices.any((o) => o.kind == n.kind && o.text == n.text)) continue;
          notices.add(_whyWaiting(n, before, spendable, order));
        }
        if (order.assault) {
          plan.notices.any((n) => n.kind == AutoNoticeKind.tooRisky) ? _risky.add(id) : _risky.remove(id);
        }
        if (order.assault && plan.dropped.contains(id) && before.getBuildingAt(order.destination!) == null) gone.add(order.destination!);
        // Marked as waiting before its last step: whoever sees that step must not take it for the player's (the order is
        // dropped first).
        final rallies = order.rally &&
            plan.dropped.contains(id) &&
            GameState.unitById(plan.after.units, id)?.position == order.destination;
        if (rallies) _posted.add(id);
        if (plan.dropped.isNotEmpty) {
          _orders.removeWhere((k, _) => plan.dropped.contains(k));
          for (final k in plan.dropped) {
            _stuck.remove(k);
            _routes.forget(k);
            _waiting.remove(k);
          }
          changed = true;
        }
        _acting = id;
        for (final step in plan.steps) {
          final result = dispatch(step.command);
          if (!result.ok) break; // the game said no: drop the rest of this unit's steps, keep the order
          _own.add(result.state);
        }
        _acting = null;
        if (order.assault) {
          final at = order.destination!;
          final was = before.getBuildingAt(at);
          final now = read().getBuildingAt(at);
          // Only who acted on a building that was still the enemy's: it struck, or its walk took it.
          if (was != null &&
              was.ownerID != playerId &&
              (plan.steps.any((s) => s.command is Attack) || plan.steps.isNotEmpty && now?.ownerID == playerId)) {
            assaults.putIfAbsent(at, () => (before, <String>[])).$2.add(id);
            if (now == null) gone.add(at);
          }
        }
        if (rallies) {
          if (GameState.unitById(read().units, id)?.position == order.destination) {
            (rallied[order.destination!] ??= []).add(id);
          } else {
            _posted.remove(id);
          }
          changed = true;
        }
        if (order.isTravel && _orders.containsKey(id) && only == null && these == null) {
          if (plan.notices.any((n) => n.kind == AutoNoticeKind.blocked)) {
            final turns = (_stuck[id] ?? 0) + 1;
            _stuck[id] = turns;
            if (turns >= AutoTravelService.maxStuckTurns) {
              _orders.remove(id);
              _stuck.remove(id);
              changed = true;
              final unit = GameState.unitById(read().units, id);
              final name = unit == null ? tr('autoHarvestNotes:unitFallback') : unitNameIn(null, read(), unit);
              notices.add(AutoNotice(id, AutoNoticeKind.removed, tr('autoHarvestNotes:stuckTravel', args: {'name': name})));
            }
          } else {
            _stuck.remove(id);
          }
        }
      }
      for (final e in assaults.entries) {
        final (was, attackers) = e.value;
        notices.add(AutoNotice(attackers.first, AutoNoticeKind.arrived, _assaultSummary(was, read(), e.key, attackers), at: e.key));
      }
      // Destroyed: who else was sent there is done too.
      for (final at in gone) {
        _orders.removeWhere((_, o) => o.assault && o.destination == at);
      }
      if (whole) _resumeAfter = cut ? last : null;
      for (final e in rallied.entries) {
        notices.add(AutoNotice(e.value.first, AutoNoticeKind.arrived,
            tr('rally:arrived', count: e.value.length), at: e.key));
      }
    } finally {
      _running = false;
      _acting = null;
    }
    if (changed) notifyListeners();
    if (notices.isNotEmpty) onNotices?.call(notices);
  }


  /// What the attack orders of [attackers] did to the building on [at] between [before] and [after], in the words of a direct attack.
  String _assaultSummary(GameState before, GameState after, Position at, List<String> attackers) {
    final was = before.getBuildingAt(at)!;
    final now = after.getBuildingAt(at);
    final units = [for (final id in attackers) ?GameState.unitById(before.units, id)];
    final types = {for (final u in units) u.type};
    final n = attackers.length;
    final who = types.length == 1
        ? tr('troopAttack:namedUnits', args: {'count': n, 'name': n == 1 ? types.single.nameIn(null) : types.single.nameIn(null, count: n)})
        : tr('troopAttack:unitsCount', count: n);
    final building = was.type.nameIn(null);
    // Units standing on the building are struck first: what happened to them, where the building is as it was.
    final enemies = [for (final u in before.units) if (u.position == at && u.ownerID == was.ownerID && !before.isEmbarked(u.id)) u];
    if (now != null && now.ownerID == was.ownerID && now.currentHealth >= was.currentHealth && enemies.isNotEmpty) {
      final left = [for (final u in enemies) ?GameState.unitById(after.units, u.id)];
      final kinds = {for (final u in enemies) u.type};
      final whom = enemies.length == 1
          ? tr('troopAttack:theUnit', args: {'name': enemies.single.type.nameIn(null)})
          : kinds.length == 1
              ? tr('troopAttack:namedUnits', args: {'count': enemies.length, 'name': kinds.single.nameIn(null, count: enemies.length)})
              : tr('troopAttack:countUnits', args: {'count': enemies.length});
      final health = enemies.fold<int>(0, (sum, u) => sum + u.currentHealth);
      final rest = left.fold<int>(0, (sum, u) => sum + u.currentHealth);
      final killed = <UnitType, int>{};
      for (final u in enemies) {
        if (!left.any((l) => l.id == u.id)) killed[u.type] = (killed[u.type] ?? 0) + 1;
      }
      final what = killed.isNotEmpty
          ? tr('troopAttack:destroyed', args: {
              'units': [for (final e in killed.entries) '${e.value} ${e.key.nameIn(null, count: e.value)}'].join(', ')
            })
          : rest < health
              ? tr('troopAttack:healthLoss', args: {'loss': health - rest, 'after': rest, 'max': enemies.fold<int>(0, (sum, u) => sum + u.maxHealth)})
              : tr('troopAttack:noEffect');
      return tr('troopAttack:summary', args: {'who': who, 'whom': whom, 'what': what});
    }
    final what = now == null
        ? tr('troopAttack:destroyedBuilding', args: {'building': building})
        : now.ownerID != was.ownerID
            ? tr('troopAttack:capturedBuilding', args: {'building': building})
            : now.currentHealth < was.currentHealth
                ? tr('troopAttack:healthLoss', args: {'loss': was.currentHealth - now.currentHealth, 'after': now.currentHealth, 'max': now.maxHealth})
                : tr('troopAttack:noEffect');
    return tr('troopAttack:summary', args: {'who': who, 'whom': tr('troopAttack:theBuilding', args: {'building': building}), 'what': what});
  }

  /// Whether the attack order of [unit] waits because the enemy's towers would destroy it (as the last run found).
  bool travelRisky(GameState state, Unit unit) {
    final order = orderOf(unit.id);
    return order != null && order.assault && !order.anyway && _risky.contains(unit.id);
  }

  final Set<String> _risky = {};

  /// Workers that came to the player during the turn (trained): they get
  /// their autopilot order at once and start with the actions they have.
  void _startNew(String playerId, Set<String> ids) {
    final state = read();
    if (_running || state.currentPlayerId != playerId || !state.isHumanPlayer(playerId) || state.isGameOver) return;
    final notices = <AutoNotice>[];
    final adopted = _adopt(state, playerId, only: ids, notices: notices);
    if (adopted.isEmpty) return;
    notifyListeners();
    for (final id in adopted) {
      _runUnits(playerId, only: id);
    }
    if (notices.isNotEmpty) onNotices?.call(notices);
  }

  /// Gives the workers without an order the order their type's autopilot says:
  /// harvest, or (in the mode "Build") walk to the nearest free site and build
  /// there. A worker sent to build waits at its site until the building can be
  /// paid for, then builds (it does not harvest meanwhile). A worker that finds
  /// no site stays where it is and is looked at again each turn. Workers the
  /// player took over, and workers with an order of their own, are left alone.
  /// Returns the workers that got an order.
  List<String> _adopt(GameState state, String playerId, {Set<String>? only, required List<AutoNotice> notices}) {
    if (!_autopilot.isOn || paused) return const [];
    // The sites other workers are on their way to.
    final claimed = <Position>{
      for (final o in _orders.values)
        if (o.build != null && o.destination != null) o.destination!,
    };
    final adopted = <String>[];
    // Per type: workers sent to build and workers that harvest.
    final built = <UnitType, int>{}, harvests = <UnitType, int>{};
    final ids = <String>[
      for (final u in state.units)
        if (u.ownerID == playerId && (only == null || only.contains(u.id))) u.id,
    ]..sort();
    for (final id in ids) {
      final unit = GameState.unitById(state.units, id);
      if (unit == null) continue;
      final mode = _autopilot.modeOf(unit.type);
      final resource = WorkerAutopilot.resourceFor(unit.type);
      if (mode == WorkerMode.off || resource == null) continue;
      if (_handsOff.contains(id) || state.isEmbarked(id) || ObjectiveLibrary.namedTagOf(state, id) != null) continue;
      if (_orders.containsKey(id)) continue; // an order of its own
      if (mode == WorkerMode.build) {
        final type = WorkerAutopilot.buildingFor(unit.type)!;
        if (!ResearchRules.canBuild(state, playerId, type)) continue;
        final site = AutoWorkerService.site(state, playerId, unit, type, claimed, seen: seen);
        if (site == null || (site != unit.position && AutoTravelService.check(state, unit, site) != null)) continue;
        claimed.add(site);
        _replace(id, AutoOrder.travel(site, build: type, auto: true));
        _routes.forget(id);
        _harvest.forget(id);
        adopted.add(id);
        built[unit.type] = (built[unit.type] ?? 0) + 1;
        continue;
      }
      _orders[id] = AutoOrder(resource, auto: true);
      _posted.remove(id);
      adopted.add(id);
      harvests[unit.type] = (harvests[unit.type] ?? 0) + 1;
    }
    if (adopted.isNotEmpty) {
      // Always the plural, as the sentences are written.
      String plural(UnitType t) => inSentence(null, t.nameIn(null, count: 2));
      String site(UnitType t) => inSentence(
          null,
          switch (t) {
            UnitType.farmer => BuildingType.farm,
            UnitType.lumberjack => BuildingType.lumberCamp,
            _ => BuildingType.mine,
          }
              .nameIn(null, count: 2));
      final parts = [
        for (final t in WorkerAutopilot.types) ...[
          if ((built[t] ?? 0) > 0)
            tr('autoHarvestNotes:builderOnWay', args: {'count': built[t]!, 'units': plural(t), 'site': site(t)}),
          if ((harvests[t] ?? 0) > 0) tr('autoHarvestNotes:builderHarvest', args: {'count': harvests[t]!, 'units': plural(t)}),
        ],
      ];
      notices.add(AutoNotice('', AutoNoticeKind.autopilot, tr('autoHarvestNotes:autopilotNotice', args: {'parts': parts.join(', ')})));
    }
    return adopted;
  }

  /// Carries out the march [group] for this turn. [fresh]: a new turn (a
  /// stop of the last turn is looked at again; a march that gets no closer
  /// for [AutoTravelService.maxStuckTurns] turns is given up). True when
  /// orders changed.
  bool _runMarch(String playerId, String group, List<AutoNotice> notices, {required bool fresh}) {
    if (fresh) _stops.remove(group);
    if (_stops.containsKey(group)) return false; // waits for the player
    final ids = [
      for (final e in _orders.entries)
        if (e.value.group == group) e.key
    ]..sort();
    if (ids.isEmpty) return false;
    final goal = _orders[ids.first]!.destination!;
    final plan = MarchService.plan(read(), playerId, ids, goal, ignore: _ignore[group] ?? const {}, routes: _routes);
    var changed = false;
    for (final id in plan.gone) {
      changed |= _orders.remove(id) != null;
    }
    final stop = plan.stop;
    if (stop != null) {
      _stops[group] = stop;
      notices.add(AutoNotice(ids.first, AutoNoticeKind.enemyNear, stop.text));
      changed = true;
    }
    for (final step in plan.steps) {
      final result = dispatch(step.command);
      // The game said no: the others still go.
      if (result.ok) _own.add(result.state);
    }
    final now = read();
    for (final id in ids) {
      if (GameState.unitById(now.units, id)?.position == goal) {
        _orders.remove(id);
        _routes.forget(id);
        changed = true;
      }
    }
    final notice = plan.notice;
    if (notice != null && (notice.kind != AutoNoticeKind.blocked || fresh)) notices.add(notice);
    if (stop == null && fresh) {
      if (plan.blocked) {
        final turns = (_stuck[group] ?? 0) + 1;
        _stuck[group] = turns;
        if (turns >= AutoTravelService.maxStuckTurns) {
          final name = armyName([
            for (final id in ids)
              ?GameState.unitById(now.units, id),
          ], now);
          _orders.removeWhere((_, o) => o.group == group);
          notices.add(AutoNotice(ids.first, AutoNoticeKind.removed, tr('autoHarvestNotes:marchStuck', args: {'name': name})));
          changed = true;
        }
      } else {
        _stuck.remove(group);
      }
    }
    if (!_orders.values.any((o) => o.group == group)) _forgetMarch(group);
    return changed;
  }
}

/// What [AutoHarvestRunner.setMarch] did.
class MarchStart {
  /// The new march (null: none was started).
  final String? group;

  /// How many units march.
  final int units;

  /// Where they go: the tile tapped, or the free tile next to an enemy
  /// building tapped (null: no tile).
  final Position? destination;

  /// Why no unit (or not every unit) could march, if so.
  final TravelRefusal? refused;

  const MarchStart(this.group, this.units, this.destination, this.refused, {this.attacking = const []});

  /// The units given an order to attack the building there instead of a march.
  final List<String> attacking;
}
