// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';
import '../l10n/app_texts.dart';
import '../utils/amounts.dart';
import '../l10n/engine_texts.dart';

/// "Make capital": asks first, as the old capital may lose a level.
class CapitalConfirm {
  CapitalConfirm._();

  /// What changes, in a few lines.
  static List<String> lines(BuildContext context, GameState state, CityCenter city) {
    final area = CityArea.of(state);
    final old = CityArea.capitalOf(state, city.ownerID);
    return [
      context.t('capitalConfirm:becomes', args: {
        'name': area.nameOf(city.id),
        'level': CityArea.capitalLevel,
        'people': CityArea.peopleNeededFor(CityArea.capitalLevel),
      }),
      if (old != null && old.level >= CityArea.capitalLevel)
        context.t('capitalConfirm:fallsBack', args: {'name': area.nameOf(old.id), 'level': CityArea.capitalLevel - 1}),
      context.t('capitalConfirm:canMove', args: {'rounds': CityArea.moveCapitalPause}),
      if (CapitalRules.claimOf(state, city.ownerID) != null) context.t('capitalConfirm:endsCountdown'),
    ];
  }

  /// Asks whether [city] should become the capital; true when confirmed.
  static Future<bool> ask(BuildContext context, GameState state, CityCenter city) async {
    final cost = CapitalRules.moveCost(state, city.ownerID)
        .entries
        .map((e) => '${shortCost(e.value)} ${e.key.wordIn(context)}')
        .join(', ');
    final doubled = CapitalRules.applies(state) ? CapitalRules.doublings(state, city.ownerID) : 0;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('capital-dialog'),
        title: Text(context.t('capitalConfirm:title', args: {'name': CityArea.of(state).nameOf(city.id)})),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final l in lines(context, state, city)) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(l)),
            Text(
                doubled == 0
                    ? context.t('capitalConfirm:costs', args: {'cost': cost})
                    : context.t('capitalConfirm:costsDoubled', args: {'cost': cost}, count: doubled),
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
        actions: [
          TextButton(
            key: const ValueKey('capital-cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.t('common:cancel')),
          ),
          FilledButton.icon(
            key: const ValueKey('capital-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(Icons.workspace_premium_rounded),
            label: Text(context.t('capitalConfirm:makeCapital')),
          ),
        ],
      ),
    );
    return yes ?? false;
  }
}
