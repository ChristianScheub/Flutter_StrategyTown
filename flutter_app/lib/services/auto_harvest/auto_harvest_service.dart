import 'march_service.dart';
import 'package:game_core/game_core.dart';

import 'auto_order.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';

/// What happened to an order, for a short message to the player.
enum AutoNoticeKind {
  /// The tile ran empty (or held nothing): the unit walks to the next one.
  walking,

  /// Nothing of the resource is in reach: the unit waits this turn.
  waiting,

  /// An enemy is close: the order is paused for this turn.
  enemyNear,

  /// An attack order waits: the enemy's towers would destroy the unit.
  tooRisky,

  /// The unit could not take a step toward the resource this turn.
  blocked,

  /// The unit is gone or no longer the player's: the order was removed.
  removed,

  /// The player commanded the unit by hand: the order was removed.
  cancelled,

  /// A travelling unit reached its destination: the order is done.
  arrived,

  /// A travelling unit built the building of its order on arrival.
  built,

  /// A travelling unit is at its destination but the player cannot pay for
  /// the building yet: it waits there.
  waitingToBuild,

  /// A travelling unit could not build the building of its order on arrival
  /// (the tile does not allow it any more): the order is done.
  buildFailed,

  /// An exploring unit came upon a city of another player.
  found,

  /// An exploring unit has seen all it can reach: the order is over.
  finished,

  /// The auto-upgrade raised buildings at the start of the round.
  upgraded,

  /// The auto-upgrade did nothing this round (the text says why).
  upgradeIdle,

  /// The worker autopilot gave orders to workers this round.
  autopilot,

  /// The research autopilot started research this round.
  research,

  /// The architects built or sent an architect.
  architect,

  /// The training queue trained units.
  training,

  /// The repair autopilot set buildings to repair themselves.
  repair,

  /// The rotation sent wounded fighters to heal or back to their place.
  rotation,

  /// The settler autopilot walked a settler or founded a city.
  settling,

  /// A settler of the autopilot waits because enemies are in reach of its way.
  settlerWaits,
}

class AutoNotice {
  final String unitId;
  final AutoNoticeKind kind;
  final String text;

  /// The unit waits because every field already has its workers (the round report leaves that out).
  final bool everyFieldTaken;

  /// Where it happened, for a unit that is gone (else the unit's own place).
  final Position? at;

  const AutoNotice(this.unitId, this.kind, this.text, {this.everyFieldTaken = false, this.at});

  @override
  String toString() => text;
}

/// One command of the plan and the unit it is for.
class AutoStep {
  final String unitId;
  final GameCommand command;

  const AutoStep(this.unitId, this.command);

  @override
  String toString() => switch (command) {
        MoveUnit c => 'move $unitId -> (${c.target.x},${c.target.y})',
        Harvest _ => 'harvest $unitId',
        _ => '${command.type} $unitId',
      };
}

/// What one unit (or all units) should do this turn.
class AutoPlan {
  /// The commands, in the order they are to be given.
  final List<AutoStep> steps;

  /// Messages for the player.
  final List<AutoNotice> notices;

  /// Orders to remove: the unit is gone, belongs to someone else now, or
  /// cannot harvest the resource.
  final Set<String> dropped;

  const AutoPlan(this.steps, this.notices, this.dropped);

  List<GameCommand> get commands => [for (final s in steps) s.command];
}

/// Plans the standing "auto-harvest" orders of the human player.
///
/// Pure: the game state is only read, and the plan is worked out by asking the
/// game's own rules what each command would do (the rules return a new state
/// and change nothing), so the commands are exactly those a player could give
/// by hand. The same state and orders always give the same plan.
class AutoHarvestService {
  AutoHarvestService._();

  /// How far (in steps) the unit looks for the next tile with its resource.
  static const int searchRadius = 12;

  /// When nothing free lies within [searchRadius] the unit looks farther, ring
  /// by ring, up to the last of these (steps): a long walk is better than
  /// waiting. Only tiles the player has seen count.
  static const List<int> searchRadii = [searchRadius, 24, 40, 64];

