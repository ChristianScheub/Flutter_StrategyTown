import 'dart:typed_data';

import 'package:game_core/ai_support.dart';

import '../analysis/event_outlook.dart';
import '../analysis/tactics.dart';
import '../dials/ai_profile.dart';
import '../perception/grid/cell_index.dart';

/// What came of a strike.
enum Struck {
  /// No target, or no tile to hit it from: no attack was given.
  none,

  /// The unit stepped to its tile, but the game refused the attack.
  refused,

  /// The unit attacked.
  hit,
}

/// "Strike the best target this unit can reach": which target, from which tile, and the two commands. The same for a
/// free unit of the army and for one under an order, which differ only in what they may: see [strike] and [mayBreak].
///
/// Made anew for each turn; it keeps the arithmetic and the grids of the lists it was asked about.
final class Engagement {
  Engagement(this.session, this.profile, {required this.mayBreak});

  final PlayerSession session;

  /// The dials of the level: they alone say how well it chooses.
  final AiProfile profile;

  /// Whether a tower that is not in breach is worth hitting: the army's strength for a free unit, always for an ordered one.
  final bool Function(Building tower) mayBreak;

  bool get _focusedFire => profile.tactics.atLeast(TacticsLevel.standard);
  bool get _fullTactics => profile.tactics == TacticsLevel.full;
  bool get _breachFirst => profile.coordination == Coordination.full && AiExperiment.on('breachSiege');

  Tactics? _tactics;
  int _tacticsUnits = -1;

  /// The battlefield arithmetic, rebuilt when units died or appeared since it
  /// was made. Every level uses it to keep single units out of a stronger
  /// group's reach; how much more depends on its tactics (see [focus]).
  Tactics get tactics {
    var t = _tactics;
    if (t == null || _tacticsUnits != session.state.units.length) {
      t = _tactics = Tactics(session.state, session.playerId, turnOrder: _fullTactics);
      _tacticsUnits = session.state.units.length;
    }
    return t;
  }

  /// The arithmetic for focused fire and closing in (standard tactics and up);
  /// null when the units simply hit the nearest enemy.
  Tactics? get focus => _focusedFire ? tactics : null;

  /// Attacks the best target of [units] and [buildings] that [unit] can reach this turn, stepping to the tile it strikes
  /// from. [scan] is the caller's look at the map, with the tiles it avoids.
  ///
  /// Without [mayStand] (a free unit) the best target is chosen first and then the tile; when there is none for it, the
  /// best of the targets it has a tile for is struck instead (D-56).
  /// With it (an ordered unit) only a target counts that can be hit from a permitted tile, and a building in breach is
  /// struck by every unit that can, not left to a comrade, who may be under an order.
  Struck strike(Unit unit, List<Unit> units, List<Building> buildings,
      {MapScan? scan, bool Function(Position)? mayStand}) =>
      _strike(unit, units, buildings, scan: scan, mayStand: mayStand);

