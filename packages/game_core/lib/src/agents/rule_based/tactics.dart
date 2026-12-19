import 'dart:typed_data';

import '../../models/combat/combat_system.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../../rules/diplomacy_rules.dart';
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
        enemies = [
          for (final u in state.units)
            if (u.isCombatUnit &&
                u.type != UnitType.virtualTower &&
                DiplomacyRules.atWar(state, me, u.ownerID) &&
                !state.isEmbarked(u.id))
              u,
        ];

  /// Damage by (attacker owner, attacker type, defender owner, defender type):
  /// it only depends on those and on research, which does not change in a turn.
  final Map<int, double> _damage = {};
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
  static int reachOf(Unit u) => u.maxActions - 1 + (u.combatCapability?.attackRange ?? 1);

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
  bool get enemiesWait =>
      _orderOn && enemies.every((e) => turnsOf(e.ownerID) == 0);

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
    final r = reachOf(e);
    if (d <= r) return k >= 2 ? 2 : 1;
    if (k >= 2 && d <= r + e.maxActions) return 1;
    return 0;
  }

  /// The damage [attacker] does to [defender] in one attack (the rules' formula).
  double damage(Unit attacker, Unit defender) {
    final cap = attacker.combatCapability;
    if (cap == null || !CombatSystem.canHit(attacker, defender)) return 0;
    const n = 128;
    final key = ((_ownerIndex(attacker.ownerID) * n + attacker.type.index) * 64 + _ownerIndex(defender.ownerID)) * n +
        defender.type.index;
    // The ranks of both (three each) belong to the key: they change the damage.
    final ranked = key * 9 + VeteranRules.rankOf(attacker).index * 3 + VeteranRules.rankOf(defender).index;
    // A garrisoned defender (or one on its own land behind in eras) depends
    // on its tile: worked out on its own.
    final garrisoned = CombatSystem.extraDefence(state, attacker, defender) > 0;
    final cached = garrisoned ? null : _damage[ranked];
    if (cached != null) return cached;
    final raw = CombatSystem.rawDamage(state, attacker, defender);
    final a = 1 + ResearchRules.attackBonus(state, attacker.ownerID, attacker.type);
    final d = 1 + ResearchRules.defenceBonus(state, defender.ownerID, defender.type);
    final kind = attacker.spec.strongAgainst[defender.spec.domain] ?? 1.0;
    final rank = VeteranRules.attackFactor(attacker);
    final value = VeteranRules.roundWithRank(raw * a * kind / d, raw * a * rank * kind / d).clamp(1, Resource.maxAmount).toDouble();
    return garrisoned ? value : _damage[ranked] = value;
  }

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
  List<Unit> near(Position p, int radius) {
    final out = <Unit>[];
    final px = p.x, py = p.y, all = enemies;
    // The places of the enemies as numbers in two arrays (made on the first
    // question: the list never changes), so the many that are far are passed
    // without looking at their unit and its position.
    var xs = _enemyX, ys = _enemyY;
    if (xs == null || ys == null) {
      final n = all.length;
      xs = _enemyX = Int32List(n);
      ys = _enemyY = Int32List(n);
      for (var i = 0; i < n; i++) {
        final q = all[i].position;
        xs[i] = q.x;
        ys[i] = q.y;
      }
    }
    for (var i = 0, n = all.length; i < n; i++) {
      if ((xs[i] - px).abs() + (ys[i] - py).abs() <= radius) out.add(all[i]);
    }
    return out;
  }

  Int32List? _enemyX, _enemyY;

  /// Strength of my own land and sea fighters within [radius] of [p].
  double myPowerNear(Position p, int radius) {
    var sum = 0.0;
    for (final u in state.units) {
      if (u.ownerID != me || !u.isCombatUnit || u.isAir || u.type == UnitType.commander) continue;
      if (u.position.manhattanDistance(p) <= radius) sum += AiView.powerOf(state, u);
    }
    return sum;
  }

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
    final local = near(step, 20);
    if (local.isEmpty) return step;
    final hp = unit.currentHealth.toDouble();
    if (incoming(unit, step, among: local) < safeShare * hp) return step;
    if (myPowerNear(step, 5) >= pushRatio * enemyPowerAt(step, among: local)) return step;
    final here = unit.position;
    final hereIncoming = incoming(unit, here, among: local);
    Position? best;
    var bestD = here.manhattanDistance(goal);
    var bestIncoming = hereIncoming;
    PathFinder.reachable(state, unit, unit.actionsLeft).forEach((p, cost) {
      if (cost == 0) return;
      final inc = incoming(unit, p, among: local);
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
    final local = near(target, 20);
    Position? best;
    var bestScore = double.infinity;
    void consider(Position p, int cost) {
      if (p.manhattanDistance(target) > range || bad(p)) return;
      final score = incoming(unit, p, among: local) + 0.01 * cost;
      if (score < bestScore) {
        bestScore = score;
        best = p;
      }
    }

    consider(unit.position, 0);
    final budget = unit.actionsLeft - reserve;
    if (budget > 0) {
      PathFinder.reachable(state, unit, budget).forEach((p, cost) {
        if (cost > 0) consider(p, cost);
      });
    }
    return best;
  }

  /// Where [unit], which has not struck this turn, should step to get out of
  /// the enemy's reach: null when it is safe where it stands, or when my force
  /// around it is clearly stronger (then it holds the line). Otherwise the
  /// reachable tile with the least expected damage (ties: nearest to [home]).
  Position? evade(Unit unit, Position? home) {
    final local = near(unit.position, 20);
    if (local.isEmpty) return null;
    final hp = unit.currentHealth.toDouble();
    final here = incoming(unit, unit.position, among: local);
    if (here < safeShare * hp) return null;
    if (myPowerNear(unit.position, 5) >= pushRatio * enemyPowerAt(unit.position, among: local)) return null;
    Position? best;
    var bestScore = here;
    PathFinder.reachable(state, unit, unit.actionsLeft).forEach((p, cost) {
      if (cost == 0) return;
      final score = incoming(unit, p, among: local) + (home == null ? 0 : 0.05 * p.manhattanDistance(home));
      if (score < bestScore) {
        bestScore = score;
        best = p;
      }
    });
    return best;
  }
}