  /// An enemy fighter this close (in tiles) pauses the order.
  static const int dangerRadius = 3;

  /// Tiles this close to one of the player's own buildings count as "home":
  /// a tile farther away is treated as [awayPenalty] steps farther.
  static const int homeRadius = 4;
  static const int awayPenalty = 3;

  /// At most this many commands more than the unit has action points.
  static const int extraSteps = 8;

  /// At most this many units (that can still act) are planned for in one
  /// turn: a brake for huge armies, not a limit one meets in play. A turn
  /// with 500 orders takes some 50 ms once the long routes are known (about
  /// a second on the turn they are first worked out). Beyond it the next
  /// turn goes on with the units left out.
  static const int maxUnitsPerTurn = 1000;

  /// The resources [unit] can harvest by itself on land, asked of the unit's
  /// own harvesting capability (boats and aircraft are not covered).
  static List<ResourceType> resourcesOf(Unit unit) {
    if (unit is! HarvesterUnit || unit.isNaval || unit.isAir) return const [];
    final harvester = unit as HarvesterUnit;
    return [
      for (final type in ResourceType.values)
        if (harvester.getHarvestAmount(type) > 0) type,
    ];
  }

  /// Whether [unit] can be given an auto-harvest order at all.
  static bool supports(Unit unit) => resourcesOf(unit).isNotEmpty;

  /// The resource an order starts with: stone for a unit that can harvest it
  /// (a miner), else the first one the unit can harvest.
  static ResourceType? defaultResource(Unit unit) {
    final types = resourcesOf(unit);
    if (types.isEmpty) return null;
    return types.contains(ResourceType.stone) ? ResourceType.stone : types.first;
  }

  /// The plan for every unit of [playerId] with an order, one unit after the
  /// other (in the order of the game's unit list), each planned on the state
  /// the units before it leave behind.
  ///
  /// Only units owned by [playerId] are ever planned for, and only when
  /// [playerId] is a human player. [seen] limits the targets to tiles the
  /// player has seen (null: all).
  static AutoPlan planTurn(GameState state, String playerId, Map<String, AutoOrder> orders,
      {bool Function(Position)? seen, HarvestMemory? memory}) {
    memory ??= HarvestMemory();
    final steps = <AutoStep>[];
    final notices = <AutoNotice>[];
    final dropped = <String>{};
    if (orders.isEmpty) return AutoPlan(steps, notices, dropped);
    final human = state.isHumanPlayer(playerId);
    final present = <String>{};
    var s = state;
    var planned = 0;
    for (final unit in state.units) {
      final order = orders[unit.id];
      if (order == null || !present.add(unit.id)) continue;
      if (!order.isHarvest) continue; // a travel order: see AutoTravelService
      if (unit.ownerID != playerId) continue; // another player's unit: not ours to touch
      if (!human) continue;
      // (an older save may hold an order of a unit the mission needs: it works for nobody)
      if (!resourcesOf(unit).contains(order.resource) || ObjectiveLibrary.namedTagOf(state, unit.id) != null) {
        dropped.add(unit.id);
        continue;
      }
      if (planned++ >= maxUnitsPerTurn) break;
      final plan = planUnit(s, playerId, unit.id, order, seen: seen, memory: memory);
      steps.addAll(plan.steps);
      notices.addAll(plan.notices);
      dropped.addAll(plan.dropped);
      s = plan.after;
    }
    // Orders of units that no longer exist.
    final owners = {for (final u in state.units) u.id: u.ownerID};
    for (final id in orders.keys.toList()..sort()) {
      if (!owners.containsKey(id)) dropped.add(id);
    }
    return AutoPlan(steps, notices, dropped);
  }

