import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../utils/unit_names.dart';
import '../hud/building_fall.dart';
import '../../l10n/engine_texts.dart';
import '../hud/combat_3d.dart' show Clash;

export '../../utils/unit_names.dart' show troopName;

/// A troop: the units of one player and one kind standing on one tile.
///
/// Troops exist only in the interface. The game knows single units, and a
/// troop's orders are given as the game's own single-unit commands, one per
/// unit, in a fixed order. So the rules, the recorded game and the computer
/// players are the same as before.
class Troop {
  final Position at;
  final UnitType type;
  final String owner;

  /// The units, the one that leads first: those that can still act, those
  /// with the most actions left and the most health before the others.
  final List<Unit> units;

  const Troop._(this.at, this.type, this.owner, this.units);

  /// The troop of [owner]'s [type] units on [at] (empty when there are none).
  factory Troop.of(GameState state, Position at, UnitType type, String owner) {
    final units = [
      for (final i in CombatRules.unitPlacesAt(state.units, at.x, at.y) ?? const <int>[])
        if (state.units[i] case final u when u.ownerID == owner && u.type == type && !state.isEmbarked(u.id)) u,
    ];
    units.sort(_leadFirst);
    return Troop._(at, type, owner, List.unmodifiable(units));
  }

  /// The troops of [owner] on [at]: one for each kind of unit, the largest
  /// first.
  static List<Troop> allAt(GameState state, Position at, String owner) {
    final types = <UnitType>{
      for (final i in CombatRules.unitPlacesAt(state.units, at.x, at.y) ?? const <int>[])
        if (state.units[i] case final u when u.ownerID == owner && !state.isEmbarked(u.id)) u.type,
    };
    final troops = [for (final t in types) Troop.of(state, at, t, owner)];
    troops.sort((a, b) => b.size.compareTo(a.size));
    return troops;
  }

  static int _leadFirst(Unit a, Unit b) {
    final act = (b.canAct ? 1 : 0).compareTo(a.canAct ? 1 : 0);
    if (act != 0) return act;
    // Half a point counts: of two without a whole one, the one that still moves leads.
    final actions = b.moveHalves.compareTo(a.moveHalves);
    if (actions != 0) return actions;
    final health = b.currentHealth.compareTo(a.currentHealth);
    if (health != 0) return health;
    return a.id.compareTo(b.id);
  }

  int get size => units.length;
  bool get isEmpty => units.isEmpty;
  Unit? get lead => units.firstOrNull;

  /// The units that can still do something this turn.
  List<Unit> get ready => [for (final u in units) if (u.canAct) u];

  int get health => units.fold(0, (sum, u) => sum + u.currentHealth);
  int get maxHealth => units.fold(0, (sum, u) => sum + u.maxHealth);

  /// The first [count] ready units (all of them when [count] is null): the
  /// ones an order is given to.
  List<Unit> chosen(int? count) {
    final r = ready;
    return count == null || count >= r.length ? r : r.sublist(0, count.clamp(0, r.length));
  }

  /// The units a move order is given to: the [chosen] ones, or, when none has
  /// a whole point left, those that can still move with half a one.
  List<Unit> walkers(int? count) {
    final whole = chosen(count);
    if (whole.isNotEmpty) return whole;
    final half = [for (final u in units) if (u.canMove) u];
    return count == null || count >= half.length ? half : half.sublist(0, count.clamp(0, half.length));
  }
}

/// What a troop's attack on one tile does, worked out by running the game's
/// own attack rule unit after unit on a copy of the state (the rules return
/// a new state and change nothing). Combat has no luck in it, so [execute]
/// does exactly this.
class TroopAttack {
  final Position target;
  final String player;

  /// The units that attack, in the order they attack. Units left over once
  /// nothing is left to hit, or that cannot reach, are not in it.
  final List<String> attackers;

  /// How many units of the troop were asked to attack.
  final int asked;

  /// The units that walk first, with the move that takes them to where they can hit from (see [approach]).
  final Map<String, MoveUnit> moves;

  /// How many of the units asked cannot hit the target this turn, also not after walking ([approach] only).
  final int unreached;

  /// The opponent's units on the tile, by kind: before and after.
  final Map<UnitType, int> before;
  final Map<UnitType, int> after;

  /// The total health of those units: before and after, and at most.
  final int healthBefore;
  final int healthAfter;
  final int maxHealthBefore;

