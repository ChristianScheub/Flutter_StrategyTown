// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../utils/amounts.dart';
import 'hud_style.dart';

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
    final who = mine ? 'an enemy melee unit' : 'a melee unit';
    if (CombatRules.inBreach(b)) return 'In breach: $who next to it can take it${mine ? '. Repair it' : ''}';
    return 'Breach below ${shortAmount(breachBelow(b))} health: then $who can take it';
  }

  /// What a capture of [b] by [taker] changes, as short lines (empty when
  /// nothing is known). Cities: level, radius, buildings and loot.
  static List<String> captureFacts(GameState state, Building b, String taker) {
    if (!applies(b)) return const [];
    if (b is CityCenter) {
      final p = CityFall.preview(state, b.id, taker);
      if (p == null) return const [];
      return [
        'Level ${p.oldLevel} → ${p.newLevel}'
            '${p.newRadius != p.oldRadius ? ', radius ${p.oldRadius} → ${p.newRadius}' : ''}',
        if (p.gainedBuildings.isNotEmpty) '${p.gainedBuildings.length} ${p.gainedBuildings.length == 1 ? 'building goes' : 'buildings go'} to you',
        if (lootText(p.loot) case final loot?)
          p.citiesBefore <= 1 ? 'Their last city: you take all their stores ($loot)' : 'Loot: $loot (1/${p.citiesBefore} of their stores)',
      ];
    }
    final after = CombatRules.takenOver(state, b, taker);
    return [
      'Level ${b.effectiveLevel} → ${after.level}, health ${shortAmount(after.currentHealth)}/${shortAmount(after.maxHealth)}, no garrison',
    ];
  }

  /// "120 food, 40 wood" (null when nothing).
  static String? lootText(Map<ResourceType, int> loot) {
    final parts = [
      for (final e in loot.entries)
        if (e.value > 0) '${shortAmount(e.value)} ${e.key.name}',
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
