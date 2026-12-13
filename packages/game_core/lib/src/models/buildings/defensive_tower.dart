import 'dart:math';

import '../game_rng.dart';
import '../resource/resource.dart';
import '../units/unit.dart';
import 'building.dart';
import 'building_abilities.dart';
import '../map/position.dart';
import '../game/game_state.dart';
import '../../rules/combat_rules.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/research_rules.dart';
import '../combat/combat_system.dart';
import '../units/military/virtual_tower.dart';
import '../units/capabilities/combat_capability.dart';

class DefensiveTower extends Building implements DefensiveStructure {
  final int baseAttackValue;
  final String ownerID;
  
  DefensiveTower({
    required String id,
    required Position position,
    int level = 1,
    required this.baseAttackValue,
    int? maxHealth,
    int? currentHealth,
    required this.ownerID,
  }) : super(
          id: id,
          type: BuildingType.defensiveTower,
          position: position,
          level: level,
          maxHealth: maxHealth,
          currentHealth: currentHealth,
          ownerID: ownerID,
        );

  factory DefensiveTower.create(Position position, {int? baseAttackValue, required String ownerID}) {
    return DefensiveTower(
      id: GameRng.nextId(),
      position: position,
      baseAttackValue: baseAttackValue ?? 10,
      ownerID: ownerID,
    );
  }

