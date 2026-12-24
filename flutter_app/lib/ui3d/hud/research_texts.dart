// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';

/// What a technology brings, in a few words ("cannon", "+20% production"),
/// for the line under its name.
String techBenefit(BuildContext context, Technology t) {
  int pct(double v) => (v * 100).round();
  final parts = <String>[
    for (final u in t.unlocksUnits) inSentence(context, u.nameIn(context)),
    for (final e in buildingRequiresTech.entries)
      if (e.value == t.id) inSentence(context, e.key.nameIn(context)),
  ];
  if (parts.isNotEmpty) return parts.take(2).join(', ');
  if (t.yieldBonus.isNotEmpty) {
    final values = t.yieldBonus.values.toSet();
    if (t.yieldBonus.length > 1 && values.length == 1) {
      return context.t('researchPhone:benefitOutput', args: {'percent': pct(values.first)});
    }
    final e = t.yieldBonus.entries.first;
    return context.t('researchPhone:benefitYield', args: {'percent': pct(e.value), 'kind': context.t('researchPhone:yield_${e.key.name}')});
  }
  String units(Map<UnitType, double> bonus) =>
      bonus.length == 1 ? inSentence(context, bonus.keys.first.nameIn(context, count: 2)) : context.t('researchPhone:benefitUnits');
  if (t.attackBonus.isNotEmpty) {
    return context.t('researchPhone:benefitAttack', args: {'unit': units(t.attackBonus), 'percent': pct(t.attackBonus.values.first)});
  }
  if (t.defenceBonus.isNotEmpty) {
    return context.t('researchPhone:benefitDefence', args: {'unit': units(t.defenceBonus), 'percent': pct(t.defenceBonus.values.first)});
  }
  if (t.healthBonus.isNotEmpty) {
    return context.t('researchPhone:benefitHealth', args: {'unit': units(t.healthBonus), 'percent': pct(t.healthBonus.values.first)});
  }
  if (t.researchTurnsSaved > 0) return context.t('researchPhone:benefitFaster', args: {'count': t.researchTurnsSaved});
  if (t.towerRange > 0) return context.t('researchPhone:benefitTower', args: {'count': t.towerRange});
  if (t.upkeepDiscount > 0) return context.t('researchPhone:benefitUpkeep', args: {'percent': pct(t.upkeepDiscount)});
  if (t.upgradeDiscount > 0) return context.t('researchPhone:benefitUpgrades');
  if (t.trainDiscount > 0) return context.t('researchPhone:benefitTraining');
  if (t.healAnywhere || t.healFraction != null) return context.t('researchPhone:benefitHealing');
  if (t.wallHealthBonus > 0 || t.wallDiscount > 0) return context.t('researchPhone:benefitWalls');
  // What has no short word: the first sentence of its description, without the full stop.
  final first = t.descriptionIn(context).split(RegExp(r'[.:]')).first.trim();
  return first.isEmpty ? t.nameIn(context) : inSentence(context, first);
}
