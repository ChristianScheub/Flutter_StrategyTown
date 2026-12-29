import 'dart:math';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../utils/amounts.dart';
import 'hud_style.dart';
import '../../l10n/engine_texts.dart';
import '../../l10n/player_names.dart';

/// What the screens say about buildings that fall by damage (towers,
/// fortresses, flak towers and city centres, see docs/tower-breach.md and
/// docs/city-fall.md): where the breach begins, what a capture would change.
/// Every number comes from the game's own rules.
abstract final class BuildingFall {
  /// The health below which the building is in breach (melee units next to it
  /// can take it).
  static int breachBelow(Building b) => (b.maxHealth * TowerBalance.breachShare).ceil();

  static bool applies(Building b) => CombatRules.fallsByDamage(b);

  /// One line on the state of the building: where the breach is, or that it
  /// is open.
  static String? note(Building? b, {bool mine = false}) {
    if (b == null || !applies(b)) return null;
    final who = mine ? tr('buildingFallText:enemyMelee') : tr('buildingFallText:meleeUnit');
    if (CombatRules.inBreach(b)) {
      return mine
          ? tr('buildingFallText:inBreachRepair', args: {'who': who})
          : tr('buildingFallText:inBreach', args: {'who': who});
    }
    return tr('buildingFallText:breachBelow', args: {'health': shortAmount(breachBelow(b)), 'who': who});
  }

  /// What a capture of [b] by [taker] changes, as short lines (empty when
  /// nothing is known). Cities: level, radius, buildings and loot.
  static List<String> captureFacts(GameState state, Building b, String taker) {
    if (!applies(b)) return const [];
    if (b is CityCenter) {
      final p = CityFall.preview(state, b.id, taker);
      if (p == null) return const [];
      return [
        ?capitalFact(state, b, taker),
        p.newRadius != p.oldRadius
            ? tr('buildingFallText:levelRadiusChange',
                args: {'from': p.oldLevel, 'to': p.newLevel, 'oldRadius': p.oldRadius, 'newRadius': p.newRadius})
            : tr('buildingFallText:levelChange', args: {'from': p.oldLevel, 'to': p.newLevel}),
        if (p.gainedBuildings.isNotEmpty) tr('buildingFallText:buildingGoes', count: p.gainedBuildings.length),
        if (lootText(p.loot) case final loot?)
          p.citiesBefore <= 1
              ? tr('buildingFallText:lastCity', args: {'loot': loot})
              : tr('buildingFallText:lootShare', args: {'loot': loot, 'cities': p.citiesBefore}),
      ];
    }
    final after = CombatRules.takenOver(state, b, taker);
    // (aircraft parked there are lost with their base; patrolling ones fly to another)
    final parked = after is Airfield &&
        AirBases.aircraftAt(state, b.ownerID, b.position).any((u) => AirPatrols.of(state, u) == null);
    return [
      // (an airfield never has a garrison to lose)
      tr(after is Airfield ? 'buildingFallText:levelHealth' : 'buildingFallText:levelHealthGarrison', args: {
        'level': b.effectiveLevel,
        'after': after.level,
        'hp': shortAmount(after.currentHealth),
        'max': shortAmount(after.maxHealth),
      }),
      if (parked) tr('buildingFallText:parkedLost'),
    ];
  }

  /// What taking the city [b] means for a capital (see [CapitalRules]); null for any other city, and in a mission.
  static String? capitalFact(GameState state, CityCenter b, String taker) {
    if (!CapitalRules.applies(state)) return null;
    final claim = CapitalRules.claimOnCity(state, b.id);
    if (claim == null) {
      return CityArea.capitalOf(state, b.ownerID)?.id == b.id
          ? tr('buildingFallText:theirCapital', args: {'rounds': CapitalRules.claimRounds})
          : null;
    }
    final loser = playerNameIn(state, claim.loser);
    if (claim.loser == taker) return tr('buildingFallText:capitalBack');
    if (state.diplomacy.status(claim.loser, taker) == DiplomaticStatus.alliance) return tr('buildingFallText:capitalReturns', args: {'loser': loser});
    final rounds = max(claim.lastRound - state.turn, CapitalRules.holdRounds);
    return tr('buildingFallText:capitalStill', args: {'loser': loser}, count: rounds);
  }

  /// "120 food, 40 wood" (null when nothing).
  static String? lootText(Map<ResourceType, int> loot) {
    final parts = [
      for (final e in loot.entries)
        if (e.value > 0) '${shortAmount(e.value)} ${e.key.wordIn(null)}',
    ];
    return parts.isEmpty ? null : parts.join(', ');
  }
}

/// A health bar with the breach line at a quarter for buildings that fall by
/// damage; red inside the breach.
class BreachBar extends StatelessWidget {
  final int hp, max;
  final double height;

  /// Whether the building falls by damage (the line and the red are shown).
  final bool falls;

  const BreachBar({super.key, required this.hp, required this.max, this.height = 8, this.falls = false});

  @override
  Widget build(BuildContext context) {
    final f = max <= 0 ? 0.0 : (hp / max).clamp(0.0, 1.0);
    final breach = falls && hp < max * TowerBalance.breachShare;
    final color = breach ? HudStyle.bad : (f > 0.5 ? HudStyle.good : (f > 0.25 ? const Color(0xFFE8C25A) : HudStyle.bad));
    return Semantics(
      label: falls
          ? (breach
              ? context.t('buildingFall:healthInBreach', args: {'hp': hp, 'max': max})
              : context.t('buildingFall:healthBelowQuarter', args: {'hp': hp, 'max': max}))
          : context.t('buildingFall:health', args: {'hp': hp, 'max': max}),
      child: SizedBox(
        height: height,
        child: Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Stack(fit: StackFit.expand, children: [
              const ColoredBox(color: Color(0x33FFFFFF)),
              FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: f, child: ColoredBox(color: color)),
            ]),
          ),
          if (falls)
            Align(
              alignment: Alignment(-1 + 2 * TowerBalance.breachShare, 0),
              child: Container(key: const ValueKey('breachLine'), width: 3, height: height + 5, color: HudStyle.gold),
            ),
        ]),
      ),
    );
  }
}