  /// The commands for one unit this turn, and the state they lead to.
  static UnitPlan planUnit(GameState state, String playerId, String unitId, AutoOrder order,
      {bool Function(Position)? seen, HarvestMemory? memory}) {
    final steps = <AutoStep>[];
    final notices = <AutoNotice>[];
    final start = GameState.unitById(state.units, unitId);
    if (start == null || start.ownerID != playerId || !state.isHumanPlayer(playerId)) {
      return UnitPlan(steps, notices, {if (start == null || start.ownerID != playerId) unitId}, state);
    }
    final resource = order.resource;
    if (resource == null) return UnitPlan(steps, notices, const {}, state);
    if (!resourcesOf(start).contains(resource)) {
      return UnitPlan(steps, notices, {unitId}, state);
    }
    final name = start.type.nameIn(null);
    if (!start.canAct || state.isEmbarked(unitId)) return UnitPlan(steps, notices, const {}, state);
    if (_enemyWithin(state, playerId, start.position, dangerRadius)) {
      notices.add(AutoNotice(unitId, AutoNoticeKind.enemyNear, tr('autoHarvestNotes:enemyStays', args: {'name': name})));
      return UnitPlan(steps, notices, const {}, state);
    }

    var s = state;
    final limit = start.actionsLeft + extraSteps;
    var told = false;
    while (steps.length < limit) {
      final unit = GameState.unitById(s.units, unitId);
      if (unit == null || !unit.canAct) break;
      final tile = s.map.getTile(unit.position);
      if (_harvestableHere(unit, tile, resource)) {
        memory?.assign(unitId, unit.position);
        final r = HarvestRules.harvest(s, playerId, unitId);
        if (!r.ok) break;
        steps.add(AutoStep(unitId, Harvest(playerId, unitId)));
        s = r.state;
        continue;
      }
      final target = _target(s, playerId, unit, resource, seen, memory);
      if (target.position == null) {
        memory?.forget(unitId);
        if (steps.isEmpty || steps.last.command is! MoveUnit) {
          notices.add(target.threatened
              ? AutoNotice(unitId, AutoNoticeKind.enemyNear, tr('autoHarvestNotes:enemyStays', args: {'name': name}))
              : AutoNotice(
                  unitId,
                  AutoNoticeKind.waiting,
                  target.full
                      ? tr('autoHarvestNotes:waitingEvery',
                          args: {'name': name, 'place': _place(resource), 'steps': searchRadii.last})
                      : tr('autoHarvestNotes:waitingNone', args: {'name': name, 'resource': resource.wordIn(null)}),
                  everyFieldTaken: target.full));
        }
        break;
      }
      memory?.assign(unitId, target.position!);
      final dest = _stepToward(s, unit, target.position!);
      if (dest == null || dest == unit.position) {
        notices.add(AutoNotice(unitId, AutoNoticeKind.blocked, tr('autoHarvestNotes:blockedWay', args: {'name': name})));
        break;
      }
      if (_enemyWithin(s, playerId, dest, dangerRadius)) {
        notices.add(AutoNotice(unitId, AutoNoticeKind.enemyNear, tr('autoHarvestNotes:enemyStays', args: {'name': name})));
        break;
      }
      final r = MovementRules.moveUnit(s, playerId, unitId, dest);
      if (!r.ok) break;
      if (!told) {
        told = true;
        final emptied = steps.isNotEmpty || tile.resourceType == null && _placeOf(resource, tile);
        notices.add(AutoNotice(
            unitId,
            AutoNoticeKind.walking,
            emptied
                ? tr('autoHarvestNotes:placeEmpty', args: {'name': name, 'place': _place(resource)})
                : tr('autoHarvestNotes:walkingNext', args: {'name': name, 'place': _place(resource)})));
      }
      steps.add(AutoStep(unitId, MoveUnit(playerId, unitId, dest)));
      s = r.state;
    }
    return UnitPlan(steps, notices, const {}, s);
  }

  /// Whether [unit] can harvest [resource] on [tile]: the same checks the
  /// harvest rule makes.
  static bool _harvestableHere(Unit unit, Tile tile, ResourceType resource) =>
      unit is HarvesterUnit &&
      tile.resourceType == resource &&
      tile.resourceAmount > 0 &&
      (unit as HarvesterUnit).canHarvest(resource, tile);

