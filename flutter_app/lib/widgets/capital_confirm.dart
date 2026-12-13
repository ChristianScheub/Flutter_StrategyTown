// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';
import '../utils/amounts.dart';

/// "Make capital": asks first, as the old capital may lose a level.
class CapitalConfirm {
  CapitalConfirm._();

  /// What changes, in a few lines.
  static List<String> lines(GameState state, CityCenter city) {
    final area = CityArea.of(state);
    final old = CityArea.capitalOf(state, city.ownerID);
    return [
      '${area.nameOf(city.id)} becomes your capital: only the capital grows to level ${CityArea.capitalLevel} '
          '(with ${CityArea.peopleNeededFor(CityArea.capitalLevel)} people) and gets a second landmark place.',
      if (old != null && old.level >= CityArea.capitalLevel)
        '${area.nameOf(old.id)} falls back to level ${CityArea.capitalLevel - 1}. Its landmarks stay.',
      'The capital can move again after ${CityArea.moveCapitalPause} rounds.',
    ];
  }

  /// Asks whether [city] should become the capital; true when confirmed.
  static Future<bool> ask(BuildContext context, GameState state, CityCenter city) async {
    final cost = CityArea.moveCapitalCost.entries.map((e) => '${shortCost(e.value)} ${e.key.name}').join(', ');
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('capital-dialog'),
        title: Text('Make ${CityArea.of(state).nameOf(city.id)} the capital?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final l in lines(state, city)) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(l)),
            Text('Costs $cost.', style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
        actions: [
          TextButton(
            key: const ValueKey('capital-cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            key: const ValueKey('capital-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(Icons.workspace_premium_rounded),
            label: const Text('Make capital'),
          ),
        ],
      ),
    );
    return yes ?? false;
  }
}