  /// The building on the tile (if any) and what becomes of it.
  final Building? building;
  final int buildingHealthAfter;
  final bool buildingDestroyed;
  final bool buildingCaptured;

  /// A tower, fortress or city on the tile: whether it is in breach before and
  /// after the attack, and what a capture would change (level, loot, ...).
  final bool breachBefore, breachAfter;
  final List<String> captureFacts;

  /// The owner of what stands on the tile.
  final String? defender;

  /// The first unit on the tile, or else the building there.
  final String? targetId;

  final GameState result;

  const TroopAttack._({
    required this.target,
    required this.player,
    required this.attackers,
    required this.asked,
    this.moves = const {},
    this.unreached = 0,
    required this.before,
    required this.after,
    required this.healthBefore,
    required this.healthAfter,
    required this.maxHealthBefore,
    required this.building,
    required this.buildingHealthAfter,
    required this.buildingDestroyed,
    required this.buildingCaptured,
    required this.breachBefore,
    required this.breachAfter,
    required this.captureFacts,
    required this.defender,
    required this.targetId,
    required this.result,
  });

  /// [units] attack [target] one after the other, as far as the rule lets
  /// them.
  static TroopAttack plan(GameState state, List<Unit> units, Position target) {
    final player = state.currentPlayerId;
    var s = state;
    final used = <String>[];
    for (final unit in units) {
      final now = GameState.unitById(s.units, unit.id);
      if (now == null || !CombatRules.canAttack(s, now, target)) continue;
      final r = CombatRules.attack(s, player, now.id, target);
      if (!r.ok) continue;
      s = r.state;
      used.add(now.id);
    }
    return _outcome(state, s, target, attackers: used, asked: units.length);
  }

  /// [units] strike [target] together from several tiles: those that can hit it
  /// from where they stand do, the others first walk to a tile they can hit it
  /// from. Ranged fighters go first and melee fighters last, so that a melee
  /// unit is the one that takes what falls. Nobody walks when those in place
  /// are enough, and once nothing is left to hit the rest stays where it is.
  static TroopAttack approach(GameState state, List<Unit> units, Position target) {
    bool ranged(Unit u) => (u.combatCapability?.attackRange ?? 1) > 1;
    int rank(Unit u) => (ranged(u) ? 0 : 2) + (CombatRules.canAttack(state, u, target) ? 0 : 1);
    final order = [...units]..sort((a, b) {
        final byRank = rank(a).compareTo(rank(b));
        if (byRank != 0) return byRank;
        final byWay = a.position.manhattanDistance(target).compareTo(b.position.manhattanDistance(target));
        return byWay != 0 ? byWay : a.id.compareTo(b.id);
      });
    var (used, s, moves) = _strike(state, order, target, walk: false);
    if (used.isEmpty || _left(s, state.currentPlayerId, target)) {
      (used, s, moves) = _strike(state, order, target, walk: true);
    }
    // With nothing left to hit, one that could have struck is not needed: it stays ready. Else it cannot reach it.
    final left = _left(s, state.currentPlayerId, target);
    final unreached = order.where((u) => !used.contains(u.id) && (left || !_couldStrike(state, u, target))).length;
    return _outcome(state, s, target, attackers: used, asked: units.length, moves: moves, unreached: unreached);
  }

  /// Who strikes (in order), the state after it, and who walks first.
  static (List<String>, GameState, Map<String, MoveUnit>) _strike(
      GameState state, List<Unit> order, Position target, {required bool walk}) {
    final player = state.currentPlayerId;
    var s = state;
    final used = <String>[];
    final moves = <String, MoveUnit>{};
    for (final unit in order) {
      var now = GameState.unitById(s.units, unit.id);
      if (now == null) continue;
      var from = s;
      MoveUnit? move;
      if (walk && _left(s, player, target) && !CombatRules.canAttack(s, now, target)) {
        final way = _approachStep(s, now, target);
        if (way != null) {
          move = way.$1;
          from = way.$2;
          now = GameState.unitById(from.units, unit.id)!;
        }
      }
      if (!CombatRules.canAttack(from, now, target)) continue;
      final r = CombatRules.attack(from, player, now.id, target);
      if (!r.ok) continue;
      s = r.state;
      used.add(now.id);
      if (move != null) moves[now.id] = move;
    }
    return (used, s, moves);
  }

