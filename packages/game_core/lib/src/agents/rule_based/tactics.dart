import '../../rules/territory.dart';
import 'dart:typed_data';

import '../../rules/movement_rules.dart';
import '../../models/combat/combat_system.dart';
import '../../models/combat/counter_table.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/era_rules.dart';
import '../../rules/garrison_rules.dart';
import '../../models/resource/resource.dart';
import '../../rules/path_finder.dart';
import '../../rules/research_rules.dart';
import '../../rules/veteran_rules.dart';
import 'ai_profile.dart';
import 'ai_view.dart';

/// Battlefield arithmetic for the army (the improved Medium).
///
/// Combat in this game has no counter-attack: whoever strikes first deals all
/// the damage. So a unit that ends its move within reach of many enemies
/// without striking is simply lost, and a unit that can finish off a wounded
/// enemy removes all of that enemy's damage from the next round. This class
/// answers the two questions behind that: how much damage would a unit take
/// on a tile in the enemy's next turn, and how much does one attack do.
class Tactics {
  final GameState state;
  final String me;

  /// Enemy fighters (at war with me, not on board a transport).
  final List<Unit> enemies;

  /// How many turns each other player gets before my next turn (see
  /// [turnsBeforeMyNext]). Enemies with none cannot hurt me before I move
  /// again; enemies with two can walk up and strike twice.
  final Map<String, int> turnsBefore;

  /// Whether it reckons who moves before its next turn (full tactics); without,
  /// every enemy is taken to move once.
  final bool turnOrder;

  Tactics(this.state, this.me, {this.turnOrder = true})
      : turnsBefore = turnsBeforeMyNext(state, me),
        enemies = _enemiesAtWar(state, me);

  /// The fighters of the players [me] is at war with that are not on board a
  /// transport, in the order of the units.
  static List<Unit> _enemiesAtWar(GameState state, String me) {
    final out = <Unit>[];
    // Whether an owner is at war with [me] is asked once for each (the few
    // owners are looked through by identity) instead of for every unit.
    final owners = List<String?>.filled(64, null);
    final wars = List<bool>.filled(64, false);
    var known = 0;
    final units = state.units;
    // The units of one owner mostly stand together: the owner asked last first.
    String? last;
    var lastWar = false;
    for (var i = 0, n = units.length; i < n; i++) {
      final u = units[i];
      if (!u.isCombatUnit || u.type == UnitType.virtualTower) continue;
      final owner = u.ownerID;
      if (identical(owner, last)) {
        if (lastWar && !state.isEmbarked(u.id)) out.add(u);
        continue;
      }
      var war = false;
      var found = false;
      for (var k = 0; k < known; k++) {
        if (identical(owners[k], owner)) {
          war = wars[k];
          found = true;
          break;
        }
      }
      if (!found) {
        war = DiplomacyRules.atWar(state, me, owner);
        if (known < 64) {
          owners[known] = owner;
          wars[known] = war;
          known++;
        }
      }
      last = owner;
      lastWar = war;
      if (war && !state.isEmbarked(u.id)) out.add(u);
    }
    return out;
  }

  /// Damage by (attacker owner, attacker type, defender owner, defender type):
  /// it only depends on those and on research, which does not change in a turn.
  final _DamageTable _damage = _DamageTable();
  // The owners met, in the order they were first asked for (a handful of them:
  // looked through by identity instead of a hash look-up per question).
  final List<String> _ownerList = [];
  String? _lastOwner;
  int _lastOwnerIndex = 0;

  int _ownerIndex(String id) {
    if (identical(id, _lastOwner)) return _lastOwnerIndex;
    final list = _ownerList;
    for (var i = 0; i < list.length; i++) {
      if (identical(list[i], id) || list[i] == id) {
        _lastOwner = id;
        return _lastOwnerIndex = i;
      }
    }
    list.add(id);
    _lastOwner = id;
    return _lastOwnerIndex = list.length - 1;
  }

