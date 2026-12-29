import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';
import '../../l10n/app_texts.dart';
import '../../utils/amounts.dart';

/// What a building that shoots by itself does: towers, fortresses (they fire
/// like a tower of their level), flak towers and airfields from the level with
/// their own flak (aircraft only). Range includes the owner's research.
class TowerFire {
  final int damage;
  final int range;
  final int shots;
  final bool airOnly;

  /// The level from which it fires one shot more (null: never).
  final int? nextShotAt;

  const TowerFire({
    required this.damage,
    required this.range,
    required this.shots,
    this.airOnly = false,
    this.nextShotAt,
  });

  static TowerFire? of(GameState state, Building b) {
    final bonus = ResearchRules.towerRangeBonus(state, b.ownerID);
    final level = b.effectiveLevel;
    if (b is FlakTower) {
      final shots = AirDefence.shotsOfLevel(level);
      return TowerFire(
        damage: AirDefence.attackOfLevel(level),
        range: AirDefence.rangeOfLevel(level) + bonus,
        shots: shots,
        airOnly: true,
        // (a further shot at level 8 and at level 15, no more)
        nextShotAt: shots < AirDefence.shotsOfLevel(b.maxLevel ?? level) ? 1 + shots * 7 : null,
      );
    }
    if (b.type == BuildingType.airfield && level >= AirDefence.airfieldFlakLevel) {
      return TowerFire(
        damage: AirDefence.attackOfLevel(math.min(AirDefence.airfieldFlakTop, level - AirDefence.airfieldFlakLevel + 1)),
        range: FlakTower.baseRange + bonus,
        shots: 1,
        airOnly: true,
      );
    }
    final DefensiveTower? tower = b is DefensiveTower
        ? b
        : b.type == BuildingType.fortress
            // Made directly (not with create): no id is drawn from the game's random numbers.
            ? DefensiveTower(id: '', position: b.position, level: b.level, baseAttackValue: 10, ownerID: b.ownerID)
            : null;
    if (tower == null) return null;
    return TowerFire(
      damage: tower.attackValue,
      range: tower.attackRange + bonus,
      shots: tower.shots,
      nextShotAt: 1 + tower.shots * 7,
    );
  }

  String get shotsText => tr('fireStatsText:shotsPerRound', count: shots);

  /// What it aims at.
  String get targets => airOnly ? tr('fireStatsText:hitsAircraftOnly') : tr('fireStatsText:hitsUnitsThenBuildings');
}

/// A row of small stats: attack, defence, range, shots per round.
class FireStats extends StatelessWidget {
  final int? attack;
  final int? defence;
  final int? range;
  final int? shots;

  /// Tooltip on the shots ("2 shots from level 8").
  final String? shotsTip;
  final String? trailing;

  /// How many units [attack] and [defence] add up (a troop); 1: one unit.
  final int of;
  final Color color;
  final double size;

  const FireStats({
    super.key,
    this.attack,
    this.defence,
    this.range,
    this.shots,
    this.shotsTip,
    this.trailing,
    this.of = 1,
    required this.color,
    this.size = 12.5,
  });

  /// For a combat unit, with its moves per round.
  factory FireStats.unit(Unit u, {required Color color, double size = 12.5, bool moves = true}) => FireStats(
        attack: u.attackValue,
        defence: u.defenseValue,
        range: u.combatCapability?.attackRange,
        trailing: moves ? tr('fireStatsText:movesCount', count: u.maxActions) : null,
        color: color,
        size: size,
      );

  /// For a troop: the attack and defence of all its units added up (what
  /// it strikes and holds with together), the range and moves of its kind.
  factory FireStats.troop(List<Unit> units, {required Color color, double size = 12.5, bool moves = true}) {
    final u = units.first;
    return FireStats(
      attack: units.fold<int>(0, (n, x) => n + x.attackValue),
      defence: units.fold<int>(0, (n, x) => n + x.defenseValue),
      range: u.combatCapability?.attackRange,
      trailing: moves ? tr('fireStatsText:movesCount', count: u.maxActions) : null,
      of: units.length,
      color: color,
      size: size,
    );
  }

  /// For a shooting building.
  factory FireStats.tower(TowerFire f, {required Color color, double size = 12.5}) => FireStats(
        attack: f.damage,
        range: f.range,
        shots: f.shots,
        shotsTip: f.nextShotAt == null
            ? null
            : tr('fireStatsText:shotsFromLevel', args: {'shots': f.shots + 1, 'level': f.nextShotAt!}),
        color: color,
        size: size,
      );

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(color: color, fontSize: size);
    final icon = size + 1.5;
    Widget item(IconData i, String text, String tip, String key) => Tooltip(
          message: tip,
          child: Row(key: ValueKey('stat-$key'), mainAxisSize: MainAxisSize.min, children: [
            Icon(i, size: icon, color: color),
            Text(' $text', style: style),
          ]),
        );
    return Wrap(spacing: 10, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (attack != null)
        item(Icons.flash_on_rounded, shortAmount(attack!),
            of > 1 ? context.t('fireStats:attackAll', args: {'count': of}) : context.t('fireStats:attack'), 'attack'),
      if (defence != null)
        item(Icons.shield_outlined, shortAmount(defence!), of > 1 ? context.t('fireStats:defenceAll', args: {'count': of}) : context.t('fireStats:defence'), 'defence'),
      if (range != null) item(Icons.gps_fixed_rounded, '$range', context.t('fireStats:range'), 'range'),
      if (shots != null) item(Icons.repeat_rounded, context.t('fireStats:perRoundShort', args: {'shots': shots!}), shotsTip ?? context.t('fireStats:shotsPerRound'), 'shots'),
      if (trailing != null) Text(trailing!, style: style),
    ]);
  }
}