  /// Whether anything of an enemy is left on [target].
  static bool _left(GameState state, String player, Position target) =>
      CombatRules.hostileBuildingAt(state, player, target) != null ||
      state.units.any((u) => u.position == target && DiplomacyRules.atWar(state, player, u.ownerID) && !state.isEmbarked(u.id));

  static bool _couldStrike(GameState state, Unit unit, Position target) =>
      CombatRules.canAttack(state, unit, target) || _approachStep(state, unit, target) != null;

  /// The move that takes [unit] to a tile it can hit [target] from, with the
  /// state after it: a tile as far from the target as its reach allows, then
  /// the shortest walk. Null when there is none.
  static (MoveUnit, GameState)? _approachStep(GameState state, Unit unit, Position target) {
    final range = unit.combatCapability?.attackRange ?? 0;
    if (!unit.canMove || !unit.canAct) return null;
    final tiles = [
      for (final p in MovementRules.validMoves(state, unit))
        if (p != target && p.manhattanDistance(target) <= range) p,
    ]..sort((a, b) {
        final byReach = b.manhattanDistance(target).compareTo(a.manhattanDistance(target));
        if (byReach != 0) return byReach;
        final byWay = unit.position.manhattanDistance(a).compareTo(unit.position.manhattanDistance(b));
        if (byWay != 0) return byWay;
        return a.x != b.x ? a.x.compareTo(b.x) : a.y.compareTo(b.y);
      });
    for (final to in tiles) {
      final command = MoveUnit(unit.ownerID, unit.id, to, covert: MovementRules.continuesCovertly(state, unit));
      final r = MovementRules.moveUnit(state, unit.ownerID, unit.id, to, covert: command.covert);
      if (!r.ok) continue;
      final moved = GameState.unitById(r.state.units, unit.id);
      if (moved != null && moved.position == to && CombatRules.canAttack(r.state, moved, target)) return (command, r.state);
    }
    return null;
  }

  /// What came of [attackers] striking [target]: [state] before, [s] after.
  static TroopAttack _outcome(GameState state, GameState s, Position target,
      {required List<String> attackers, required int asked, Map<String, MoveUnit> moves = const {}, int unreached = 0}) {
    final player = state.currentPlayerId;
    final building = CombatRules.hostileBuildingAt(state, player, target);
    final hostile = [
      for (final u in state.units)
        if (u.position == target && DiplomacyRules.atWar(state, player, u.ownerID) && !state.isEmbarked(u.id)) u,
    ];
    final ids = {for (final u in hostile) u.id};
    final left = [for (final u in s.units) if (ids.contains(u.id)) u];
    final afterBuilding = building == null ? null : s.buildings.where((b) => b.id == building.id).firstOrNull;
    return TroopAttack._(
      target: target,
      player: player,
      attackers: attackers,
      asked: asked,
      moves: moves,
      unreached: unreached,
      before: _byType(hostile),
      after: _byType(left),
      healthBefore: hostile.fold(0, (sum, u) => sum + u.currentHealth),
      healthAfter: left.fold(0, (sum, u) => sum + u.currentHealth),
      maxHealthBefore: hostile.fold(0, (sum, u) => sum + u.maxHealth),
      building: building,
      buildingHealthAfter: afterBuilding?.currentHealth ?? 0,
      buildingDestroyed: building != null && afterBuilding == null,
      buildingCaptured: building != null && afterBuilding != null && afterBuilding.ownerID == player,
      breachBefore: building != null && CombatRules.fallsByDamage(building) && CombatRules.inBreach(building),
      breachAfter: afterBuilding != null &&
          afterBuilding.ownerID != player &&
          CombatRules.fallsByDamage(afterBuilding) &&
          CombatRules.inBreach(afterBuilding),
      captureFacts: building != null &&
              afterBuilding != null &&
              afterBuilding.ownerID == player &&
              CombatRules.fallsByDamage(building)
          ? BuildingFall.captureFacts(state, building, player)
          : const [],
      defender: hostile.firstOrNull?.ownerID ?? building?.ownerID,
      targetId: hostile.firstOrNull?.id ?? building?.id,
      result: s,
    );
  }