  /// How far [u] can strike in its next turn: walk, then attack.
  static int reachOf(Unit u, {int stride = 1}) =>
      (u.maxActions - 1) * stride + (u.combatCapability?.attackRange ?? 1);

  late final _visibleRivals = EraRules.visibleRivals(state, me);

  int _stride(Unit unit) => MovementRules.observedStride(state, me, unit, visibleRivals: _visibleRivals);

  /// The AI players move one after another, and the order turns by one each
  /// round (a human moves before them). So between two turns of mine some
  /// players move once, some twice and some not at all: in a game of two the
  /// last of a round is also the first of the next one and moves twice in a
  /// row. This counts, for every other player, its turns before my next one.
  static Map<String, int> turnsBeforeMyNext(GameState state, String me) {
    final players = state.playerManager.allPlayers.where((p) => !state.isEliminated(p.id)).toList();
    final ais = [for (final p in players) if (p.isAI) p.id];
    final counts = <String, int>{
      for (final p in players)
        if (p.id != me) p.id: p.isAI ? 0 : 1,
    };
    final n = ais.length;
    if (n == 0 || !ais.contains(me)) {
      for (final id in counts.keys) {
        counts[id] = 1;
      }
      return counts;
    }
    List<String> order(int turn) => [for (var i = 0; i < n; i++) ais[(turn % n + i) % n]];
    final now = order(state.turn);
    for (final id in now.skip(now.indexOf(me) + 1)) {
      counts[id] = counts[id]! + 1;
    }
    final next = order(state.turn + 1);
    for (final id in next.take(next.indexOf(me))) {
      counts[id] = counts[id]! + 1;
    }
    return counts;
  }

  /// Whether no enemy moves before my next turn (I move twice in a row).
  bool get enemiesWait => _enemiesWait ??= _orderOn && enemies.every((e) => turnsOf(e.ownerID) == 0);

  /// [enemiesWait], worked out on the first ask (the enemies and the turn order do not change).
  bool? _enemiesWait;

  /// Turns [owner] gets before mine (1 for owners that are not players).
  int turnsOf(String owner) {
    if (!_orderOn) return 1;
    // Enemies of one owner stand together in the list: the owner asked last first.
    if (identical(owner, _lastTurnOwner)) return _lastTurns;
    // The few owners of the game are looked through (asked for every enemy on
    // every tile looked at), instead of a hash look-up each time.
    final owners = _turnOwners;
    for (var i = 0; i < owners.length; i++) {
      final o = owners[i];
      if (identical(o, owner) || o == owner) {
        _lastTurnOwner = owner;
        return _lastTurns = _turnValues[i];
      }
    }
    final k = turnsBefore[owner] ?? 1;
    owners.add(owner);
    _turnValues.add(k);
    _lastTurnOwner = owner;
    return _lastTurns = k;
  }

  String? _lastTurnOwner;
  int _lastTurns = 0;

  /// Whether the turn order counts (worked out once: the switch does not change in a turn).
  late final bool _orderOn = turnOrder && AiExperiment.on('turnOrder');
  final List<String> _turnOwners = [];
  final List<int> _turnValues = [];

  /// How much of [e]'s damage reaches a unit on [p] before my next turn: one
  /// strike if it can walk there and strike, two if it moves twice and is in
  /// reach already, one if it moves twice and needs both moves to get there.
  int _strikesOn(Unit e, Position p) {
    final k = turnsOf(e.ownerID);
    if (k == 0) return 0;
    final d = e.position.manhattanDistance(p);
    final stride = _stride(e);
    final r = reachOf(e, stride: stride);
    if (d <= r) return k >= 2 ? 2 : 1;
    if (k >= 2 && d <= r + e.maxActions * stride) return 1;
    return 0;
  }

