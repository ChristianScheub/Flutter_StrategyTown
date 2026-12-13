// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../services/auto_upgrade/auto_upgrade_provider.dart';
import '../services/auto_upgrade/auto_upgrade_settings.dart';

/// The settings of the auto-upgrade: which buildings are raised by
/// themselves at the start of each round, how fast an upgrade must pay back
/// and how many are done per round. Opened from the game menu.
class AutoUpgradeSheet extends ConsumerWidget {
  const AutoUpgradeSheet({super.key});

  /// Shows the sheet over the game.
  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => const AutoUpgradeSheet(),
      );

  static const _names = {
    BuildingType.farm: ('Farms', '🌾'),
    BuildingType.mine: ('Mines', '⛏️'),
    BuildingType.lumberCamp: ('Lumber camps', '🪵'),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runner = ref.watch(autoUpgradeProvider);
    final s = runner.settings;
    final theme = Theme.of(context);
    return SingleChildScrollView(
      key: const ValueKey('autoUpgradeSheet'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Auto-upgrade', style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'At the start of each round the buildings below are upgraded for you, quickest payback first.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          for (final type in AutoUpgradeSettings.kinds)
            SwitchListTile(
              key: ValueKey('autoUpgrade-${type.name}'),
              contentPadding: EdgeInsets.zero,
              visualDensity: VisualDensity.standard,
              title: Text('${_names[type]!.$2}  ${_names[type]!.$1}'),
              value: s.types.contains(type),
              onChanged: (on) => runner.update(runner.settings.withType(type, on)),
            ),
          const SizedBox(height: 8),
          Text('Pays back within', style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final n in AutoUpgradeSettings.paybackChoices)
              _Choice(
                key: ValueKey('autoUpgradePayback-$n'),
                label: '$n rounds',
                selected: s.maxPayback == n,
                onTap: () => runner.update(runner.settings.withLimits(maxPayback: n)),
              ),
          ]),
          const SizedBox(height: 14),
          Text('Upgrades per round, at most', style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final n in AutoUpgradeSettings.perRoundChoices)
              _Choice(
                key: ValueKey('autoUpgradeCap-$n'),
                label: '$n',
                selected: s.perRound == n,
                onTap: () => runner.update(runner.settings.withLimits(perRound: n)),
              ),
          ]),
          if (runner.last?.message case final text?) ...[
            const SizedBox(height: 14),
            Text('Last round: ${text.replaceFirst('Auto-upgrade: ', '')}',
                key: const ValueKey('autoUpgradeLast'), style: theme.textTheme.bodySmall),
          ],
          const Divider(height: 28),
          Text('How it works', style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
            '• An upgrade pays back in cost ÷ extra yield per round. Cost is what you really pay '
            '(research discounts included); the yield is what the building really brings more '
            '(research, bonus buildings and countryside included). Several resources are summed '
            'with food and wood 1, stone 1.4, iron 2.5. The panels of a farm, mine or lumber camp '
            'show the same number.\n'
            '• Only upgrades that pay back within the limit are done, the quickest first, each '
            'building once a round.\n'
            '• A quarter of every resource you hold at the start of the round stays in the store, '
            'for building and training.\n'
            '• It only acts for you, on your turn. What it did is in the round report. Upgrading by '
            'hand works as always. It is saved with the game and off in a new game.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// A choice chip with a touch-sized target (44 px high at least).
class _Choice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _Choice({super.key, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? scheme.primaryContainer : scheme.surfaceContainerHighest,
        shape: StadiumBorder(side: BorderSide(color: selected ? scheme.primary : scheme.outlineVariant)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                widthFactor: 1,
                child: Text(label,
                    style: TextStyle(
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? scheme.onPrimaryContainer : scheme.onSurface)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