  /// The nearest tile with [resource] that [unit] can reach and harvest on,
  /// by real path length (tiles away from home count as farther), ties by
  /// (y, x). `threatened` tells whether tiles were left out only because an
  /// enemy is close to them.
  static ({Position? position, bool threatened, bool full}) _target(
      GameState s, String playerId, Unit unit, ResourceType resource, bool Function(Position)? seen,
      [HarvestMemory? memory]) {
    var threatened = false, full = false;
    for (final radius in searchRadii) {
      final t = _targetWithin(s, playerId, unit, resource, seen, memory, radius);
      if (t.position != null) return t;
      threatened |= t.threatened;
      full |= t.full;
    }
    return (position: null, threatened: threatened, full: full);
  }

  static ({Position? position, bool threatened, bool full}) _targetWithin(
      GameState s, String playerId, Unit unit, ResourceType resource, bool Function(Position)? seen,
      HarvestMemory? memory, int radius) {
    // The same search the map uses to show where a unit can go: walls,
    // water, foreign buildings and hostile units are respected.
    final reach = PathFinder.reachableSteps(s, unit, radius);
    final home = [
      for (final b in s.buildings)
        if (b.ownerID == playerId) b.position,
    ];
    final enemies = _enemies(s, playerId);
    final candidates = <(int, int, int)>[]; // (score, y, x)
    var threatened = false;
    var full = false;
    final kept = memory?.targetOf(unit.id);
    Position? keptOk;
    for (final entry in reach.entries) {
      final p = entry.key;
      if (p == unit.position) continue;
      final tile = s.map.getTile(p);
      if (!_harvestableHere(unit, tile, resource)) continue;
      if (seen != null && !seen(p)) continue;
      if (PathFinder.blocked(s, unit, p)) continue;
      if (inEnemyReach(p, enemies, state: s, viewer: playerId)) {
        threatened = true;
        continue;
      }
      // The units agree: a tile takes only as many workers as its stock feeds.
      if (memory != null && memory.claimsOn(p, except: unit.id) >= _room(unit, tile, resource)) {
        full = true;
        continue;
      }
      if (p == kept) keptOk = p;
      final atHome = home.any((h) => h.manhattanDistance(p) <= homeRadius);
      candidates.add((entry.value + (atHome ? 0 : awayPenalty), p.y, p.x));
    }
    if (candidates.isEmpty) return (position: null, threatened: threatened, full: full);
    // A unit keeps the tile it chose as long as it is still good.
    if (keptOk != null) return (position: keptOk, threatened: false, full: false);
    candidates.sortSame((a, b) {
      final byScore = a.$1.compareTo(b.$1);
      if (byScore != 0) return byScore;
      final byY = a.$2.compareTo(b.$2);
      return byY != 0 ? byY : a.$3.compareTo(b.$3);
    });
    final best = candidates.first;
    return (position: Position(x: best.$3, y: best.$2), threatened: false, full: false);
  }

  /// How many workers [tile] can feed in one round: its stock over what one
  /// unit takes in a round (all its actions on it), at least one.
  static int _room(Unit unit, Tile tile, ResourceType resource) {
    final per = (unit as HarvesterUnit).getHarvestAmount(resource) * (unit.maxActions < 1 ? 1 : unit.maxActions);
    if (per <= 0) return 1;
    final n = (tile.resourceAmount + per - 1) ~/ per;
    return n < 1 ? 1 : n;
  }

  /// The farthest tile on the way to [target] that [unit] can move to this
  /// turn (as the move rule checks it), or null if there is no way.
  static Position? _stepToward(GameState s, Unit unit, Position target) {
    final route = PathFinder.path(s, unit, target, maxNodes: 2 * searchRadii.last * (searchRadii.last + 1) + 1);
    if (route == null || route.isEmpty) return null;
    final reach = PathFinder.reachable(s, unit, unit.actionsLeft);
    for (var i = route.length - 1; i >= 0; i--) {
      final p = route[i];
      final cost = reach[p];
      if (cost == null || cost > unit.actionsLeft) continue;
      if (unit.position.manhattanDistance(p) > MovementRules.maxReach(s, unit)) continue;
      if (PathFinder.blocked(s, unit, p)) continue;
      if (!s.map.getTile(p).isWalkable && !s.hasDamAt(p)) continue;
      return p;
    }
    return null;
  }