  /// The damage [attacker] does to [defender] in one attack (the rules' formula).
  double damage(Unit attacker, Unit defender) {
    if (attacker.spec.missileClass != null) {
      return CombatSystem.attackDamage(state, attacker, defender).toDouble();
    }
    final cap = attacker.combatCapability;
    if (cap == null || !CombatSystem.canHit(attacker, defender)) return 0;
    const n = 128;
    // What only the defender decides (the same defender is asked about for
    // every attacker in turn): its garrison, owner, rank, and the era gap
    // defence per attacking owner.
    if (!identical(defender, _defUnit)) {
      _defUnit = defender;
      // Kept for every defender: [state] stays, and asking again after other lists had been looked at built their
      // indexes anew.
      _defGarrison = _garrisons[defender] ??= GarrisonRules.bonus(state, defender);
      _defOwner = _ownerIndex(defender.ownerID);
      _defRank = VeteranRules.rankOf(defender).index;
      _defGapKnown = 0;
    }
    final attackerOwner = _ownerIndex(attacker.ownerID);
    final key = ((attackerOwner * n + attacker.type.index) * 64 + _defOwner) * n + defender.type.index;
    // The ranks of both (three each) belong to the key: they change the damage.
    final ranked = key * 9 + VeteranRules.rankOf(attacker).index * 3 + _defRank;
    // A garrisoned defender (or one on its own land behind in eras) depends
    // on its tile: worked out on its own.
    int gap;
    if (attackerOwner < 16 && (_defGapKnown >> attackerOwner) & 1 == 1) {
      gap = _defGaps[attackerOwner];
    } else {
      gap = EraRules.gapDefence(state, attacker.ownerID, defender.ownerID, defender.position);
      if (attackerOwner < 16) {
        _defGaps[attackerOwner] = gap;
        _defGapKnown |= 1 << attackerOwner;
      }
    }
    final garrisoned = _defGarrison + gap > 0;
    if (!garrisoned) {
      final cached = _damage.get(ranked);
      if (cached >= 0) return cached;
    }
    final raw = CombatSystem.rawDamage(state, attacker, defender);
    final a = 1 + ResearchRules.attackBonus(state, attacker.ownerID, attacker.type);
    final d = 1 + ResearchRules.defenceBonus(state, defender.ownerID, defender.type);
    final kind = CounterTable.matchup(attacker.spec, defender.spec);
    final rank = VeteranRules.attackFactor(attacker);
    final value = VeteranRules.roundWithRank(raw * a * kind / d, raw * a * rank * kind / d).clamp(1, Resource.maxAmount).toDouble();
    if (!garrisoned) _damage.put(ranked, value);
    return value;
  }

  final Map<Unit, int> _garrisons = Map.identity();

  // The defender asked about last and what is worked out for it alone.
  Unit? _defUnit;
  int _defGarrison = 0, _defOwner = 0, _defRank = 0;
  final Int32List _defGaps = Int32List(16);
  // Which of the gaps are worked out for the defender (a bit per attacking owner).
  int _defGapKnown = 0;

  /// Whether [attacker] kills [defender] with one attack.
  bool kills(Unit attacker, Unit defender) => damage(attacker, defender) >= defender.currentHealth;

  /// Damage [unit] would take on [p] if every enemy that can reach the tile
  /// next turn struck it. [among] narrows the enemies looked at.
  double incoming(Unit unit, Position p, {List<Unit>? among}) {
    var sum = 0.0;
    final list = among ?? enemies;
    for (var i = 0, n = list.length; i < n; i++) {
      final e = list[i];
      final strikes = _strikesOn(e, p);
      if (strikes > 0) sum += strikes * damage(e, unit);
    }
    return sum;
  }

  /// Strength of the enemies that could strike [p] next turn.
  double enemyPowerAt(Position p, {List<Unit>? among}) {
    var sum = 0.0;
    final list = among ?? enemies;
    for (var i = 0, n = list.length; i < n; i++) {
      final e = list[i];
      if (_strikesOn(e, p) > 0) sum += AiView.powerOf(state, e);
    }
    return sum;
  }

