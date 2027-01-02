import 'dart:math' show max, min;

import 'package:game_core/ai_support.dart';

import '../../analysis/counter_picker.dart';
import '../../dials/ai_profile.dart';
import '../../perception/ai_view.dart';
import '../../perception/unit_places.dart';
import '../../planning/ai_plan.dart';
import '../../planning/ai_threat.dart';
import '../ai_module.dart';

/// Keeps an old army worth having (from Medium, `ArsenalSkill.upgradesUnits`): spends the surplus after recruitment on
/// units that stand rested at a trainer of their successor, and calls outdated ones home that have nothing better to do.
///
/// It runs before the army moves: an upgrade needs a rested unit, and who is upgraded or on the way home is drafted, so
/// that the army leaves it alone.
base class UnitUpgradeModule extends AiModule {
  final AiPlan plan;
  final int reserveIron;

  UnitUpgradeModule(super.t, {this.reserveIron = 0}) : plan = t.plan;

  /// What stays in the store.
  static const _foodFloor = 150, _woodFloor = 120, _ironFloor = 80;

  /// Upgrades a round; a strategic army is larger and may do more, and a very large one in proportion: one unit in
  /// [_shareOfArmy], so that it is through before the next generation comes.
  static const _perRound = 4, _perRoundStrategic = 8, _shareOfArmy = 12;

  /// From how far (tiles) units are called home: an army in the field is not turned back.
  static const _callReach = 14, _callReachAtWar = 6;

  void run() {
    if (!plan.profile.arsenal.upgradesUnits || !AiExperiment.onFor('unitUpgrade', s.playerId)) return;
    if (plan.phase == AiPhase.defend || plan.posture == Posture.defensive) return;
    final most = plan.strategicArmy
        ? max(_perRoundStrategic, AiView(s.state, s.playerId).army.length ~/ _shareOfArmy)
        : _perRound;
    final done = _upgrade(most);
    if (done < most && plan.economyGate) _callHome(min(most ~/ 2, most - done));
  }

  // ---- upgrading ----------------------------------------------------------------

  int _upgrade(int most) {
    final me = s.playerId;
    final state = s.state;
    final worth = _Worth(AiView(state, me), plan);
    final candidates = state.units.where((u) => u.ownerID == me && u.spec.successor != null && !t.drafted.contains(u.id) &&
        // (a galley keeps its ferry role)
        u.spec.capacity <= UnitSpecs.of(u.spec.successor!).capacity &&
        UnitUpgradeRules.canUpgrade(state, me, u.id) && worth.better(u)).toList()
      ..sortSame((a, b) {
        final rank = VeteranRules.rankOf(b).index.compareTo(VeteranRules.rankOf(a).index);
        if (rank != 0) return rank;
        final gain = worth.gain(b).compareTo(worth.gain(a));
        return gain != 0 ? gain : a.id.compareTo(b.id);
      });
    var count = 0;
    for (final u in candidates) {
      if (!_affordable(u)) continue;
      if (!s.upgradeUnit(u.id)) continue;
      t.drafted.add(u.id);
      if (++count == most) break;
    }
    return count;
  }

  /// Whether the store holds the price over what stays in it, and the farms feed the new unit.
  bool _affordable(Unit u) {
    final me = s.playerId;
    final state = s.state;
    final v = AiView(state, me);
    final next = u.spec.successor!;
    final cost = UnitUpgradeRules.price(u.type, next);
    int left(ResourceType r) => v.amount(r) - (cost[r] ?? 0);
    if (!plan.canSpend(v, cost) || left(ResourceType.food) < _foodFloor || left(ResourceType.wood) < _woodFloor ||
        left(ResourceType.iron) < _ironFloor || left(ResourceType.iron) < reserveIron) {
      return false;
    }
    final factor = ResearchRules.upkeepFactor(state, me);
    final net = UpkeepRules.netFood(state, me) + (u.spec.upkeep * factor).ceil() -
        (UnitSpecs.of(next).upkeep * factor).ceil();
    return net >= 0 || left(ResourceType.food) >= -net * 25;
  }

  // ---- the way home -------------------------------------------------------------

  /// Sends up to [most] outdated land units to the nearest building that upgrades them, while no enemy is near my land.
  void _callHome(int most) {
    final me = s.playerId;
    final v = AiView(s.state, me);
    if (v.threatsNear(radius: 9).isNotEmpty) return;
    final worth = _Worth(v, plan);
    final reach = plan.phase == AiPhase.attack ? _callReachAtWar : _callReach;
    final bases = <UnitType, List<Position>>{};
    List<Position> basesOf(UnitType next) => bases[next] ??= [
          for (final b in v.myBuildings)
            if (b is UnitTrainer &&
                (b as UnitTrainer).canTrainUnit(next) &&
                ResearchRules.canTrainAt(s.state, me, b as UnitTrainer, next) &&
                !v.underTowerFire(b.position))
              b.position,
        ];
    final ways = <(Unit, Position, int)>[];
    for (final u in v.army) {
      final next = u.spec.successor;
      if (next == null || t.drafted.contains(u.id) || u.spec.domain != UnitDomain.land || !u.canAct || u.actionsLeft < u.maxActions) continue;
      if (!ResearchRules.canTrain(s.state, me, next) || ObjectiveLibrary.bindsType(s.state, u.type) || !worth.better(u)) continue;
      Position? home;
      var far = reach + 1;
      for (final p in basesOf(next)) {
        final d = p.manhattanDistance(u.position);
        if (d < far) {
          far = d;
          home = p;
        }
      }
      // (who stands there already waits for the money, where the army wants it)
      if (home != null && far > UnitUpgradeRules.baseReach) ways.add((u, home, far));
    }
    ways.sortSame((a, b) => a.$3 != b.$3 ? a.$3.compareTo(b.$3) : a.$1.id.compareTo(b.$1.id));
    var sent = 0;
    for (final (unit, home, _) in ways) {
      if (sent >= most) break;
      if (!_affordable(unit)) continue;
      final u = UnitPlaces.find(s.state.units, unit.id);
      if (u == null) continue;
      final route = PathFinder.path(s.state, u, home);
      // A detour round water or closed land is not worth the march.
      if (route == null || route.isEmpty || route.length > 2 * reach) continue;
      final leg = MovementRules.legEnd(s.state, u, route);
      if (leg == null || !s.move(u.id, leg)) continue;
      t.drafted.add(u.id);
      sent++;
    }
  }
}

