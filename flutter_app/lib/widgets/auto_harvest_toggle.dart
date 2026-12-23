// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';
import '../ui3d/hud/hud_style.dart';

import '../services/auto_harvest/auto_harvest_provider.dart';
import '../services/auto_harvest/auto_harvest_service.dart';
import '../services/auto_harvest/worker_autopilot.dart';

/// The "Auto-harvest" switch for a selected harvesting unit of the human
/// player (lumberjack, miner, farmer, ...). A unit that can harvest more than
/// one resource (a miner) also offers the choice of which one. Shows nothing
/// for any other unit.
class AutoHarvestToggle extends ConsumerStatefulWidget {
  final GameState gameState;
  final Unit unit;

  const AutoHarvestToggle({super.key, required this.gameState, required this.unit});

  /// Whether the switch is offered for [unit] in [state].
  static bool offeredFor(GameState state, Unit unit) =>
      unit.ownerID == state.currentPlayerId &&
      state.isHumanPlayer(unit.ownerID) &&
      AutoHarvestService.supports(unit);

  @override
  ConsumerState<AutoHarvestToggle> createState() => _AutoHarvestToggleState();
}

class _AutoHarvestToggleState extends ConsumerState<AutoHarvestToggle> {
  ResourceType? _choice;

  static String _name(BuildContext context, ResourceType type) => switch (type) {
        ResourceType.wood => context.t('autoHarvest:wood'),
        ResourceType.stone => context.t('autoHarvest:stone'),
        ResourceType.iron => context.t('autoHarvest:iron'),
        ResourceType.food => context.t('autoHarvest:food'),
      };

  /// The resource as written inside a sentence (a language that keeps nouns capital says so in its texts).
  static String _inSentence(BuildContext context, ResourceType type) => switch (type) {
        ResourceType.wood => context.t('autoHarvest:inSentence.wood'),
        ResourceType.stone => context.t('autoHarvest:inSentence.stone'),
        ResourceType.iron => context.t('autoHarvest:inSentence.iron'),
        ResourceType.food => context.t('autoHarvest:inSentence.food'),
      };

  Widget _modeChip(BuildContext context, Unit unit) => _modeChipBody(context, ref, unit);

  @override
  Widget build(BuildContext context) {
    if (!AutoHarvestToggle.offeredFor(widget.gameState, widget.unit)) return const SizedBox.shrink();
    final runner = ref.watch(autoHarvestProvider);
    final unit = widget.unit;
    final any = runner.orderOf(unit.id);
    final order = any != null && any.isHarvest ? any : null; // a travel order is not shown here
    final types = AutoHarvestService.resourcesOf(unit);
    final chosen = order?.resource ?? _choice ?? AutoHarvestService.defaultResource(unit)!;
    final on = order != null;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilterChip(
          key: const ValueKey('auto-harvest'),
          avatar: Icon(Icons.autorenew, size: 18, color: on ? Colors.green.shade700 : null),
          label: Text(on ? context.t('autoHarvest:chipOn') : context.t('autoHarvest:chipOff')),
          tooltip: HudStyle.hoverTip(
              context,
              on
                  ? context.t('autoHarvest:tipOn', args: {'resource': _inSentence(context, chosen)})
                  : context.t('autoHarvest:tipOff', args: {'resource': _inSentence(context, chosen)})),
          selected: on,
          onSelected: (value) {
            if (value) {
              ref.read(autoHarvestProvider).setOrder(unit.id, chosen);
            } else {
              ref.read(autoHarvestProvider).clearOrder(unit.id);
            }
          },
        ),
        if (WorkerAutopilot.resourceFor(unit.type) != null) _modeChip(context, unit),
        if (types.length > 1)
          for (final type in types)
            ChoiceChip(
              key: ValueKey('auto-harvest:${type.name}'),
              label: Text('${Resource.resourceIcons[type] ?? ''} ${_name(context, type)}'),
              selected: chosen == type,
              onSelected: (_) {
                setState(() => _choice = type);
                if (on && order.resource != type) ref.read(autoHarvestProvider).setOrder(unit.id, type);
              },
            ),
      ],
    );
  }
}

/// The chip of a worker's own autopilot: it changes only this worker, in the
/// order Harvest, Build, By hand. The type's setting is the default of new workers.
Widget _modeChipBody(BuildContext context, WidgetRef ref, Unit unit) {
  final runner = ref.read(autoHarvestProvider);
  final mode = runner.unitMode(unit);
  final label = switch (mode) {
    WorkerMode.harvest => context.t('autoHarvest:modeHarvest'),
    WorkerMode.build => context.t('autoHarvest:modeBuild'),
    WorkerMode.off => context.t('autoHarvest:modeByHand'),
  };
  final next = switch (mode) {
    WorkerMode.harvest => WorkerMode.build,
    WorkerMode.build => WorkerMode.off,
    WorkerMode.off => WorkerMode.harvest,
  };
  return ActionChip(
    key: const ValueKey('unit-autopilot'),
    avatar: Icon(Icons.engineering_outlined, size: 18, color: mode == WorkerMode.off ? null : Colors.green.shade700),
    label: Text(context.t('autoHarvest:autopilotChip', args: {'mode': label}) +
        (runner.orderOf(unit.id)?.auto == true ? context.t('autoHarvest:autoSuffix') : '')),
    tooltip: HudStyle.hoverTip(
        context,
        context.t('autoHarvest:tipWorker', args: {
          'next': next == WorkerMode.off ? context.t('autoHarvest:byHandInSentence') : context.t('workerMode:${next.name}.inSentence'),
        })),
    onPressed: () {
      if (!runner.setUnitMode(unit.id, next)) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(content: Text(ResearchRules.canBuild(runner.read(), unit.ownerID, WorkerAutopilot.buildingFor(unit.type)!)
                ? context.t('autoHarvest:noSite', args: {'steps': AutoHarvestService.searchRadii.last})
                : context.t('autoHarvest:researchFirst'))));
      }
    },
  );
}