  /// The enemies within [radius] of [p] (to keep the per-tile questions cheap).
  List<Unit> near(Position p, int radius) => _nearOf(p, radius).units;

  /// As [near], with the places of the enemies in [enemies].
  _Near _nearOf(Position p, int radius) {
    // The enemies never change, so what stands near a tile is the same every
    // time it is asked (units gather on a few tiles and ask for the same
    // target): the answer is kept, and shared (nobody changes it).
    final px = p.x, py = p.y;
    final memoKey = ((radius * 1048576) + (px + 524288)) * 1048576 + (py + 524288);
    final kept = _nearKept[memoKey];
    if (kept != null) return kept;
    final found = _nearUncached(px, py, radius);
    _nearKept[memoKey] = found;
    return found;
  }

  final Map<int, _Near> _nearKept = {};

  _Near _nearUncached(int px, int py, int radius) {
    if (!_ready) _prepare();
    final all = enemies, xs = _enemyX, ys = _enemyY;
    final n = all.length;
    // The places of the enemies as numbers in two arrays, so the many that
    // are far are passed without looking at their unit and its position.
    final at = Int32List(n);
    var count = 0;
    for (var i = 0; i < n; i++) {
      if ((xs[i] - px).abs() + (ys[i] - py).abs() <= radius) at[count++] = i;
    }
    // (A list of its size at once: no growing.)
    final out = count == 0 ? <Unit>[] : List<Unit>.filled(count, all[at[0]], growable: true);
    for (var j = 1; j < count; j++) {
      out[j] = all[at[j]];
    }
    // What a question about a tile asks of each enemy, in the order of [out]:
    // where it stands, how far it strikes from there and with all its actions
    // (-1: not at all), and how many strikes it makes if the tile is within
    // its reach (as [_strikesOn]).
    // (The place and the farthest it strikes from are one array, four numbers
    // each: most enemies are passed with one test on them.)
    final xyl = Int32List(count * 4);
    final reach = Int32List(count), outer = Int32List(count), inReach = Int32List(count);
    final turns = _enemyTurns, reaches = _enemyReach, actions = _enemyActions;
    for (var j = 0; j < count; j++) {
      final i = at[j];
      xyl[4 * j] = xs[i];
      xyl[4 * j + 1] = ys[i];
      final k = turns[i];
      if (k == 0) {
        reach[j] = -1;
        outer[j] = -1;
        xyl[4 * j + 2] = -1;
      } else {
        reach[j] = reaches[i];
        outer[j] = k >= 2 ? reaches[i] + actions[i] : -1;
        inReach[j] = k >= 2 ? 2 : 1;
        xyl[4 * j + 2] = outer[j] > reach[j] ? outer[j] : reach[j];
      }
    }
    return _Near(out, at.sublist(0, count), xyl, reach, outer, inReach);
  }

  bool _ready = false;
  // For each enemy: where it stands, the turns it gets before mine, how far
  // it strikes, its actions, and its strength (worked out when first asked).
  Int32List _enemyX = Int32List(0), _enemyY = Int32List(0);
  Int32List _enemyTurns = Int32List(0), _enemyReach = Int32List(0), _enemyActions = Int32List(0);
  Float64List _enemyPower = Float64List(0);
  Uint8List _enemyPowerKnown = Uint8List(0);

  void _prepare() {
    final all = enemies, n = all.length;
    final xs = Int32List(n), ys = Int32List(n);
    final ks = Int32List(n), rs = Int32List(n), ms = Int32List(n);
    for (var i = 0; i < n; i++) {
      final e = all[i];
      xs[i] = e.position.x;
      ys[i] = e.position.y;
      ks[i] = turnsOf(e.ownerID);
      // Standing on its own land it goes twice as far (taken for the whole way, to be on the safe side).
      final stride = _stride(e) * (Territory.of(state).ownerAt(e.position) == e.ownerID ? 2 : 1);
      rs[i] = reachOf(e, stride: stride);
      ms[i] = e.maxActions * stride;
    }
    _enemyX = xs;
    _enemyY = ys;
    _enemyTurns = ks;
    _enemyReach = rs;
    _enemyActions = ms;
    _enemyPower = Float64List(n);
    _enemyPowerKnown = Uint8List(n);
    _ready = true;
  }

