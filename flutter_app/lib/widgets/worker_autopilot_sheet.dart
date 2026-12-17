// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../services/auto_harvest/auto_harvest_provider.dart';
import '../services/auto_harvest/worker_autopilot.dart';

/// The autopilot of the workers: for each worker type whether a worker
/// without an order harvests by itself, builds the next free site, or waits
/// for the player. Opened from the game menu.
class WorkerAutopilotSheet extends ConsumerWidget {
  const WorkerAutopilotSheet({super.key});

  /// Shows the sheet over the game.
  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => const WorkerAutopilotSheet(),
      );

  static const _rows = {
    UnitType.farmer: ('Farmers', '🌾', 'farm'),
    UnitType.lumberjack: ('Lumberjacks', '🪵', 'lumber camp'),
    UnitType.miner: ('Miners', '⛏️', 'mine'),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runner = ref.watch(autoHarvestProvider);
    final pilot = runner.autopilot;
    final theme = Theme.of(context);
    return SingleChildScrollView(
      key: const ValueKey('workerAutopilotSheet'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Worker autopilot', style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Workers without an order of their own take their type\'s autopilot: the ones you have now and every '
            'one you train later.',
            style: theme.textTheme.bodyMedium,
          ),
          for (final type in WorkerAutopilot.types) ...[
            const SizedBox(height: 14),
            Text('${_rows[type]!.$2}  ${_rows[type]!.$1}', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final mode in WorkerMode.values)
                _Choice(
                  key: ValueKey('workerMode-${type.name}-${mode.name}'),
                  label: mode == WorkerMode.build ? 'Build a ${_rows[type]!.$3}' : mode.label,
                  selected: pilot.modeOf(type) == mode,
                  onTap: () => runner.setAutopilot(pilot.withMode(type, mode)),
                ),
            ]),
            const SizedBox(height: 4),
            Text(pilot.modeOf(type).help, style: theme.textTheme.bodySmall),
          ],
          const Divider(height: 28),
          Text('How it works', style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
            '• Harvest: the workers spread over the fields. A field takes only as many workers as its stock '
            'feeds in a round, so twenty farmers that start together do not pile up on one field.\n'
            '• Build: the worker walks to the nearest free site and builds there; the worker becomes the building. '
            'No two workers go to the same site. If the building cannot be paid for yet, the worker waits at the site and builds when it can. '
            'There is no limit: it goes on as long as there are free sites and you can pay.\n'
            '• Miners take stone only; iron has no autopilot.\n'
            '• A worker you move or give an order by hand is left alone until you give it an order again.\n'
            '• It only acts for you, on your turn. What it did is in the round report. It is saved with the game '
            'and off in a new game.',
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