/// What the successor of a unit is worth against the army in sight.
final class _Worth {
  _Worth(AiView view, AiPlan plan)
      : _state = view.state,
        _enemy = CounterPicker.mixOf(view.enemyArmy),
        _weight = plan.profile.arsenal.counterWeight;

  final GameState _state;
  final Map<UnitType, int> _enemy;
  final double _weight;
  final Map<(UnitType, UnitType), bool> _better = {};

  /// A tile of range counts as two points: who shoots from afar is not struck back. Without it a machine-gun team would
  /// give up its range and its attack to become a carrier that is no stronger.
  static double _of(num attack, num defense, num health, int range) => 1.5 * attack + defense + health / 10 + 2 * range;

  /// The old values are read from the unit: the table has none for a few old types.
  static double _strengthOf(Unit u) {
    final now = u.combatCapability;
    return now == null ? 0 : _of(now.attackValue, now.defenseValue, now.maxHealth, now.attackRange);
  }

  /// The health counts with the bonuses of research, as that of the unit does.
  double _strengthOfNext(Unit u) {
    final type = u.spec.successor!, next = UnitSpecs.of(type);
    return _of(next.attack, next.defense, UnitUpgradeRules.healthOf(_state, u.ownerID, type), next.range);
  }

  /// What the upgrade adds in strength.
  double gain(Unit u) => _strengthOfNext(u) - _strengthOf(u);

  /// Whether the successor does at least as well as [u] against the army in sight: pikes stay pikes while horse comes. With
  /// nobody in sight only a successor that shoots less far and is weaker for it is refused.
  bool better(Unit u) {
    final now = u.combatCapability;
    if (now == null) return true;
    if (_enemy.isEmpty) return UnitSpecs.of(u.spec.successor!).range >= now.attackRange || gain(u) >= 0;
    final next = u.spec.successor!;
    return _better[(u.type, next)] ??= _score(next, _strengthOfNext(u)) >= _score(u.type, _strengthOf(u));
  }

  double _score(UnitType type, double strength) =>
      CounterPicker.score(type, enemy: _enemy, ownShare: 0, weight: _weight, strength: strength, cost: 1);
}