  // The unit and the enemies near it the damages below were worked out for.
  Unit? _damageUnit;
  _Near? _damageNear;
  Float64List _damages = Float64List(0);
  Uint8List _damageKnown = Uint8List(0);

  /// [incoming] for the enemies of [near]: the damage of each enemy on [unit]
  /// is the same on every tile (it is kept for the unit and the enemies asked last).
  double _incomingNear(Unit unit, Position p, _Near near) {
    if (!_ready) _prepare();
    final at = near.at, count = at.length;
    if (!identical(unit, _damageUnit) || !identical(near, _damageNear)) {
      _damageUnit = unit;
      _damageNear = near;
      _damages = Float64List(count);
      _damageKnown = Uint8List(count);
      _candSeen = 0;
      _candCount = -1;
    }
    final damages = _damages, known = _damageKnown, units = near.units;
    final xyl = near.xyl, reach = near.reach, inReach = near.inReach;
    final px = p.x, py = p.y;
    // The enemies that strike [p] (most do not: a loop of its own, small enough
    // to keep its numbers in registers), then their damages in the order of the list.
    // A unit asks about many tiles it can reach: from the second question on, a
    // big crowd is first cut down to the enemies that can strike any of them.
    var hits = -1;
    if (count >= _candMin) {
      if (_candCount < 0 && ++_candSeen == 2) _buildCandidates(unit, near, count);
      if (_candCount >= 0 && (px - _candX).abs() + (py - _candY).abs() <= _candActions) {
        hits = _hitsAtCandidates(px, py);
      }
    }
    if (hits < 0) hits = _hitsAt(xyl, count, px, py);
    final struck = _hitBuf;
    var sum = 0.0;
    for (var h = 0; h < hits; h++) {
      final j = struck[h];
      // How many strikes the enemy makes on [p] before my next turn (as
      // [_strikesOn]): within its own reach all it has, otherwise (within the
      // farther reach) one.
      final d = (xyl[4 * j] - px).abs() + (xyl[4 * j + 1] - py).abs();
      final strikes = d <= reach[j] ? inReach[j] : 1;
      double dmg;
      if (known[j] != 0) {
        dmg = damages[j];
      } else {
        dmg = damage(units[j], unit);
        damages[j] = dmg;
        known[j] = 1;
      }
      sum += strikes * dmg;
    }
    return sum;
  }

  /// Crowds of at least this many enemies are cut down for a unit (see [_buildCandidates]).
  static const _candMin = 48;

  // The unit's place and actions the candidates were made for, how many there
  // are (-1: not made), how often the unit's tiles were asked about for its
  // enemies, and the candidates: as [_Near.xyl] (four numbers each) and their
  // places in it.
  int _candX = 0, _candY = 0, _candActions = 0, _candCount = -1, _candSeen = 0;
  Int32List _candXyl = Int32List(256), _candAt = Int32List(64);