  /// Other troops of the player that can hit [target] from where they stand
  /// this turn (C5: a joint attack), apart from the units in [except]: their
  /// ready units that reach it, largest troop first.
  static List<Troop> helpers(GameState state, Position target, Set<String> except) {
    final me = state.currentPlayerId;
    final kinds = <(Position, UnitType)>{};
    for (final u in state.units) {
      if (u.ownerID != me || u.spec.nuclearBlast || except.contains(u.id) || !u.canAct || state.isEmbarked(u.id)) continue;
      if (CombatRules.canAttack(state, u, target)) kinds.add((u.position, u.type));
    }
    final out = [
      for (final (at, type) in kinds)
        if (Troop.of(state, at, type, me) case final t when t.ready.any((u) => !except.contains(u.id))) t,
    ]..sort((a, b) => b.ready.length.compareTo(a.ready.length));
    return out;
  }

  /// The ready units of [troop] (not in [except]) that can hit [target] now.
  static List<Unit> reaching(GameState state, Troop troop, Position target, Set<String> except) => [
        for (final u in troop.ready)
          if (!except.contains(u.id) && CombatRules.canAttack(state, u, target)) u,
      ];

  static Map<UnitType, int> _byType(List<Unit> units) {
    final out = <UnitType, int>{};
    for (final u in units) {
      out[u.type] = (out[u.type] ?? 0) + 1;
    }
    return out;
  }

  int get unitsBefore => before.values.fold(0, (a, b) => a + b);
  int get unitsAfter => after.values.fold(0, (a, b) => a + b);
  int get killed => unitsBefore - unitsAfter;

  /// Units lost, by kind.
  Map<UnitType, int> get losses => {
        for (final e in before.entries)
          if (e.value - (after[e.key] ?? 0) > 0) e.key: e.value - (after[e.key] ?? 0),
      };

  bool get possible => attackers.isNotEmpty;

  /// Whether [card] shows this very attack: one thing was attacked (a single unit, or a building with no units on it) by
  /// units of one kind, and that thing is what the card shows (splash may show a neighbour).
  bool toldBy(Clash card) =>
      unitsBefore + (building == null ? 0 : 1) == 1 &&
      card.defenderId == targetId &&
      {for (final id in attackers) GameState.unitById(result.units, id)?.type}.length == 1;

  /// The same attackers with the same outcome as [other].
  bool sameOutcome(TroopAttack other) =>
      target == other.target &&
      attackers.length == other.attackers.length &&
      attackers.indexed.every((e) => other.attackers[e.$1] == e.$2) &&
      moves.length == other.moves.length &&
      moves.entries.every((e) => other.moves[e.key]?.target == e.value.target) &&
      healthAfter == other.healthAfter &&
      unitsAfter == other.unitsAfter &&
      buildingHealthAfter == other.buildingHealthAfter &&
      buildingDestroyed == other.buildingDestroyed &&
      buildingCaptured == other.buildingCaptured &&
      breachAfter == other.breachAfter;

  /// What the attack did, in a few words: who attacked whom and what came of
  /// it, e.g. "2 Soldier Troops attacked the Commander: −16 health (34/50
  /// left)."
  String get summary {
    final who = _attackerName;
    final whom = _targetName;
    final parts = <String>[
      if (killed > 0)
        tr('troopAttack:destroyed', args: {
          'units': [for (final e in losses.entries) '${e.value} ${troopName(e.key, e.value)}'].join(', '),
        }),
      if (killed == 0 && healthBefore > healthAfter)
        tr('troopAttack:healthLoss', args: {'loss': healthBefore - healthAfter, 'after': healthAfter, 'max': maxHealthBefore}),
      if (buildingDestroyed) tr('troopAttack:destroyedBuilding', args: {'building': building!.type.nameIn(null)}),
      if (buildingCaptured) tr('troopAttack:capturedBuilding', args: {'building': building!.type.nameIn(null)}),
    ];
    return tr('troopAttack:summary', args: {
      'who': who,
      'whom': whom,
      'what': parts.isEmpty ? tr('troopAttack:noEffect') : parts.join('; '),
    });
  }

  /// "2 Soldier Troops", or "2 units" when they are of different kinds.
  String get attackerName => _attackerName;

  String get _attackerName {
    final types = {
      for (final id in attackers) GameState.unitById(result.units, id)?.type,
    };
    final n = attackers.length;
    final type = types.length == 1 ? types.single : null;
    return type == null
        ? tr('troopAttack:unitsCount', count: n)
        : tr('troopAttack:namedUnits', args: {'count': n, 'name': troopName(type, n)});
  }

