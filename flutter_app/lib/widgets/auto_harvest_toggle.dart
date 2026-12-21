// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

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

  static const _names = {
    ResourceType.wood: 'Wood',
    ResourceType.stone: 'Stone',
    ResourceType.iron: 'Iron',
    ResourceType.food: 'Food',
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
          label: Text(on ? 'Auto-harvest on' : 'Auto-harvest'),
          tooltip: HudStyle.hoverTip(
              context,
              on
                  ? 'Harvests ${_names[chosen]!.toLowerCase()} by itself every turn. Tap to stop.'
                  : 'Harvest ${_names[chosen]!.toLowerCase()} by itself every turn, walking on when a tile is empty'),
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
              label: Text('${Resource.resourceIcons[type] ?? ''} ${_names[type]}'),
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
    WorkerMode.harvest => 'Harvest',
    WorkerMode.build => 'Build',
    WorkerMode.off => 'By hand',
  };
  final next = switch (mode) {
    WorkerMode.harvest => WorkerMode.build,
    WorkerMode.build => WorkerMode.off,
    WorkerMode.off => WorkerMode.harvest,
  };
  return ActionChip(
    key: const ValueKey('unit-autopilot'),
    avatar: Icon(Icons.engineering_outlined, size: 18, color: mode == WorkerMode.off ? null : Colors.green.shade700),
    label: Text('Autopilot: $label${runner.orderOf(unit.id)?.auto == true ? ' · auto' : ''}'),
    tooltip: HudStyle.hoverTip(context, 'Only this worker. Tap for: ${next == WorkerMode.off ? 'by hand' : next.label.toLowerCase()}'),
    onPressed: () {
      if (!runner.setUnitMode(unit.id, next)) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(content: Text(ResearchRules.canBuild(runner.read(), unit.ownerID, WorkerAutopilot.buildingFor(unit.type)!)
                ? 'No safe, free build site reachable on explored land within ${AutoHarvestService.searchRadii.last} steps.'
                : 'Research this building first.')));
      }
    },
  );
}

/// The small mark on a unit that has an order (auto-harvest or travel).
class AutoHarvestBadge extends StatelessWidget {
  final double size;
  final IconData icon;

  const AutoHarvestBadge({super.key, required this.size, this.icon = Icons.autorenew});

  @override
  Widget build(BuildContext context) => Container(
        key: ValueKey(icon == Icons.flag ? 'travel-badge' : 'auto-harvest-badge'),
        padding: const EdgeInsets.all(1),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.7),
          shape: BoxShape.circle,
        ),
        // The flag of a trip in the route's yellow, as on the map.
        child: Icon(icon, size: size, color: icon == Icons.flag ? const Color(0xFFFFD54F) : Colors.lightGreenAccent),
      );
}