  /// The enemies of [near] that can strike a tile within the actions of [unit]
  /// from where it stands (the others strike none of the tiles it asks about),
  /// in the order of the list.
  void _buildCandidates(Unit unit, _Near near, int count) {
    if (_candAt.length < count) {
      _candAt = Int32List(count * 2);
      _candXyl = Int32List(count * 8);
    }
    final xyl = near.xyl, cxyl = _candXyl, cat = _candAt;
    final ux = unit.position.x, uy = unit.position.y, a = MovementRules.reachBudget(state, unit);
    var m = 0;
    for (var j = 0, k = 0; j < count; j++, k += 4) {
      final limit = xyl[k + 2];
      if (limit < 0 || (xyl[k] - ux).abs() + (xyl[k + 1] - uy).abs() > limit + a) continue;
      final c = 4 * m;
      cxyl[c] = xyl[k];
      cxyl[c + 1] = xyl[k + 1];
      cxyl[c + 2] = limit;
      cat[m++] = j;
    }
    _candX = ux;
    _candY = uy;
    _candActions = a;
    _candCount = m;
  }

  /// As [_hitsAt] for the candidates: the places (in [_hitBuf], ascending; how
  /// many) in the whole [_Near.xyl].
  int _hitsAtCandidates(int px, int py) {
    final m = _candCount;
    var out = _hitBuf;
    if (out.length < m) out = _hitBuf = Int32List(m * 2);
    final cxyl = _candXyl, cat = _candAt;
    var n = 0;
    for (var c = 0, k = 0; c < m; c++, k += 4) {
      final limit = cxyl[k + 2];
      final dx = cxyl[k] - px;
      if (dx > limit || -dx > limit) continue;
      if ((dx < 0 ? -dx : dx) + (cxyl[k + 1] - py).abs() <= limit) out[n++] = cat[c];
    }
    return n;
  }

  /// The places (in [_hitBuf], ascending; how many) of the enemies of a [_Near.xyl]
  /// that can strike (px, py): those within the farthest they strike from.
  static int _hitsAt(Int32List xyl, int count, int px, int py) {
    var out = _hitBuf;
    if (out.length < count) out = _hitBuf = Int32List(count * 2);
    var n = 0;
    for (var j = 0, k = 0; j < count; j++, k += 4) {
      // The farthest it strikes from (-1: not at all), then the distance in x
      // alone, which already rules out most.
      final limit = xyl[k + 2];
      final dx = xyl[k] - px;
      if (dx > limit || -dx > limit) continue;
      if ((dx < 0 ? -dx : dx) + (xyl[k + 1] - py).abs() <= limit) out[n++] = j;
    }
    return n;
  }

  static Int32List _hitBuf = Int32List(256);

  /// [enemyPowerAt] for the enemies of [near].
  double _enemyPowerNear(Position p, _Near near) {
    if (!_ready) _prepare();
    final at = near.at, count = at.length, power = _enemyPower, known = _enemyPowerKnown;
    final xyl = near.xyl;
    final px = p.x, py = p.y;
    final hits = _hitsAt(xyl, count, px, py);
    final struck = _hitBuf;
    var sum = 0.0;
    for (var h = 0; h < hits; h++) {
      final j = struck[h];
      final i = at[j];
      if (known[i] == 0) {
        power[i] = AiView.powerOf(state, enemies[i]);
        known[i] = 1;
      }
      sum += power[i];
    }
    return sum;
  }

  /// Strength of my own land and sea fighters within [radius] of [p].
  double myPowerNear(Position p, int radius) {
    // My fighters (never change) as numbers: where they stand and their
    // strength, in the order of the units.
    if (!_mineReady) {
      final xs = <int>[], ys = <int>[], power = <double>[];
      for (final u in state.units) {
        if (u.ownerID != me || !u.isCombatUnit || u.isAir || u.type == UnitType.commander) continue;
        xs.add(u.position.x);
        ys.add(u.position.y);
        power.add(AiView.powerOf(state, u));
      }
      _mineX = Int32List.fromList(xs);
      _mineY = Int32List.fromList(ys);
      _minePower = Float64List.fromList(power);
      _mineReady = true;
    }
    final xs = _mineX, ys = _mineY, power = _minePower;
    final px = p.x, py = p.y;
    var sum = 0.0;
    for (var i = 0, n = xs.length; i < n; i++) {
      if ((xs[i] - px).abs() + (ys[i] - py).abs() <= radius) sum += power[i];
    }
    return sum;
  }

