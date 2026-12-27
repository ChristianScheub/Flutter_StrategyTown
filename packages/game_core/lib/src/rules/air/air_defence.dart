import 'dart:math' as math;

import '../../models/buildings/building.dart';
import '../../models/buildings/flak_tower.dart';
import '../../models/combat/combat_system.dart';
import '../../models/combat/counter_table.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../diplomacy_rules.dart';
import '../fog_of_war.dart';
import '../research_rules.dart';
import '../stealth_rules.dart';
import 'air_ground.dart';
import 'air_patrols.dart';

/// Something that fires at passing aircraft: a flak tower, the flak of an airfield, or a unit built for it.
class AirEmplacement {
  final String id;
  final String ownerId;

  /// The type name of the building or unit.
  final String type;
  final Position position;
  final int range;

  /// The shots left this round.
  final int shots;

  /// How hard it hits, before the target counts: the order of two emplacements that are reached at the same time.
  final int attack;

  /// What one shot does to [target], met in flight ([airborne]) or where it stands.
  final int Function(GameState state, Unit target, bool airborne) damage;

  const AirEmplacement({
    required this.id,
    required this.ownerId,
    required this.type,
    required this.position,
    required this.range,
    required this.shots,
    required this.attack,
    required this.damage,
  });

  bool reaches(Position at) => position.manhattanDistance(at) <= range;
}

/// Air defence that fires as aircraft come (concept "Air force with home bases", 6.2 and 6.3).
class AirDefence {
  AirDefence._();

  /// The level of an airfield from which it has flak of its own, and the flak tower level its flak grows to.
  static const int airfieldFlakLevel = 8;
  static const int airfieldFlakTop = 3;

  /// The units that fire by themselves at passing aircraft.
  static const Set<UnitType> units = {UnitType.mobileFlak, UnitType.samLauncher, UnitType.flakCruiser};

  /// The shots a flak tower of [level] has per round, as a tower's.
  static int shotsOfLevel(int level) => 1 + (level - 1) ~/ 7;

  /// The tiles a flak tower of [level] reaches, without research.
  static int rangeOfLevel(int level) => FlakTower.baseRange + (level >= 8 ? 1 : 0) + (level >= 15 ? 1 : 0);

  /// The attack of a flak tower of [level].
  static int attackOfLevel(int level) => (FlakTower.baseAttack * (1 + (level - 1) * 0.3)).round();

  /// The emplacement of [building], with its shots of the round, or null when it has none.
  static AirEmplacement? ofBuilding(GameState state, Building building) {
    final int range, shots, attack;
    final level = building.effectiveLevel;
    if (building.type == BuildingType.flakTower) {
      range = rangeOfLevel(level);
      shots = shotsOfLevel(level);
      attack = attackOfLevel(level);
    } else if (building.type == BuildingType.airfield && level >= airfieldFlakLevel) {
      range = FlakTower.baseRange;
      shots = 1;
      attack = attackOfLevel(math.min(airfieldFlakTop, level - airfieldFlakLevel + 1));
    } else {
      return null;
    }
    final owner = building.ownerID;
    return AirEmplacement(
      id: building.id,
      ownerId: owner,
      type: building.type.name,
      position: building.position,
      range: range + ResearchRules.towerRangeBonus(state, owner),
      shots: math.max(0, shots - (state.shotsUsed[building.id] ?? 0)),
      attack: attack,
      damage: (s, target, airborne) {
        final shot = ResearchRules.towerDamage(s, owner, attack);
        return !airborne && AirGround.isParked(s, target) ? (shot * CounterTable.maxMatchup).round() : shot;
      },
    );
  }

  /// The emplacement of [unit], or null when it does not fire by itself (or is aboard a boat).
  static AirEmplacement? ofUnit(GameState state, Unit unit) {
    if (!units.contains(unit.type) || state.isEmbarked(unit.id)) return null;
    return AirEmplacement(
      id: unit.id,
      ownerId: unit.ownerID,
      type: unit.type.name,
      position: unit.position,
      range: unit.combatCapability?.attackRange ?? 0,
      shots: math.max(0, 1 - (state.shotsUsed[unit.id] ?? 0)),
      attack: unit.combatCapability?.attackValue ?? 0,
      damage: (s, target, airborne) => CombatSystem.attackDamage(s, unit, target, airborne: airborne),
    );
  }

  /// Every emplacement with a shot left.
  static List<AirEmplacement> ready(GameState state) => [
        for (final b in state.buildings)
          if (ofBuilding(state, b) case final e? when e.shots > 0) e,
        for (final u in state.units)
          if (ofUnit(state, u) case final e? when e.shots > 0) e,
      ];

  /// Whether the side of [defender] finds [flyer] when it is at [at]: always, unless it has a stealth that is not exposed.
  static bool sees(GameState state, String defender, Unit flyer, Position at) {
    final stealth = flyer.spec.stealth;
    if (stealth == null || StealthRules.isExposed(state, flyer)) return true;
    return StealthRules.detectedAt(state, Vision.sideOf(state, defender), at, stealth, owner: flyer.ownerID);
  }

  /// Whether [defender] fires at aircraft of [flyerOwner].
  static bool hostile(GameState state, String defender, String flyerOwner) =>
      defender != flyerOwner && DiplomacyRules.atWar(state, defender, flyerOwner);

  /// The fire of the end of a round: every shot left goes at the nearest hostile aircraft in reach, parked or patrolling,
  /// that the firing side sees.
  static GameState endOfRound(GameState state) {
    var s = state;
    for (final e in ready(AirPatrols.deployed(state))) {
      for (var shot = 0; shot < e.shots; shot++) {
        final here = AirPatrols.deployed(s);
        Unit? target;
        var best = 1 << 30;
        for (final u in here.units) {
          if (!u.isAir || u.spec.expendable || !hostile(here, e.ownerId, u.ownerID)) continue;
          final d = e.position.manhattanDistance(u.position);
          if (d > e.range || d >= best || !sees(here, e.ownerId, u, u.position)) continue;
          target = u;
          best = d;
        }
        if (target == null) break;
        final unit = GameState.unitById(s.units, target.id)!;
        s = CombatSystem.damageUnit(s, unit, e.damage(here, target, false), e.ownerId);
      }
    }
    return s;
  }
}