  /// [strike]; with [reachableOnly] the second look of a free unit, at the targets it has a tile for.
  Struck _strike(Unit unit, List<Unit> units, List<Building> buildings,
      {MapScan? scan, bool Function(Position)? mayStand, bool reachableOnly = false}) {
    final cap = unit.combatCapability;
    if (cap == null) return Struck.none;
    // Gas is only ever used against units (`CombatRules.attack`): a building picked for it would be refused.
    if (unit.spec.role == CombatRole.gas) buildings = const [];
    scan ??= MapScan(session.state);
    // [reach] is as far as it can be over own land; past [near] the way is looked at.
    final open = MovementRules.reachBudget(session.state, unit, reserve: 1) + cap.attackRange;
    final reach = MovementRules.maxReach(session.state, unit, reserve: 1) + cap.attackRange;

    Position? bestTarget;
    var bestScore = -1e9;
    final tac = focus;
    final kites = tac != null && _fullTactics && cap.attackRange > 1 && AiExperiment.on('kite');
    // An ordered unit: where it may stand is closed off like a tile in the reach of the enemy, and a target only takes the
    // lead with a tile to hit it from. The tile of the leader is kept.
    final danger = scan.danger;
    final permitted = mayStand != null
        ? MapScan(scan.state, danger: (p) => !mayStand(p) || (danger != null && danger(p)))
        : reachableOnly
            ? scan
            : null;
    Position? bestStand;
    Position? standAt(Position target, MapScan from) => kites
        ? tac.standFor(unit, target, cap.attackRange, danger: from.danger)
        : from.tileToAttackFrom(unit, target, cap.attackRange);
    final hitsAir = unit.spec.hitsAir;
    // It fired at an aircraft that passed: no shot at one is left, nor at what stands under one (D-59).
    final spent = CombatRules.spentOnAircraft(session.state, unit);
    final ux = unit.position.x, uy = unit.position.y;
    // The best score wins; of equal ones the first in the list (the place is
    // compared, so the cells of a long list can be looked at in any order).
    var bestAt = -1;
    void consider(int i) {
      final e = units[i];
      final d = (ux - e.position.x).abs() + (uy - e.position.y).abs();
      if (d > reach) return;
      if (!hitsAir && e.isAir) return; // e.g. aircraft (see CombatSystem.canHit)
      if (spent && (CombatRules.targetAt(session.state, unit, e.position)?.isAir ?? false)) return;
      if (d > open && !overOwnLand(unit, e.position, cap.attackRange)) return;
      var score = tac != null
          ? tac.attackValue(unit, e)
          : 10.0 - (e.combatCapability?.currentHealth ?? 0) / 10;
      if (tac == null && e.combatCapability == null) score += 5;
      score -= d * 0.1;
      score += EventOutlook.targetBonus(session.state, session.playerId, e);
      if (score > bestScore || (score == bestScore && i < bestAt)) {
        if (permitted != null) {
          final stand = standAt(e.position, permitted);
          if (stand == null) return;
          bestStand = stand;
        }
        bestScore = score;
        bestAt = i;
        bestTarget = e.position;
      }
    }

    // A long list is looked at only near the unit (by grid cell). Enemies
    // out of reach are passed over before [consider] is called (most are).
    if (units.length < 48) {
      for (var i = 0; i < units.length; i++) {
        final p = units[i].position;
        if ((ux - p.x).abs() + (uy - p.y).abs() > reach) continue;
        consider(i);
      }
    } else {
      final grid = _gridOf(units);
      final found = grid.cellsNear(ux, uy, reach);
      final cells = _UnitGrid._found, start = grid.start, items = grid.items;
      for (var c = 0; c < found; c++) {
        final slot = cells[c];
        for (var k = start[slot], end = start[slot + 1]; k < end; k++) {
          final i = items[k];
          final p = units[i].position;
          if ((ux - p.x).abs() + (uy - p.y).abs() > reach) continue;
          consider(i);
        }
      }
    }
    final ranged = cap.attackRange > 1;
    // A long list of buildings (asked for again and again) is passed over by
    // the numbers of their places: most are out of reach.
    final places = _placesOf(buildings);
    final buildingCount = buildings.length;
    // (Those within reach are picked in a loop of their own, small enough to
    // keep its numbers in registers; the others are not looked at again.)
    // By grid cell, so not in list order: of equal scores the first in the list wins, by its place.
    final candidates = places == null ? buildingCount : _withinReach(places, ux, uy, reach);
    final near = _nearBuf;
    var bestBuilding = -1;
    for (var q = 0; q < candidates; q++) {
      final j = places == null ? q : near[q];
      final b = buildings[j];
      if (ranged && !unit.isSiege && b is! Wall && !CombatRules.fallsByDamage(b)) continue; // archers cannot capture
      final d = unit.position.manhattanDistance(b.position);
      if (d > reach || d > open && !overOwnLand(unit, b.position, cap.attackRange)) continue;
      var score = b.type == BuildingType.cityCenter ? 8.0 : (b is Wall ? 1.0 : 4.0);
      // Towers fall by damage. A tower in breach is taken by a
      // melee unit that reaches it (it fires for me then); one that is not
      // is only worth hitting when the army can bring it down within a few
      // rounds, else the units would only be shot at (docs/tower-breach.md).
      if (CombatRules.fallsByDamage(b)) {
        if (CombatRules.inBreach(b)) {
          if (CombatRules.isMeleeCapturer(unit)) {
            score = 9.0;
          } else if (mayStand == null && !unit.isSiege && !unit.isAir) {
            continue;
          } else if (mayStand == null && _breachFirst && _meleeNear(b)) {
            continue; // a melee unit takes it over (levels halved) rather than losing it
          } else {
            score = 8.0;
          }
        } else if (b.type == BuildingType.flakTower) {
          score = 2.0;
        } else if (!mayBreak(b)) {
          continue;
        } else {
          score = unit.isSiege || ranged ? 9.0 : 5.0;
        }
      }
      score -= d * 0.1;
      if (score > bestScore || (score == bestScore && j < bestBuilding)) {
        if (permitted != null) {
          final stand = standAt(b.position, permitted);
          if (stand == null) continue;
          bestStand = stand;
        }
        bestScore = score;
        bestTarget = b.position;
        bestBuilding = j;
      }
    }
    final target = bestTarget;
    if (target == null) return Struck.none;

    final stand = permitted == null ? standAt(target, scan) : bestStand;
    if (stand == null) {
      // A free unit whose best target cannot be reached takes the best one that can (only then: it costs a second look).
      if (mayStand != null) return Struck.none;
      return _strike(unit, units, buildings, scan: scan, reachableOnly: true);
    }
    if (stand != unit.position && !session.move(unit.id, stand)) return Struck.none;
    return session.attack(unit.id, target) ? Struck.hit : Struck.refused;
  }