  bool _mineReady = false;
  Int32List _mineX = Int32List(0), _mineY = Int32List(0);
  Float64List _minePower = Float64List(0);

  /// How good it is for [attacker] to hit [target]: killing comes first (it
  /// removes the enemy's damage from the next round), then the share of the
  /// target's health the hit takes, weighted by how dangerous the target is.
  double attackValue(Unit attacker, Unit target) {
    final dmg = damage(attacker, target);
    if (dmg <= 0) return -1e9;
    final threat = target.isCombatUnit ? 1 + target.attackValue / 10 : 0.6;
    final hp = target.currentHealth.clamp(1, 1 << 30);
    if (dmg >= hp) return 20 + 4 * threat;
    return 10 * threat * dmg / hp;
  }

  /// Share of its health a unit may expect to lose on a tile it walks to
  /// without striking, before the advance waits for the rest of the army.
  static const double safeShare = 0.35;

  /// My force near a tile must be this much stronger than the enemies that
  /// can strike it before a unit walks into their reach anyway.
  static const double pushRatio = 1.5;

  /// Where [unit] should stop on its way, given that [step] is where the plain
  /// advance would take it. Keeps the step if it is safe enough or if my army
  /// around it is clearly stronger than the enemies that can reach it (then
  /// the trade is worth it). Otherwise it waits at the edge of the enemy's
  /// reach: the reachable tile nearest to [goal] where it is safe, so the
  /// army gathers and strikes together instead of arriving one by one.
  /// Returns null to stay where it is.
  Position? safeAdvance(Unit unit, Position step, Position goal) {
    final local = _nearOf(step, 20);
    if (local.isEmpty) return step;
    final hp = unit.currentHealth.toDouble();
    if (_incomingNear(unit, step, local) < safeShare * hp) return step;
    if (myPowerNear(step, 5) >= pushRatio * _enemyPowerNear(step, local)) return step;
    final here = unit.position;
    final hereIncoming = _incomingNear(unit, here, local);
    Position? best;
    var bestD = here.manhattanDistance(goal);
    var bestIncoming = hereIncoming;
    PathFinder.reachable(state, unit, unit.actionsLeft).forEach((p, cost) {
      if (p == unit.position) return;
      final inc = _incomingNear(unit, p, local);
      final d = p.manhattanDistance(goal);
      if (inc < safeShare * hp) {
        // Safe: the nearest to the goal (or, standing in danger, any safe tile).
        if (d < bestD || (hereIncoming >= safeShare * hp && bestIncoming >= safeShare * hp)) {
          best = p;
          bestD = d;
          bestIncoming = inc;
        }
      } else if (hereIncoming >= safeShare * hp && inc < bestIncoming) {
        // In danger where it stands and nothing is safe: the least bad tile.
        best = p;
        bestIncoming = inc;
      }
    });
    return best;
  }

  /// The tile from which [unit] strikes [target] (within [range]), keeping
  /// [reserve] action points for the attack: among the reachable tiles in
  /// range, the one where the enemy's answer next turn hurts least (ties: the
  /// cheaper to reach). A ranged unit so fires from as far back as it can.
  /// [danger] tiles (e.g. under tower fire) are left out. Null if none.
  Position? standFor(Unit unit, Position target, int range,
      {int reserve = 1, bool Function(Position)? danger}) {
    bool bad(Position p) => danger != null && danger(p);
    final local = _nearOf(target, 20);
    Position? best;
    var bestScore = double.infinity;
    void consider(Position p, int cost) {
      if (p.manhattanDistance(target) > range || bad(p)) return;
      final score = _incomingNear(unit, p, local) + 0.01 * cost;
      if (score < bestScore) {
        bestScore = score;
        best = p;
      }
    }

    consider(unit.position, 0);
    final budget = unit.actionsLeft - reserve;
    if (unit.moveHalves > 2 * reserve) {
      PathFinder.reachable(state, unit, budget).forEach((p, cost) {
        if (p != unit.position) consider(p, cost);
      });
    }
    return best;
  }

