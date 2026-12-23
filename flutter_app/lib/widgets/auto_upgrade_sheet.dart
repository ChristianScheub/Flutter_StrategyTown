// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';
import '../services/auto_upgrade/auto_upgrade_provider.dart';
import '../services/auto_upgrade/auto_upgrade_settings.dart';
import '../ui3d/hud/hud_style.dart';
import '../ui3d/hud/hud_window.dart';
import '../l10n/engine_texts.dart';

/// The settings of the auto-upgrade: which buildings are raised by
/// themselves at the start of each round, how fast an upgrade must pay back
/// and how many are done per round. Opened from the game menu.
class AutoUpgradeSheet extends ConsumerWidget {
  const AutoUpgradeSheet({super.key});

  /// Shows the sheet over the game.
  static Future<void> show(BuildContext context) => HudWindow.show(context, const AutoUpgradeSheet());

  static const _icons = {
    BuildingType.farm: '🌾',
    BuildingType.mine: '⛏️',
    BuildingType.lumberCamp: '🪵',
  };

  static String _name(BuildContext context, BuildingType type) => switch (type) {
        BuildingType.farm => context.t('autoUpgrade:farms'),
        BuildingType.mine => context.t('autoUpgrade:mines'),
        BuildingType.lumberCamp => context.t('autoUpgrade:lumberCamps'),
        _ => type.nameIn(context, count: 2),
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runner = ref.watch(autoUpgradeProvider);
    final s = runner.settings;
    return HudWindow(
      title: context.t('autoUpgrade:title'),
      icon: Icons.keyboard_double_arrow_up_rounded,
      child: ListView(
        key: const ValueKey('autoUpgradeSheet'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
          Text(
            context.t('autoUpgrade:intro'),
            style: const TextStyle(color: HudStyle.muted),
          ),
          const SizedBox(height: 8),
          for (final type in AutoUpgradeSettings.kinds)
            SwitchListTile(
              key: ValueKey('autoUpgrade-${type.name}'),
              contentPadding: EdgeInsets.zero,
              visualDensity: VisualDensity.standard,
              title: Text('${_icons[type]!}  ${_name(context, type)}'),
              value: s.types.contains(type),
              onChanged: (on) => runner.update(runner.settings.withType(type, on)),
            ),
          const SizedBox(height: 8),
          Text(context.t('autoUpgrade:paysBack'), style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final n in AutoUpgradeSettings.paybackChoices)
              HudPill(
                key: ValueKey('autoUpgradePayback-$n'),
                label: context.t('autoUpgrade:paybackRounds', args: {'n': n}),
                selected: s.maxPayback == n,
                onTap: () => runner.update(runner.settings.withLimits(maxPayback: n)),
              ),
          ]),
          const SizedBox(height: 14),
          Text(context.t('autoUpgrade:perRoundMax'), style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800)),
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
            Text(context.t('autoUpgrade:lastRound', args: {'text': text.replaceFirst('Auto-upgrade: ', '')}),
                key: const ValueKey('autoUpgradeLast'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
          ],
          const Divider(height: 20),
          HudHelp(text: context.t('autoUpgrade:help')),
        ],
      ),
    );
  }
}