  /// Whether a way over its own land, one point held back to strike, leads [unit] within [range] of [target].
  bool overOwnLand(Unit unit, Position target, int range) {
    for (final p in PathFinder.reachable(session.state, unit, unit.actionsLeft - 1).keys) {
      if (p.manhattanDistance(target) <= range) return true;
    }
    return false;
  }

  /// Whether one of my melee units that can take [tower] over is within a
  /// few moves of it.
  bool _meleeNear(Building tower) {
    for (final u in session.state.units) {
      if (u.ownerID == session.playerId && CombatRules.isMeleeCapturer(u) && u.position.manhattanDistance(tower.position) <= 3 * MovementRules.fullReach(session.state, u)) {
        return true;
      }
    }
    return false;
  }

  /// The places of the buildings of a list as numbers, for the list asked
  /// for last, once it has been asked for twice in a row (short lists and
  /// lists made for one question are not worth it): null otherwise.
  _Places? _placesOf(List<Building> list) {
    if (list.length < 32) return null;
    final kept = _keptPlaces;
    if (kept != null && identical(kept.list, list)) return kept;
    if (!identical(_placesAsked, list)) {
      _placesAsked = list;
      return null;
    }
    final n = list.length;
    final xs = Int32List(n), ys = Int32List(n);
    for (var i = 0; i < n; i++) {
      final p = list[i].position;
      xs[i] = p.x;
      ys[i] = p.y;
    }
    return _keptPlaces = _Places(list, xs, ys);
  }

  _Places? _keptPlaces;
  List<Building>? _placesAsked;

  /// The places in the list (in [_nearBuf], by grid cell; how many) of the buildings of [places] within [reach] of
  /// (x, y): only the cells that reach are looked at, not every building.
  static int _withinReach(_Places places, int x, int y, int reach) {
    final xs = places.xs, ys = places.ys, grid = places.grid;
    var out = _nearBuf;
    if (out.length < xs.length) out = _nearBuf = Int32List(xs.length * 2);
    final cells = grid.cellsNear(x, y, reach);
    final slots = _UnitGrid._found, start = grid.start, items = grid.items;
    var found = 0;
    for (var c = 0; c < cells; c++) {
      final slot = slots[c];
      for (var k = start[slot], end = start[slot + 1]; k < end; k++) {
        final j = items[k];
        if ((xs[j] - x).abs() + (ys[j] - y).abs() <= reach) out[found++] = j;
      }
    }
    return found;
  }

  static Int32List _nearBuf = Int32List(256);