  /// Where [unit], which has not struck this turn, should step to get out of
  /// the enemy's reach: null when it is safe where it stands, or when my force
  /// around it is clearly stronger (then it holds the line). Otherwise the
  /// reachable tile with the least expected damage (ties: nearest to [home]).
  Position? evade(Unit unit, Position? home) {
    final local = _nearOf(unit.position, 20);
    if (local.isEmpty) return null;
    final hp = unit.currentHealth.toDouble();
    final here = _incomingNear(unit, unit.position, local);
    if (here < safeShare * hp) return null;
    if (myPowerNear(unit.position, 5) >= pushRatio * _enemyPowerNear(unit.position, local)) return null;
    Position? best;
    var bestScore = here;
    PathFinder.reachable(state, unit, unit.actionsLeft).forEach((p, cost) {
      if (p == unit.position) return;
      final score = _incomingNear(unit, p, local) + (home == null ? 0 : 0.05 * p.manhattanDistance(home));
      if (score < bestScore) {
        bestScore = score;
        best = p;
      }
    });
    return best;
  }
}

/// The damages worked out, by key, in an open-addressing table of numbers (a
/// hash map answered each question with a hundred instructions). Every damage
/// is at least 1: [get] answers -1 for a key it does not hold.
final class _DamageTable {
  Int32List _keys = Int32List(256)..fillRange(0, 256, -1);
  Float64List _values = Float64List(256);
  int _used = 0;
  // Keys that do not fit in 31 bits (many players): kept in a map.
  final Map<int, double> _big = {};

  static int _slot(int key) => key ^ (key >> 9) ^ (key >> 19);

  double get(int key) {
    if (key < 0 || key > 0x7fffffff) return _big[key] ?? -1.0;
    final keys = _keys, mask = keys.length - 1;
    var i = _slot(key) & mask;
    while (true) {
      final k = keys[i];
      if (k == key) return _values[i];
      if (k == -1) return -1.0;
      i = (i + 1) & mask;
    }
  }

  void put(int key, double value) {
    if (key < 0 || key > 0x7fffffff) {
      _big[key] = value;
      return;
    }
    if ((_used + 1) * 2 > _keys.length) _grow();
    final keys = _keys, mask = keys.length - 1;
    var i = _slot(key) & mask;
    while (true) {
      final k = keys[i];
      if (k == key) {
        _values[i] = value;
        return;
      }
      if (k == -1) {
        keys[i] = key;
        _values[i] = value;
        _used++;
        return;
      }
      i = (i + 1) & mask;
    }
  }

  void _grow() {
    final oldKeys = _keys, oldValues = _values;
    final size = oldKeys.length * 2;
    final keys = Int32List(size)..fillRange(0, size, -1);
    final values = Float64List(size);
    final mask = size - 1;
    for (var j = 0; j < oldKeys.length; j++) {
      final k = oldKeys[j];
      if (k == -1) continue;
      var i = _slot(k) & mask;
      while (keys[i] != -1) {
        i = (i + 1) & mask;
      }
      keys[i] = k;
      values[i] = oldValues[j];
    }
    _keys = keys;
    _values = values;
  }
}

/// The enemies near a tile: their units, and their places in [Tactics.enemies].
final class _Near {
  _Near(this.units, this.at, this.xyl, this.reach, this.outer, this.inReach);
  final List<Unit> units;
  final Int32List at;
  // Per enemy of [units]: its place and the farthest it strikes (four numbers
  // each: x, y, that distance, unused), how far it strikes, how far with all
  // its actions, and its strikes when in reach (see [Tactics._nearUncached]).
  final Int32List xyl, reach, outer, inReach;
  bool get isEmpty => units.isEmpty;
}
