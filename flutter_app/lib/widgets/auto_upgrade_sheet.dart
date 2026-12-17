// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../services/auto_upgrade/auto_upgrade_provider.dart';
import '../services/auto_upgrade/auto_upgrade_settings.dart';
import '../ui3d/hud/hud_style.dart';
import '../ui3d/hud/hud_window.dart';

/// The settings of the auto-upgrade: which buildings are raised by
/// themselves at the start of each round, how fast an upgrade must pay back
/// and how many are done per round. Opened from the game menu.
class AutoUpgradeSheet extends ConsumerWidget {
  const AutoUpgradeSheet({super.key});

  /// Shows the sheet over the game.
  static Future<void> show(BuildContext context) => HudWindow.show(context, const AutoUpgradeSheet());

  static const _names = {
    BuildingType.farm: ('Farms', '🌾'),
    BuildingType.mine: ('Mines', '⛏️'),
    BuildingType.lumberCamp: ('Lumber camps', '🪵'),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runner = ref.watch(autoUpgradeProvider);
    final s = runner.settings;
    return HudWindow(
      title: 'Upgrades',
      icon: Icons.keyboard_double_arrow_up_rounded,
      child: ListView(
        key: const ValueKey('autoUpgradeSheet'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
          Text(
            'At the start of each round the buildings below are upgraded for you, quickest payback first.',
            style: const TextStyle(color: HudStyle.muted),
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
          Text('Pays back within', style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final n in AutoUpgradeSettings.paybackChoices)
              HudPill(
                key: ValueKey('autoUpgradePayback-$n'),
                label: '$n rounds',
                selected: s.maxPayback == n,
                onTap: () => runner.update(runner.settings.withLimits(maxPayback: n)),
              ),
          ]),
          const SizedBox(height: 14),
          Text('Upgrades per round, at most', style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final n in AutoUpgradeSettings.perRoundChoices)
              HudPill(
                key: ValueKey('autoUpgradeCap-$n'),
                label: '$n',
                selected: s.perRound == n,
                onTap: () => runner.update(runner.settings.withLimits(perRound: n)),
              ),
          ]),
          if (runner.last?.message case final text?) ...[
            const SizedBox(height: 14),
            Text('Last round: ${text.replaceFirst('Auto-upgrade: ', '')}',
                key: const ValueKey('autoUpgradeLast'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
          ],
          const Divider(height: 28),
          Text('How it works', style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800)),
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
            style: const TextStyle(color: HudStyle.muted, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}