  /// Grids of the last lists of enemies looked at (the views of one turn
  /// share their lists while those enemies stay the same).
  final List<_GridSlot> _gridSlots = [_GridSlot(), _GridSlot(), _GridSlot(), _GridSlot()];
  var _gridNext = 0;

  _UnitGrid _gridOf(List<Unit> units) {
    final slots = _gridSlots;
    for (var i = 0; i < slots.length; i++) {
      final g = slots[i];
      if (identical(g.units, units)) return g.grid!;
    }
    // A hit replaces an enemy by one on the same tile: the grid holds places
    // and tiles only, so the last grid still holds for the new list.
    // (Up to four lists kept, the oldest one replaced first.)
    final last = slots[(_gridNext + 3) % 4];
    final lastUnits = last.units;
    final grid = lastUnits != null && _sameTiles(lastUnits, units) ? last.grid! : _UnitGrid(units);
    final slot = slots[_gridNext];
    slot.units = units;
    slot.grid = grid;
    _gridNext = (_gridNext + 1) % 4;
    return grid;
  }
}

/// A list of units and its grid (see [Engagement._gridOf]).
final class _GridSlot {
  List<Unit>? units;
  _UnitGrid? grid;
}

/// Whether [now] holds units on the tiles of [before], place by place.
bool _sameTiles(List<Unit> before, List<Unit> now) {
  if (before.length != now.length) return false;
  final hint = ListChanges.between(before, now);
  for (var k = 0, count = hint?.length ?? now.length; k < count; k++) {
    final i = hint == null ? k : hint[k];
    final a = before[i], b = now[i];
    if (identical(a, b)) continue;
    if (a.position.x != b.position.x || a.position.y != b.position.y) return false;
  }
  return true;
}

/// The places of a list of units by grid cell.
class _UnitGrid {
  static const _size = 8;
  final CellIndex _index;

  /// The places in each cell (see [CellIndex]).
  Int32List get start => _index.start;
  Int32List get items => _index.items;

  _UnitGrid._(this._index);

  factory _UnitGrid.at(Int32List xs, Int32List ys) => _UnitGrid._(CellIndex(xs.length, _size, xs, ys, null));

  factory _UnitGrid(List<Unit> units) {
    final n = units.length;
    final xs = Int32List(n), ys = Int32List(n);
    for (var i = 0; i < n; i++) {
      final p = units[i].position;
      xs[i] = p.x;
      ys[i] = p.y;
    }
    return _UnitGrid._(CellIndex(n, _size, xs, ys, null));
  }

  static int _of(int v) => v >= 0 ? v ~/ _size : -((-v - 1) ~/ _size) - 1;

  /// The cells of the square around ([x], [y]) that holds every tile within
  /// [radius] steps, leaving out those wholly beyond reach or without units:
  /// their numbers (see [start]) are written to the first entries of [_found]
  /// (used again from call to call); returns how many.
  int cellsNear(int x, int y, int radius) {
    var out = _found;
    var n = 0;
    if (radius < 0) return 0;
    final x1 = _of(x + radius), y0 = _of(y - radius), y1 = _of(y + radius);
    final index = _index;
    for (var cx = _of(x - radius); cx <= x1; cx++) {
      final left = cx * _size, right = left + _size - 1;
      final nearX = x < left ? left - x : (x > right ? x - right : 0);
      for (var cy = y0; cy <= y1; cy++) {
        final top = cy * _size, bottom = top + _size - 1;
        final nearY = y < top ? top - y : (y > bottom ? y - bottom : 0);
        if (nearX + nearY > radius) continue;
        final slot = index.slotOf(cx, cy);
        if (slot < 0) continue;
        if (n == out.length) {
          out = _found = Int32List(n * 2)..setRange(0, n, out);
        }
        out[n++] = slot;
      }
    }
    return n;
  }

  static Int32List _found = Int32List(256);
}

/// The places of a list of buildings as numbers.
final class _Places {
  _Places(this.list, this.xs, this.ys);
  final List<Building> list;
  final Int32List xs, ys;
  late final _UnitGrid grid = _UnitGrid.at(xs, ys);
}