  @override
  DefensiveTower copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
    int? baseAttackValue,
  }) {
    return DefensiveTower(
      id: id ?? this.id,
      position: position ?? this.position,
      level: level ?? this.level,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
      baseAttackValue: baseAttackValue ?? this.baseAttackValue,
    );
  }

  @override
  DefensiveTower upgrade() {
    return copyWith(
      level: level + 1,
      maxHealth: min((maxHealth * 1.2).round(), Resource.maxAmount),
      // keeps damage, adds the gain
      currentHealth: currentHealth + (min((maxHealth * 1.2).round(), Resource.maxAmount) - maxHealth),
      baseAttackValue: min((baseAttackValue * 1.3).round(), Resource.maxAmount), // 30% mehr Schaden pro Level
    );
  }

  @override
  DefensiveTower applyUpgradeValues() {
    // Beispiel: erhöhe den Angriffswert pro Level
    return copyWith(
      baseAttackValue: min((baseAttackValue * 1.3).round(), Resource.maxAmount),
    );
  }

  // DefensiveStructure implementation
  @override
  int get defenseBonus => 3 * level; // +3 Verteidigung pro Level

  @override
  int get garrisonCapacity => 2; // Fester Wert für Türme

  @override
  int get attackRange => 5; // Fixed tower range

  @override
  int get attackValue => min((baseAttackValue * (1 + (level - 1) * 0.3)).round(), Resource.maxAmount); // +30% pro Level

  /// Creates a virtual unit for tower attacks
  /// What one shot of this tower would do to [target] now (0: it cannot
  /// hit it), the same attack the tower makes at the end of the round.
  int damageTo(GameState state, Unit target, {int rangeBonus = 0}) {
    final after = CombatSystem.performAttack(state, _createVirtualAttackUnit(rangeBonus: rangeBonus), target);
    final left = GameState.unitById(after.units, target.id);
    return target.currentHealth - (left?.currentHealth ?? 0);
  }

  VirtualUnit _createVirtualAttackUnit({int rangeBonus = 0}) {
    return VirtualUnit(
      id: '${id}_virtual',
      position: position,
      maxActions: 1,
      actionsLeft: 1,
      isSelected: false,
      combatCapability: CombatCapability(
        attackValue: attackValue,
        defenseValue: 0,
        maxHealth: 999,
        attackRange: attackRange + rangeBonus,
      ),
      creationTurn: 0,
      hasBuiltSomething: false,
      ownerID: ownerID, // Pass the tower's owner ID to the virtual unit
    );
  }

  /// Fires once per round. Enemy units come first (fighters before workers,
  /// the nearest first); with no unit in range it shoots the nearest enemy
  /// building instead (barracks first, then towers, other buildings, walls).
  /// City centers are only ever captured, never shot down.
  GameState performAutoAttack(GameState state, {int rangeBonus = 0}) {
    var s = state;
    for (var shot = 0; shot < shots; shot++) {
      s = _fire(s, rangeBonus: rangeBonus);
    }
    return s;
  }

  /// How many shots a tower fires per round: 1 at levels 1 to 7, 2 from level 8,
  /// 3 from level 15, and so on.
  int get shots => 1 + (level - 1) ~/ 7;

  /// Kept for [_fire]: the units it may hit, filled anew on every call.
  static final List<Unit> _hits = [];

  GameState _fire(GameState state, {int rangeBonus = 0}) {
    final range = attackRange + rangeBonus;
    int dist(Position p) => p.manhattanDistance(position);

    // The target is the first unit after a sort by kind and distance; up to
    // 32 candidates that sort keeps the list order of equal ones, so the
    // first best one in the list is the target. More take the sort below.
    final all = state.units;
    // The units on the tiles within range, by place (the places of a tile
    // are in no order: of equal candidates the one with the smaller place,
    // the first in the list, wins). More than 32 candidates go through the
    // pass over the list below and its sort.
    {
      Unit? best;
      var bestFights = false;
      var bestDist = 0, bestAt = -1, count = 0;
      String? lastOwner;
      var lastWar = false;
      final px = position.x, py = position.y;
      for (var dx = -range; dx <= range && count <= 32; dx++) {
        final rest = range - dx.abs();
        for (var dy = -rest; dy <= rest; dy++) {
          final places = CombatRules.unitPlacesAt(all, px + dx, py + dy);
          if (places == null) continue;
          final d = dx.abs() + dy.abs();
          for (var j = 0; j < places.length; j++) {
            final i = places[j];
            final u = all[i];
            if (u.isAir) continue;
            final owner = u.ownerID;
            if (!identical(owner, lastOwner)) {
              lastOwner = owner;
              lastWar = DiplomacyRules.atWar(state, ownerID, owner);
            }
            if (!lastWar || state.isEmbarked(u.id)) continue;
            count++;
            final fights = u.isCombatUnit;
            if (best == null ||
                (fights && !bestFights) ||
                (fights == bestFights && (d < bestDist || d == bestDist && i < bestAt))) {
              best = u;
              bestFights = fights;
              bestDist = d;
              bestAt = i;
            }
          }
        }
      }
      if (best != null && count <= 32) {
        return CombatSystem.performAttack(
            state, _createVirtualAttackUnit(rangeBonus: rangeBonus), best);
      }
      if (count == 0) return _fireAtBuilding(state, range, rangeBonus);
    }
    Unit? best;
    var bestFights = false;
    var bestDist = 0;
    var count = 0;
    String? lastOwner;
    var lastWar = false;
    // Every unit that may be hit, in list order (for the sort below).
    final hits = _hits..clear();
    for (var i = 0; i < all.length; i++) {
      final u = all[i];
      final d = dist(u.position);
      if (d > range || u.isAir) continue;
      final owner = u.ownerID;
      if (!identical(owner, lastOwner)) {
        lastOwner = owner;
        lastWar = DiplomacyRules.atWar(state, ownerID, owner);
      }
      if (!lastWar || state.isEmbarked(u.id)) continue;
      count++;
      hits.add(u);
      final fights = u.isCombatUnit;
      if (best == null || (fights && !bestFights) || (fights == bestFights && d < bestDist)) {
        best = u;
        bestFights = fights;
        bestDist = d;
      }
    }
    if (best != null && count <= 32) {
      return CombatSystem.performAttack(
          state, _createVirtualAttackUnit(rangeBonus: rangeBonus), best);
    }
    if (count > 32) {
      final units = hits.sublist(0)
        ..sort((a, b) {
          final byKind = (b.isCombatUnit ? 1 : 0).compareTo(a.isCombatUnit ? 1 : 0);
          return byKind != 0 ? byKind : dist(a.position).compareTo(dist(b.position));
        });
      return CombatSystem.performAttack(
          state, _createVirtualAttackUnit(rangeBonus: rangeBonus), units.first);
    }

    return _fireAtBuilding(state, range, rangeBonus);
  }

  /// With no unit to hit: the nearest enemy building in range by kind.
  GameState _fireAtBuilding(GameState state, int range, int rangeBonus) {
    int dist(Position p) => p.manhattanDistance(position);
    int priority(Building b) => switch (b.type) {
          BuildingType.barracks => 0,
          BuildingType.defensiveTower => 1,
          BuildingType.wall => 3,
          _ => 2,
        };
    final buildings = state.buildings;
    final targets = <Building>[];
    for (var i = 0; i < buildings.length; i++) {
      final b = buildings[i];
      if (dist(b.position) <= range &&
          b.type != BuildingType.cityCenter &&
          DiplomacyRules.atWar(state, ownerID, b.ownerID)) {
        targets.add(b);
      }
    }
    targets.sort((a, b) {
        final byPriority = priority(a).compareTo(priority(b));
        return byPriority != 0 ? byPriority : dist(a.position).compareTo(dist(b.position));
      });
    if (targets.isEmpty) return state;

    final target = targets.first;
    // The fortification mastery makes the tower hit buildings harder too (the
    // same factor as against units).
    final health = target.currentHealth - ResearchRules.towerDamage(state, ownerID, attackValue);
    if (health <= 0) return state.withoutBuilding(target);
    return state.copyWith(
      buildings: state.buildings
          .map((b) => b.id == target.id ? b.copyWith(currentHealth: health) : b)
          .toList(),
    );
  }

  @override
  List<Object?> get props => [...super.props, baseAttackValue, ownerID];
}
