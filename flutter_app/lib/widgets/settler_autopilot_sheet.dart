// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';
import '../l10n/engine_texts.dart';
import '../services/auto_harvest/auto_harvest_provider.dart';
import '../services/autopilot/hub_provider.dart';
import '../services/autopilot/settler_provider.dart';
import '../services/autopilot/settler_runner.dart';
import '../services/game/game_state_notifier.dart' show gameMapControllerProvider;
import '../ui3d/hud/hud_nav.dart';
import '../ui3d/hud/hud_style.dart';
import '../ui3d/hud/hud_window.dart';
import 'settler_chip.dart';

/// The window of the settler autopilot: the switch, and what each settler does.
class SettlerAutopilotSheet extends ConsumerWidget {
  const SettlerAutopilotSheet({super.key});

  static Future<void> show(BuildContext context) => HudWindow.show(context, const SettlerAutopilotSheet());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runner = ref.watch(settlerAutopilotProvider);
    ref.watch(autopilotHubProvider);
    ref.watch(autoHarvestProvider);
    final state = ref.watch(gameStateProvider);
    final me = state.currentPlayerId;
    final on = runner.enabledFor(me);
    final ready = !ref.watch(turnRunningProvider) && !state.isGameOver && state.isHumanPlayer(me);
    final settlers = [
      for (final u in state.units)
        if (u.ownerID == me && u.type == UnitType.settler) u,
    ];
    return HudWindow(
      title: context.t('settlerAutopilot:title'),
      icon: Icons.add_location_alt_outlined,
      child: ListView(
        key: const ValueKey('settlerAutopilotSheet'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
          HudCard(
            accent: on && !runner.paused ? HudStyle.good : HudStyle.muted,
            child: SwitchListTile(
              key: const ValueKey('settlerOn'),
              contentPadding: EdgeInsets.zero,
              title: Text(context.t('settlerAutopilot:switch'), style: const TextStyle(color: HudStyle.text)),
              subtitle: Text(context.t('settlerAutopilot:intro'),
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
              value: on,
              onChanged: ready ? runner.setEnabled : null,
            ),
          ),
          if (on && runner.paused)
            Text(context.t('settlerAutopilot:paused'), style: const TextStyle(color: HudStyle.bad, fontSize: 12.5)),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 6),
            child: Text(context.t('settlerAutopilot:yourSettlers'),
                style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
          ),
          if (settlers.isEmpty)
            Text(context.t('settlerAutopilot:none'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
          for (final (i, u) in settlers.indexed)
            _settler(context, ref, runner, state, u, settlers.length > 1 ? i + 1 : null, on, ready),
          const SizedBox(height: 8),
          HudHelp(text: context.t('settlerAutopilot:help')),
        ],
      ),
    );
  }

  Widget _settler(BuildContext context, WidgetRef ref, SettlerRunner runner, GameState state, Unit u, int? number, bool on,
      bool ready) {
    final byHand = runner.isByHand(u.id);
    final city = SettlerRunner.nearestCity(state, u.ownerID, u.position);
    final kind = u.type.nameIn(context);
    final name = city.isEmpty
        ? (number == null ? kind : '$kind $number')
        : context.t(number == null ? 'settlerAutopilot:near' : 'settlerAutopilot:numbered',
            args: {'unit': kind, 'city': city, if (number != null) 'number': number});
    return HudCard(
      key: ValueKey('settler-${u.id}'),
      accent: on && !byHand && !runner.paused ? HudStyle.good : HudStyle.muted,
      // The text has the whole width; the two buttons stand below it (a narrow phone with large text).
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(name, style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700)),
        Text(on ? SettlerChip.statusText(state, runner, u) : context.t('settlerAutopilot:offStatus'),
            style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
        const SizedBox(height: 8),
        Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: [
          // The map at the place it wants (or where it stands), with the windows closed.
          HudPill(
            key: ValueKey('settlerShow-${u.id}'),
            label: context.t('settlerAutopilot:show'),
            selected: false,
            onTap: () {
              final to = runner.goalOf(u) ?? u.position;
              final map = ref.read(gameMapControllerProvider);
              HudNavHost.instance.closePages?.call();
              map?.jumpToPosition?.call(to);
            },
          ),
          if (on)
            HudPill(
              key: ValueKey(byHand ? 'settlerSheetGiveBack-${u.id}' : 'settlerSheetTakeOver-${u.id}'),
              label: context.t(byHand ? 'settlerAutopilot:giveBack' : 'settlerAutopilot:takeOver'),
              selected: false,
              onTap: () {
                if (!ready) return;
                byHand ? SettlerChip.giveBack(ref, u) : runner.takeOver(u.id);
              },
            ),
        ]),
      ]),
    );
  }
}
