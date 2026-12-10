// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../services/auto_harvest/auto_harvest_provider.dart';
import '../services/auto_harvest/auto_harvest_runner.dart';
import '../services/auto_harvest/auto_travel_service.dart';

/// "Send to…" for a selected unit of the human player: after a tap on it,
/// the next tap on the map is the unit's destination, which it then walks to
/// by itself over as many turns as it takes. While it travels, the chip shows
/// where to and about how long; its cross stops the trip.
class TravelButton extends ConsumerWidget {
  final GameState gameState;
  final Unit unit;

  const TravelButton({super.key, required this.gameState, required this.unit});

  /// Whether the button is offered for [unit] in [state].
  static bool offeredFor(GameState state, Unit unit) =>
      unit.ownerID == state.currentPlayerId &&
      state.isHumanPlayer(unit.ownerID) &&
      AutoTravelService.supports(state, unit);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!offeredFor(gameState, unit)) return const SizedBox.shrink();
    final runner = ref.watch(autoHarvestProvider);
    final picking = ref.watch(travelPickProvider) == unit.id;
    final goal = runner.orderOf(unit.id)?.destination;
    if (goal != null) {
      // From the route kept for the trip; near the end a short search.
      final left = runner.travelStepsLeft(unit);
      final turns = left != null
          ? AutoTravelService.estimateFor(unit, left).turns
          : unit.position.manhattanDistance(goal) <= AutoTravelService.nearRange
              ? AutoTravelService.estimate(gameState, unit, goal).turns
              : null;
      return InputChip(
        key: const ValueKey('travel'),
        avatar: const Icon(Icons.flag, size: 18),
        label: Text('To (${goal.x}, ${goal.y})${turns == null ? '' : ' · ~$turns ${turns == 1 ? 'turn' : 'turns'}'}'),
        tooltip: 'Walking there by itself. Tap the cross to stop.',
        selected: true,
        deleteIcon: const Icon(Icons.close, key: ValueKey('travel-stop'), size: 18),
        deleteButtonTooltipMessage: 'Stop the trip',
        onDeleted: () => ref.read(autoHarvestProvider).clearOrder(unit.id),
        onPressed: () => ref.read(travelPickProvider.notifier).state = unit.id,
      );
    }
    return ActionChip(
      key: const ValueKey('travel'),
      avatar: Icon(picking ? Icons.touch_app : Icons.flag_outlined, size: 18),
      label: Text(picking ? 'Tap the destination… (cancel)' : 'Send to…'),
      tooltip: picking
          ? 'Tap a tile on the map; tap here to cancel'
          : 'Choose a far tile: the unit walks there by itself, turn by turn',
      backgroundColor: picking ? Theme.of(context).colorScheme.primaryContainer : null,
      onPressed: () => ref.read(travelPickProvider.notifier).state = picking ? null : unit.id,
    );
  }

  /// What to tell the player about a refused destination.
  static String refusalText(String name, TravelRefusal refusal) => switch (refusal) {
        TravelRefusal.notYours => 'Only your own units can be sent',
        TravelRefusal.notSupported => '$name cannot be sent this way',
        TravelRefusal.cannotEnter => '$name cannot go onto that tile',
        TravelRefusal.tooFar => 'Too far: at most ${AutoTravelService.maxDistance} tiles',
        TravelRefusal.alreadyThere => '$name is already there',
      };

  /// A tap on the map at [position] while "Send to…" waits ([pick] holds the
  /// unit): sends the unit there and returns what to tell the player. Null
  /// when nothing waits (the tap is an ordinary one).
  static String? sendPicked(
      AutoHarvestRunner runner, StateController<String?> pick, GameState state, Position position) {
    final unitId = pick.state;
    if (unitId == null) return null;
    pick.state = null;
    final unit = GameState.unitById(state.units, unitId);
    if (unit == null) return null;
    final estimate = AutoTravelService.estimate(state, unit, position);
    final refused = runner.setTravel(unitId, position);
    final name = unit.spec.name;
    final turns = estimate.turns;
    if (refused != null) return refusalText(name, refused);
    if (!runner.hasOrder(unitId)) return '$name arrived at (${position.x}, ${position.y})';
    if (turns == null) return '$name: no known route to (${position.x}, ${position.y}), heading that way';
    return '$name: on the way to (${position.x}, ${position.y}), about $turns ${turns == 1 ? 'turn' : 'turns'}';
  }
}