  /// "the Commander", "3 Archers", "2 units" or "the City Center".
  String get _targetName {
    if (unitsBefore == 0) {
      return building == null
          ? tr('troopAttack:theTile')
          : tr('troopAttack:theBuilding', args: {'building': building!.type.nameIn(null)});
    }
    if (unitsBefore == 1) return tr('troopAttack:theUnit', args: {'name': troopName(before.keys.single, 1)});
    if (before.length == 1) {
      return tr('troopAttack:namedUnits', args: {'count': unitsBefore, 'name': troopName(before.keys.single, unitsBefore)});
    }
    return tr('troopAttack:countUnits', args: {'count': unitsBefore});
  }

  /// Gives the orders through [dispatch], one attack per unit (after its walk,
  /// if it has one), in the planned order. Stops at the first order the game
  /// refuses (then the state is no longer the one planned for). Returns how
  /// many attacks were carried out.
  int execute(ActionResult Function(GameCommand command) dispatch) {
    var done = 0;
    for (final id in attackers) {
      if (moves[id] case final move? when !dispatch(move).ok) break;
      if (!dispatch(Attack(player, id, target)).ok) break;
      done++;
    }
    return done;
  }
}

/// A troop's move: every chosen unit that can reach [to] goes there, through
/// the game's own commands, one after the other: onto a ship (or transport
/// plane) of its owner next to it it boards, else it walks.
abstract final class TroopMove {
  /// Which of [units] can go to [to] now: of those that would board, as many
  /// as there is room for.
  static List<Unit> movers(GameState state, List<Unit> units, Position to) {
    var s = state;
    final out = <Unit>[];
    // Where they board, those there is no room for stay where they are.
    final carrier = carrierAt(state, units, to);
    final boarding = carrier != null && units.first.position.manhattanDistance(to) == 1;
    for (final unit in units) {
      final now = GameState.unitById(s.units, unit.id);
      if (now == null || now.position == to) continue;
      final boat = MovementRules.boardableBoat(s, now, to);
      if (boat != null) {
        final r = NavalRules.embark(s, now.ownerID, now.id, boat.id);
        if (!r.ok) continue;
        s = r.state;
        out.add(unit);
      } else if (!boarding && MovementRules.isValidMove(s, now, to)) {
        out.add(unit);
      }
    }
    return out;
  }

  /// The ship or transport of the units' owner on [to] that such a unit can be
  /// carried by, or null. A ship counts full or not and from anywhere (on the
  /// water there is nothing else to do with it); a transport plane only with a
  /// free place next to the units (else it does not count, and the tap is an
  /// ordinary move).
  static Unit? carrierAt(GameState state, List<Unit> units, Position to) {
    final unit = units.firstOrNull;
    if (unit == null || unit.isNaval || unit.isAir || unit.spec.stealth != null) return null;
    Unit? full;
    for (final i in CombatRules.unitPlacesAt(state.units, to.x, to.y) ?? const <int>[]) {
      final u = state.units[i];
      if (u.ownerID != unit.ownerID || NavalRules.capacity(u.type) == 0) continue;
      // (nobody boards a plane without its runway)
      if (!u.isNaval && (room(state, u) <= 0 || unit.position.manhattanDistance(to) != 1 || NavalRules.runwayMissing(state, u))) continue;
      if (room(state, u) > 0) return u;
      full = u;
    }
    return full;
  }

  /// The free places on [carrier].
  static int room(GameState state, Unit carrier) =>
      NavalRules.capacity(carrier.type) - (state.cargo[carrier.id]?.length ?? 0);

  /// Moves [units] to [to]; returns how many arrived (or boarded).
  static int execute(GameState state, List<Unit> units, Position to,
      ActionResult Function(GameCommand command) dispatch) {
    var s = state;
    var moved = 0;
    for (final unit in units) {
      final now = GameState.unitById(s.units, unit.id);
      if (now == null || now.position == to) continue;
      final boat = MovementRules.boardableBoat(s, now, to);
      final GameCommand command;
      if (boat != null) {
        command = Embark(s.currentPlayerId, now.id, boat.id);
      } else if (MovementRules.isValidMove(s, now, to)) {
        command = MoveUnit(s.currentPlayerId, now.id, to, covert: MovementRules.continuesCovertly(s, now));
      } else {
        continue;
      }
      final r = dispatch(command);
      if (!r.ok) continue;
      s = r.state;
      moved++;
    }
    return moved;
  }
}
