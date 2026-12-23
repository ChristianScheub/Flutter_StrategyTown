// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';
import '../services/auto_harvest/auto_explore_service.dart';
import '../services/auto_harvest/auto_harvest_provider.dart';
import '../services/auto_harvest/auto_order.dart';
import '../ui3d/hud/hud_style.dart';

/// "Auto-explore" for a selected scout of the human player: a tap opens the
/// ways it can explore, and the unit then uncovers the map by itself, turn by
/// turn. A fighter or a warship asks first (it is worth more with the army).
/// While it explores, the chip says how and its stop button ends the order.
class AutoExploreButton extends ConsumerWidget {
  final GameState gameState;
  final Unit unit;

  const AutoExploreButton({super.key, required this.gameState, required this.unit});

  /// The question put to the player before a fighter or warship goes off.
  static const askText = 'This unit is worth more with the army. Explore anyway?';

  /// Whether the button is offered for [unit] in [state].
  static bool offeredFor(GameState state, Unit unit) => AutoExploreService.canExplore(state, unit);

  Future<bool> _confirm(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('explore-ask'),
        content: Text(context.t('autoExploreButton:ask', fallback: askText)),
        actions: [
          TextButton(
              key: const ValueKey('explore-ask-no'),
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.t('autoExploreButton:keep'))),
          FilledButton(
              key: const ValueKey('explore-ask-yes'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(context.t('autoExploreButton:explore'))),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!offeredFor(gameState, unit)) return const SizedBox.shrink();
    final runner = ref.watch(autoHarvestProvider);
    final mode = runner.orderOf(unit.id)?.explore;
    if (mode != null) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: Chip(
            key: const ValueKey('explore'),
            avatar: Icon(Icons.explore, size: 18, color: Colors.green.shade700),
            label: Text(context.t('autoExploreButton:exploring', args: {'mode': context.t('exploreMode:${mode.name}.title', fallback: mode.label)}), overflow: TextOverflow.ellipsis),
          ),
        ),
        const SizedBox(width: 6),
        OutlinedButton.icon(
          key: const ValueKey('explore-stop'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          icon: const Icon(Icons.stop_rounded, size: 18),
          label: Text(context.t('autoExploreButton:stop')),
          onPressed: () => ref.read(autoHarvestProvider).clearOrder(unit.id),
        ),
      ]);
    }
    return Builder(
      builder: (chipContext) => ActionChip(
        key: const ValueKey('explore'),
        avatar: const Icon(Icons.explore_outlined, size: 18),
        label: Text(context.t('autoExploreButton:chip')),
        tooltip: HudStyle.hoverTip(context, context.t('autoExploreButton:tip')),
        onPressed: () async {
          final box = chipContext.findRenderObject() as RenderBox;
          final overlay = Overlay.of(chipContext).context.findRenderObject() as RenderBox;
          final origin = box.localToGlobal(Offset.zero, ancestor: overlay);
          final rect = origin & box.size;
          final readRunner = ref.read(autoHarvestProvider);
          // The question comes first for a unit that is worth more with the army.
          if (AutoExploreService.offerFor(unit) == ExploreOffer.ask && !await _confirm(chipContext)) return;
          if (!chipContext.mounted) return;
          final picked = await showMenu<ExploreMode>(
            context: chipContext,
            position: RelativeRect.fromRect(rect, Offset.zero & overlay.size),
            items: [
              for (final m in AutoExploreService.modesFor(unit))
                PopupMenuItem(
                  key: ValueKey('explore:${m.name}'),
                  value: m,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(chipContext.t('exploreMode:${m.name}.title', fallback: m.label)),
                    Text(chipContext.t('exploreMode:${m.name}.help', fallback: m.help), style: TextStyle(fontSize: 12, color: Theme.of(chipContext).hintColor)),
                  ]),
                ),
            ],
          );
          if (picked != null) readRunner.setExplore(unit.id, picked);
        },
      ),
    );
  }
}
