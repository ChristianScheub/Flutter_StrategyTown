import 'dart:math';

import '../../rules/air/air_ground.dart';
import '../../rules/combat_rules.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/fog_of_war.dart';
import '../../rules/research_rules.dart';
import '../../rules/stealth_rules.dart';
import '../../rules/strike_rules.dart';
import '../../rules/tower_balance.dart';
import '../combat/combat_system.dart';
import '../game/game_state.dart';
import '../game_rng.dart';
import '../map/position.dart';
import '../resource/resource.dart';
import '../same_sort.dart';
import '../units/capabilities/combat_capability.dart';
import '../units/military/virtual_tower.dart';
import '../units/unit.dart';
import 'building.dart';
import 'building_abilities.dart';

class DefensiveTower extends Building implements DefensiveStructure {
  final int baseAttackValue;
  @override
  // ignore: overridden_fields
  final String ownerID;
  
  DefensiveTower({
    required super.id,
    required super.position,
    super.level,
    required this.baseAttackValue,
    super.maxHealth,
    super.currentHealth,
    required this.ownerID,
  }) : super(
          type: BuildingType.defensiveTower,
          ownerID: ownerID,
        );

  factory DefensiveTower.create(Position position, {int? baseAttackValue, required String ownerID}) {
    return DefensiveTower(
      id: GameRng.nextId(),
      position: position,
      baseAttackValue: baseAttackValue ?? TowerBalance.baseAttack,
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
    final newMax = min((maxHealth * TowerBalance.healthGrowth).round(), Resource.maxAmount);
    return copyWith(
      level: level + 1,
      maxHealth: newMax,
      // keeps damage, adds the gain
      currentHealth: currentHealth + (newMax - maxHealth),
    );
  }

  /// The attack grows with the level in [attackValue] alone (one factor), so
  /// nothing is added to [baseAttackValue] here.
  @override
  DefensiveTower applyUpgradeValues() => this;

  // DefensiveStructure implementation
  @override
  int get defenseBonus => TowerBalance.garrisonDefencePerLevel * level; // +3 defence per level

  @override
  int get garrisonCapacity => TowerBalance.garrisonRoom;

  @override
  int get attackRange => 5; // Fixed tower range

  @override
  int get attackValue => attackAt(baseAttackValue, level);

  /// The attack of a tower of [level] with the level-1 attack [base]:
  /// base x 1.3^(level - 1), at most [Resource.maxAmount].
  static int attackAt(int base, int level) {
    final v = base * pow(TowerBalance.attackGrowth, level - 1);
    return v >= Resource.maxAmount ? Resource.maxAmount : v.round();
  }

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
        maxHealth: Resource.maxAmount,
        attackRange: attackRange + rangeBonus,
      ),
      creationTurn: 0,
      hasBuiltSomething: false,
      ownerID: ownerID, // Pass the tower's owner ID to the virtual unit
    );
  }

  /// Fires [shots] shots per round. Enemy units come first (fighters before
  /// workers, the nearest first); each shot hits another tile than the shots
  /// before it, and its damage goes through all the units of that tile (the
  /// lowest health first), a unit that falls passing the rest on to the next
  /// ([CombatSystem.stackHits]). With no unit in range it shoots the nearest enemy
  /// building instead (barracks first, then towers, other buildings, walls).
  /// City centers are only ever captured, never shot down.
  GameState performAutoAttack(GameState state, {int rangeBonus = 0}) {
    var s = state;
    final used = <int>{};
    // A tower sees what its owner's side sees (6.2.2 rule 8): the stealth units that no detector of the side found are not shot at
    // (and are not exposed by it), a detector next to the tower is what makes the fire work. Worked out once for the round's shots.
    final concealed = StealthRules.anyStealth(state.units)
        ? StealthRules.concealedFrom(state, Vision.sideOf(state, ownerID))
        : const <String>{};
    for (var shot = 0; shot < shots; shot++) {
      s = _fire(s, used, rangeBonus: rangeBonus, concealed: concealed);
    }
    return s;
  }

  /// How many shots a tower fires per round: 1 at levels 1 to 7, 2 from level 8,
  /// 3 from level 15, and so on.
  int get shots => 1 + (level - 1) ~/ 7;

  static int _tileKey(int x, int y) => (x + 16384) * 32768 + (y + 16384);

  /// The units a shot at the tile ([x], [y]) hits: the units on the ground (aircraft parked on an airfield with them) of
  /// players this tower's owner is at war with (not embarked), by list order.
  List<Unit> stackAt(GameState state, int x, int y, {Set<String> concealed = const {}}) {
    final places = CombatRules.unitPlacesAt(state.units, x, y);
    if (places == null) return const [];
    final sorted = places.length > 1 ? (List<int>.of(places)..sort()) : places;
    final out = <Unit>[];
    for (final i in sorted) {
      final u = state.units[i];
      if (u.isAir && !AirGround.isParked(state, u) || state.isEmbarked(u.id)) continue;
      if (concealed.isNotEmpty && concealed.contains(u.id)) continue;
      if (!DiplomacyRules.atWar(state, ownerID, u.ownerID)) continue;
      out.add(u);
    }
    return out;
  }

  /// The tile the next shot aims at: the tiles in range with an enemy on
  /// them, a tile with a fighter before one with workers only, the nearest
  /// first, then the one whose first unit is first in the list. Tiles in
  /// [used] (hit by earlier shots of this round) are left out. Null if none.
  Position? targetTile(GameState state, {int rangeBonus = 0, Set<int> used = const {}, Set<String> concealed = const {}}) {
    final range = attackRange + rangeBonus;
    final all = state.units;
    final px = position.x, py = position.y;
    Position? best;
    var bestFights = false;
    var bestDist = 0, bestAt = -1;
    String? lastOwner;
    var lastWar = false;
    for (var dx = -range; dx <= range; dx++) {
      final rest = range - dx.abs();
      for (var dy = -rest; dy <= rest; dy++) {
        final places = CombatRules.unitPlacesAt(all, px + dx, py + dy);
        if (places == null || used.contains(_tileKey(px + dx, py + dy))) continue;
        var fights = false;
        var first = -1; // first unit of the kind that decides the tile
        for (var j = 0; j < places.length; j++) {
          final i = places[j];
          final u = all[i];
          if (u.isAir && !AirGround.isParked(state, u)) continue;
          if (concealed.isNotEmpty && concealed.contains(u.id)) continue;
          final owner = u.ownerID;
          if (!identical(owner, lastOwner)) {
            lastOwner = owner;
            lastWar = DiplomacyRules.atWar(state, ownerID, owner);
          }
          if (!lastWar || state.isEmbarked(u.id)) continue;
          final f = u.isCombatUnit;
          if (first < 0 || (f && !fights) || (f == fights && i < first)) {
            first = i;
            fights = f;
          }
        }
        if (first < 0) continue;
        final d = dx.abs() + dy.abs();
        if (best == null ||
            (fights && !bestFights) ||
            (fights == bestFights && (d < bestDist || d == bestDist && first < bestAt))) {
          best = Position(x: px + dx, y: py + dy);
          bestFights = fights;
          bestDist = d;
          bestAt = first;
        }
      }
    }
    return best;
  }

  /// What one shot at the tile [at] would do now, unit by unit (see
  /// [CombatSystem.stackHits]): the same hits the shot makes.
  List<StackHit> previewShot(GameState state, Position at, {int rangeBonus = 0}) =>
      CombatSystem.stackHits(state, _createVirtualAttackUnit(rangeBonus: rangeBonus), stackAt(state, at.x, at.y));

  /// One shot: at the best tile not hit by an earlier shot of this round
  /// ([used], which gets the tile); when every tile with enemies on it was
  /// hit already, at the best one again; with no unit in range, at a building.
  GameState _fire(GameState state, Set<int> used, {int rangeBonus = 0, Set<String> concealed = const {}}) {
    final range = attackRange + rangeBonus;
    final at = targetTile(state, rangeBonus: rangeBonus, used: used, concealed: concealed) ??
        (used.isEmpty ? null : targetTile(state, rangeBonus: rangeBonus, concealed: concealed));
    if (at == null) return _fireAtBuilding(state, range, rangeBonus);
    used.add(_tileKey(at.x, at.y));
    return CombatSystem.performStackAttack(
        state, _createVirtualAttackUnit(rangeBonus: rangeBonus), stackAt(state, at.x, at.y, concealed: concealed));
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
    // Only the tiles in range are asked, not every building of the game; the order is that of the list.
    for (final i in CombatRules.buildingPlacesWithin(buildings, position, range)) {
      final b = buildings[i];
      if (b.type != BuildingType.cityCenter &&
          DiplomacyRules.atWar(state, ownerID, b.ownerID)) {
        targets.add(b);
      }
    }
    targets.sortSame((a, b) {
        final byPriority = priority(a).compareTo(priority(b));
        return byPriority != 0 ? byPriority : dist(a.position).compareTo(dist(b.position));
      });
    if (targets.isEmpty) return state;

    final target = targets.first;
    // The fortification mastery makes the tower hit buildings harder too (the
    // same factor as against units).
    final health = target.currentHealth - ResearchRules.towerDamage(state, ownerID, attackValue);
    if (health <= 0) return StrikeRules.onBuildingLost(state.withoutBuilding(target), target);
    return state.copyWith(
      buildings: CombatRules.buildingsReplaced(state.buildings, target.id, (b) => b.copyWith(currentHealth: health)),
    );
  }

  @override
  List<Object?> get props => [...super.props, baseAttackValue, ownerID];
}
