// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';
import '../services/auto_harvest/auto_harvest_provider.dart';
import '../services/autopilot/settler_provider.dart';
import '../services/autopilot/settler_runner.dart';
import '../ui3d/hud/hud_style.dart';

/// On a selected settler while the settler autopilot is on: whether it settles
/// by itself, and the button that hands it over (to the player, or back).
class SettlerChip extends ConsumerWidget {
  final GameState gameState;
  final Unit unit;

  const SettlerChip({super.key, required this.gameState, required this.unit});

  static bool offeredFor(GameState state, SettlerRunner runner, Unit unit) =>
      unit.type == UnitType.settler &&
      unit.ownerID == state.currentPlayerId &&
      state.isHumanPlayer(unit.ownerID) &&
      runner.enabledFor(unit.ownerID);

  /// What the autopilot does with [unit], in a few words.
  static String statusText(GameState state, SettlerRunner runner, Unit unit) {
    if (runner.isByHand(unit.id)) return tr('settlerAutopilot:byHandStatus');
    if (runner.paused) return tr('settlerAutopilot:pausedStatus');
    final report = runner.reportOf(unit.id);
    switch (report?.outcome) {
      case SettlerOutcome.waitsForEnemy:
        return tr('settlerAutopilot:waitsStatus');
      case SettlerOutcome.noSite:
        return tr('settlerAutopilot:noSiteStatus');
      case SettlerOutcome.blocked:
        return tr('settlerAutopilot:blockedStatus');
      default:
    }
    final goal = runner.goalOf(unit);
    if (goal == null) return tr('settlerAutopilot:nextTurnStatus');
    final left = goal.manhattanDistance(unit.position);
    if (left == 0) return tr('settlerAutopilot:arrivedStatus');
    final city = SettlerRunner.nearestCity(state, unit.ownerID, goal);
    return city.isEmpty
        ? tr('settlerAutopilot:headingFirstStatus', count: left)
        : tr('settlerAutopilot:headingStatus', count: left, args: {'city': city});
  }

  /// Gives [unit] back to the autopilot: its standing order ends first.
  static void giveBack(WidgetRef ref, Unit unit) {
    ref.read(autoHarvestProvider).clearOrder(unit.id);
    ref.read(settlerAutopilotProvider).giveBack(unit.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runner = ref.watch(settlerAutopilotProvider);
    ref.watch(autoHarvestProvider);
    final byHand = runner.isByHand(unit.id);
    return Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
      // Plain text, not a chip: there is nothing to tap.
      if (!byHand)
        Row(key: const ValueKey('settlerStatus'), mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.add_location_alt_outlined, size: 18, color: HudStyle.gold),
          const SizedBox(width: 6),
          Flexible(child: Text(statusText(gameState, runner, unit), style: const TextStyle(color: HudStyle.text, fontSize: 13))),
        ]),
      ActionChip(
        key: ValueKey(byHand ? 'settlerGiveBack' : 'settlerTakeOver'),
        avatar: Icon(byHand ? Icons.add_location_alt_outlined : Icons.pan_tool_outlined, size: 18),
        label: Text(context.t(byHand ? 'settlerAutopilot:giveBack' : 'settlerAutopilot:takeOver')),
        onPressed: () => byHand ? giveBack(ref, unit) : runner.takeOver(unit.id),
      ),
    ]);
  }
}
