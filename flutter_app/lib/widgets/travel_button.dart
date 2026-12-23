// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../services/auto_harvest/auto_harvest_provider.dart';
import '../services/auto_harvest/auto_harvest_runner.dart';
import '../services/auto_harvest/auto_travel_service.dart';
import '../services/auto_harvest/send_build.dart';
import '../ui3d/hud/hud_style.dart';
import '../ui3d/hud/model_icon.dart';
import '../l10n/app_texts.dart';
import '../l10n/engine_texts.dart';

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
    final order = runner.orderOf(unit.id);
    final goal = order?.destination;
    if (goal != null) {
      final build = order!.build;
      final turns = runner.travelTurns(gameState, unit);
      final where = '(${goal.x}, ${goal.y})';
      final when = turns == null ? '' : context.t('travelButton:when', count: turns);
      // At the destination with a building to put up: waiting for the
      // resources (or for its actions, next turn).
      final short = build != null && unit.position == goal ? SendBuild.missing(gameState, unit.ownerID, build) : null;
      final waiting = short != null && short.isNotEmpty;
      final String label;
      final String tooltip;
      // With a building: its name, and where and when below it (a phone
      // would cut a single line short).
      String? second;
      final enemy = runner.travelWaitsFor(gameState, unit);
      if (build == null) {
        // The goal is shown on the map (flag and path); a coordinate says little.
        label = context.t('travelButton:onTheWay', args: {'when': when});
        tooltip = context.t('travelButton:walkingTo', args: {'where': where});
      } else if (short == null) {
        label = build.nameIn(context);
        second = '$where$when';
        tooltip = context.t('travelButton:walkingThere', args: {'name': build.nameIn(context)});
      } else if (waiting) {
        label = context.t('travelButton:waitingBuild', args: {'name': build.nameIn(context), 'missing': SendBuild.missingText(gameState, unit.ownerID, build)});
        tooltip = context.t('travelButton:buildsSoon');
      } else {
        label = context.t('travelButton:buildsNextTurn', args: {'name': build.nameIn(context)});
        tooltip = context.t('travelButton:atDestination');
      }
      const amber = Color(0xFFE3A84E);
      final row = Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: InputChip(
            key: const ValueKey('travel'),
            avatar: build == null
                ? const Icon(Icons.flag, size: 18)
                : waiting
                    ? const Icon(Icons.schedule_rounded, size: 18, color: amber)
                    : ModelIcon.building(build, size: 20),
            showCheckmark: false,
            label: second == null
                ? Text(label, overflow: TextOverflow.ellipsis)
                : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(second,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
                  ]),
            tooltip: HudStyle.hoverTip(context, tooltip),
            selected: true,
            side: waiting ? const BorderSide(color: amber) : null,
            selectedColor: waiting ? amber.withValues(alpha: 0.18) : null,
            onPressed: () => ref.read(travelPickProvider.notifier).state = unit.id,
          ),
        ),
        // Its own button, big enough to hit and unlike the panel's close
        // cross: it ends a trip of many turns.
        const SizedBox(width: 6),
        OutlinedButton.icon(
          key: const ValueKey('travel-stop'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          icon: const Icon(Icons.stop_rounded, size: 18),
          label: Text(context.t('travelButton:stop')),
          onPressed: () => ref.read(autoHarvestProvider).clearOrder(unit.id),
        ),
      ]);
      if (enemy == null) return row;
      // It stays put: say why, and let the player send it on regardless.
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        row,
        const SizedBox(height: 4),
        Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.warning_amber_rounded, size: 18, color: amber),
          const SizedBox(width: 6),
          Flexible(
            child: Text(context.t('travelButton:waits', args: {'name': enemy.type.nameIn(context)}),
                key: const ValueKey('travel-waits'), style: const TextStyle(fontSize: 13, color: amber)),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            key: const ValueKey('travel-anyway'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => ref.read(autoHarvestProvider).goAnyway(unit.id),
            child: Text(context.t('travelButton:goAnyway')),
          ),
        ]),
      ]);
    }
    return ActionChip(
      key: const ValueKey('travel'),
      avatar: Icon(picking ? Icons.touch_app : Icons.flag_outlined, size: 18),
      label: Text(picking ? context.t('travelButton:pickingLabel') : context.t('travelButton:sendTo')),
      tooltip: HudStyle.hoverTip(
          context,
          picking
              ? context.t('travelButton:pickingTip')
              : context.t('travelButton:sendTip')),
      backgroundColor: picking ? Theme.of(context).colorScheme.primaryContainer : null,
      onPressed: () {
        ref.read(travelPickProvider.notifier).state = picking ? null : unit.id;
        final messenger = ScaffoldMessenger.maybeOf(context);
        messenger?.hideCurrentSnackBar();
        if (!picking) {
          // It lies over the panel: it has the cancel button itself.
          final pick = ref.read(travelPickProvider.notifier);
          messenger?.showSnackBar(SnackBar(
            key: const ValueKey('travel-hint'),
            duration: const Duration(seconds: 10),
            content: Text(context.t('travelButton:tapDestination', args: {'max': AutoTravelService.maxDistance})),
            action: SnackBarAction(
              label: context.t('common:cancel'),
              onPressed: () {
                if (pick.state == unit.id) pick.state = null;
              },
            ),
          ));
        }
      },
    );
  }

  /// What to tell the player about a refused destination.
  static String refusalText(String name, TravelRefusal refusal) => switch (refusal) {
        TravelRefusal.notYours => tr('travelOrders:refusalNotYours'),
        TravelRefusal.notSupported => tr('travelOrders:refusalNotSupported', args: {'name': name}),
        TravelRefusal.cannotEnter => tr('travelOrders:refusalCannotEnter', args: {'name': name}),
        TravelRefusal.closedLand => tr('travelOrders:refusalClosedLand'),
        TravelRefusal.tooFar => tr('travelOrders:refusalTooFar', args: {'max': AutoTravelService.maxDistance}),
        TravelRefusal.alreadyThere => tr('travelOrders:refusalAlreadyThere', args: {'name': name}),
      };

  /// A tap on the map at [position] while "Send to…" waits ([pick] holds the
  /// unit): sends the unit there and returns what to tell the player. Null
  /// when nothing waits (the tap is an ordinary one).
  static String? sendPicked(
      AutoHarvestRunner runner, StateController<String?> pick, GameState state, Position position) {
    final unitId = pick.state;
    if (unitId == null) return null;
    pick.state = null;
    return sendTo(runner, state, unitId, position);
  }

  /// Sends [unitId] to [position] (and has it build [build] there) and
  /// returns what to tell the player. Null when the unit is gone.
  static String? sendTo(AutoHarvestRunner runner, GameState state, String unitId, Position position,
      {BuildingType? build}) {
    final unit = GameState.unitById(state.units, unitId);
    if (unit == null) return null;
    final refused = runner.setTravel(unitId, position, build: build);
    final name = unit.type.nameIn(null);
    if (refused != null) return refusalText(name, refused);
    final at = '(${position.x}, ${position.y})';
    final what = build == null ? null : SendBuild.nameOf(build);
    final now = runner.read();
    if (!runner.hasOrder(unitId)) {
      if (what == null) return tr('travelOrders:arrived', args: {'name': name, 'at': at});
      final built = now.getBuildingAt(position);
      return built != null && built.type == build && built.ownerID == unit.ownerID
          ? tr('travelOrders:built', args: {'name': name, 'building': SendBuild.withArticle(what), 'at': at})
          : tr('travelOrders:couldntBuild', args: {'name': name, 'building': what, 'at': at});
    }
    // After its first steps, counted as the chip counts.
    final moved = GameState.unitById(now.units, unitId) ?? unit;
    if (what != null && moved.position == position) {
      final short = SendBuild.missing(now, unit.ownerID, build!);
      return short.isEmpty
          ? tr('travelOrders:atBuildsNextTurn', args: {'name': name, 'at': at, 'building': what})
          : tr('travelOrders:waitingToBuild', args: {
              'name': name,
              'at': at,
              'missing': SendBuild.missingText(now, unit.ownerID, build),
              'building': what,
            });
    }
    final turns = runner.travelTurns(now, moved);
    if (turns == null) {
      return what == null
          ? tr('travelOrders:noRoute', args: {'name': name, 'at': at})
          : tr('travelOrders:noRouteBuild', args: {'name': name, 'at': at, 'building': what});
    }
    return what == null
        ? tr('travelOrders:onTheWayDone', count: turns, args: {'name': name})
        : tr('travelOrders:headingBuild', count: turns, args: {'name': name, 'at': at, 'building': what});
  }
}