  /// The fighting units of players [playerId] is at war with.
  static List<Unit> enemiesOf(GameState s, String playerId) => _enemies(s, playerId);

  static List<Unit> _enemies(GameState s, String playerId) => [
        for (final u in s.units)
          if (u.ownerID != playerId && u.isCombatUnit && DiplomacyRules.atWar(s, playerId, u.ownerID)) u,
      ];

  static bool _enemyWithin(GameState s, String playerId, Position p, int radius) =>
      _enemies(s, playerId).any((e) => e.position.manhattanDistance(p) <= radius);

  /// Whether one of [enemies] could reach and attack [p] in its next turn, or
  /// stands within [dangerRadius] of it.
  static bool inEnemyReach(Position p, List<Unit> enemies, {GameState? state, String? viewer, Set<String>? visibleRivals}) {
    final visible = visibleRivals ??
        (state == null || viewer == null || enemies.isEmpty ? null : EraRules.visibleRivals(state, viewer));
    for (final e in enemies) {
      final range = e.combatCapability?.attackRange ?? 1;
      final stride = state == null || viewer == null
          ? 1
          : MovementRules.observedStride(state, viewer, e, visibleRivals: visible);
      if (e.position.manhattanDistance(p) <= dangerRadius) return true;
      if (MarchService.canCover(state, e, p, tiles: e.maxActions * stride, range: range)) return true;
    }
    return false;
  }

  /// Whether [tile] is the kind of place [resource] is found on (a forest for
  /// wood): used only to word the message.
  static bool _placeOf(ResourceType resource, Tile tile) => switch (resource) {
        ResourceType.wood => tile.type == TileType.forest,
        ResourceType.iron => tile.type == TileType.mountain,
        ResourceType.stone || ResourceType.food => false, // found on open grass
      };

  static String _place(ResourceType resource) => switch (resource) {
        ResourceType.wood => tr('autoHarvestNotes:placeWood'),
        ResourceType.stone => tr('autoHarvestNotes:placeStone'),
        ResourceType.iron => tr('autoHarvestNotes:placeIron'),
        ResourceType.food => tr('autoHarvestNotes:placeFood'),
      };
}

/// Which tile each harvesting unit has chosen, kept between turns (in memory
/// only: after loading a game the units choose again). The units agree on it:
/// a tile only takes as many units as its stock can feed, so twenty farmers
/// that start on one spot spread over the fields instead of piling up on the
/// nearest one.
class HarvestMemory {
  final Map<String, Position> _target = {};
  final Map<Position, int> _count = {};

  /// The tiles the units have chosen, by unit id (read only).
  Map<String, Position> get targets => Map.unmodifiable(_target);

  /// The tile [unitId] has chosen (null: none).
  Position? targetOf(String unitId) => _target[unitId];

  /// How many units other than [unitId] have chosen [p].
  int claimsOn(Position p, {String? except}) {
    final n = _count[p] ?? 0;
    return except != null && _target[except] == p ? n - 1 : n;
  }

  void assign(String unitId, Position p) {
    if (_target[unitId] == p) return;
    forget(unitId);
    _target[unitId] = p;
    _count[p] = (_count[p] ?? 0) + 1;
  }

  void forget(String unitId) {
    final old = _target.remove(unitId);
    if (old == null) return;
    final n = (_count[old] ?? 1) - 1;
    if (n <= 0) {
      _count.remove(old);
    } else {
      _count[old] = n;
    }
  }

  /// Forgets every unit that is not in [ids].
  void keepOnly(Set<String> ids) {
    for (final id in _target.keys.where((k) => !ids.contains(k)).toList()) {
      forget(id);
    }
  }

  void clear() {
    _target.clear();
    _count.clear();
  }

  int get length => _target.length;
}

/// The plan for one unit.
class UnitPlan extends AutoPlan {
  /// The state after the commands.
  final GameState after;

  const UnitPlan(super.steps, super.notices, super.dropped, this.after);
}
