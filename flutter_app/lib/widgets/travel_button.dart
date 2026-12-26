// ignore: deprecated_member_use
import '../utils/unit_names.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../services/auto_harvest/auto_harvest_provider.dart';
import '../services/auto_harvest/auto_harvest_runner.dart';
import '../services/auto_harvest/auto_travel_service.dart';
import '../services/auto_harvest/send_build.dart';
import '../ui3d/hud/hud_style.dart';
import '../ui3d/hud/model_icon.dart';
import '../ui3d/hud/selection_bar.dart';
import '../l10n/app_texts.dart';
import '../l10n/engine_texts.dart';

/// The bar buttons of a unit that can be sent: "Send to…" (the next tap on the map is the unit's destination,
/// which it then walks to by itself over as many turns as it takes) and, under way, "Stop".
class TravelBarButtons extends ConsumerWidget {
  final Unit unit;

  const TravelBarButtons({super.key, required this.unit});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final under = ref.watch(autoHarvestProvider).orderOf(unit.id)?.destination != null;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (under)
        BarButton(
          key: const ValueKey('travel-stop'),
          icon: Icons.stop_rounded,
          label: context.t('travelButton:stop'),
          onTap: () => ref.read(autoHarvestProvider).stopTravel(unit.id),
        ),
      BarButton(
        key: ValueKey(under ? 'travel-send' : 'travel'),
        icon: Icons.flag_outlined,
        label: context.t('travelButton:send'),
        tooltip: context.t('travelButton:sendTip'),
        onTap: () {
          ref.read(travelPickProvider.notifier).state = unit.id;
          ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
        },
      ),
    ]);
  }
}

/// Why a sent unit stays put, the trip it is on, and "Go anyway": beside the words, or below them where a word would not fit.
class _Waits extends StatelessWidget {
  final String why, trip, anywayLabel;
  final VoidCallback onAnyway;

  const _Waits({required this.why, required this.trip, required this.anywayLabel, required this.onAnyway});

  static const Color _amber = Color(0xFFE3A84E);
  static const TextStyle _whyStyle = TextStyle(fontSize: 13, color: _amber);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final painter = TextPainter(textDirection: Directionality.of(context), textScaler: MediaQuery.textScalerOf(context));
        double width(String text, TextStyle? style) {
          painter
            ..text = TextSpan(text: text, style: style)
            ..layout();
          return painter.width;
        }

        // (the button's own padding and the icon with its gaps)
        final button = width(anywayLabel, Theme.of(context).textTheme.labelLarge) + 26;
        final room = box.maxWidth - button - 32;
        final below = why.split(' ').any((w) => width(w, DefaultTextStyle.of(context).style.merge(_whyStyle)) > room);
        painter.dispose();
        final words = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(why, key: const ValueKey('travel-waits'), style: _whyStyle),
          Text(trip, key: const ValueKey('travel-label'), style: const TextStyle(fontSize: 12, color: HudStyle.muted)),
        ]);
        final anyway = OutlinedButton(
          key: const ValueKey('travel-anyway'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(HudStyle.touch, HudStyle.touch),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: onAnyway,
          child: Text(anywayLabel),
        );
        final row = Row(children: [
          const Icon(Icons.warning_amber_rounded, size: 18, color: _amber),
          const SizedBox(width: 6),
          Expanded(child: words),
          if (!below) ...[const SizedBox(width: 8), anyway],
        ]);
        return below ? Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [row, anyway]) : row;
      });
}

/// Where a sent unit of the human player is heading: the chip shows where to
/// and about how long (a tap picks another destination), and why it waits.
/// Nothing while it is not under way. "Send to…" and "Stop" are buttons of the
/// selection's bar ([TravelBarButtons]).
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
      final risky = order.assault && runner.travelRisky(gameState, unit);
      if (build == null) {
        // The goal is shown on the map (flag and path); a coordinate says little. An attack says so; while it waits, no rounds count.
        label = context.t(order.assault ? 'travelButton:attacking' : 'travelButton:onTheWay',
            args: {'when': order.assault && (risky || enemy != null) ? '' : when});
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
      final row = InputChip(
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
          );
      return Container(
        decoration: HudStyle.box(color: HudStyle.panelSolid),
        padding: const EdgeInsets.fromLTRB(8, 2, 6, 2),
        margin: const EdgeInsets.only(bottom: 4),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (enemy == null && !risky)
            row
          else
            // It stays put: why, and the trip it is on, in one box with "Go anyway".
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: _Waits(
                why: enemy == null || risky
                    ? context.t('autoTravel:tooRisky', args: {'name': unitNameIn(context, gameState, unit)})
                    : context.t('travelButton:waits', args: {'name': enemy.type.nameIn(context)}),
                trip: label,
                anywayLabel: context.t('travelButton:goAnyway'),
                onAnyway: () => ref.read(autoHarvestProvider).goAnyway(unit.id),
              ),
            ),
        ]),
      );
    }
    return const SizedBox.shrink();
  }

  /// What to tell the player about a refused destination.
  static String refusalText(String name, TravelRefusal refusal) => switch (refusal) {
        TravelRefusal.notYours => tr('travelOrders:refusalNotYours'),
        TravelRefusal.notSupported => tr('travelOrders:refusalNotSupported', args: {'name': name}),
        TravelRefusal.cannotEnter => tr('travelOrders:refusalCannotEnter', args: {'name': name}),
        TravelRefusal.closedLand => tr('travelOrders:refusalClosedLand'),
        TravelRefusal.tooFar => tr('travelOrders:refusalTooFar', args: {'max': AutoTravelService.maxDistance}),
        TravelRefusal.alreadyThere => tr('travelOrders:refusalAlreadyThere', args: {'name': name}),
        TravelRefusal.shipFull => tr('travelOrders:refusalShipFull'),
        TravelRefusal.shipOutOfReach => tr('autoTravel:shipOutOfReach', args: {'name': name}),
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
    final free = AutoTravelService.canStandOn(state, unit, position);
    // (only what the player knows is named)
    final foe = free ? null : CombatRules.hostileBuildingAt(runner.asKnown(state), unit.ownerID, position);
    final boarding = !free && foe == null && AutoTravelService.shipAt(state, unit, position) != null;
    final refused = runner.setTravel(unitId, position, build: build);
    final name = unitNameIn(null, state, unit);
    if (refused != null) return refusalText(name, refused);
    final at = '(${position.x}, ${position.y})';
    final what = build == null ? null : SendBuild.nameOf(build);
    final now = runner.read();
    if (foe != null) {
      // Done at once: what it did has been told.
      if (!runner.hasOrder(unitId)) return null;
      final there = GameState.unitById(now.units, unitId) ?? unit;
      if (runner.attackWaits([unitId]) case final waits?) return waits;
      final building = foe.type.nameIn(null);
      final turns = CombatRules.canAttack(SendBuild.rested(now, there), SendBuild.rested(now, there).units.firstWhere((u) => u.id == unitId), position)
          ? 0
          : runner.travelTurns(now, there);
      if (turns == null) return tr('travelOrders:noRoute', args: {'name': name, 'at': at});
      return turns == 0
          ? tr('travelOrders:attackNow', args: {'name': name, 'building': building})
          : tr('travelOrders:attackIn', count: turns, args: {'name': name, 'building': building});
    }
    if (!runner.hasOrder(unitId)) {
      // (an order to board that ended without the unit on board: never "arrived")
      if (boarding) {
        return tr(now.isEmbarked(unitId) ? 'travelOrders:aboard' : 'autoTravel:shipOutOfReach', args: {'name': name});
      }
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
    if (boarding) return tr('travelOrders:toShip', count: turns, args: {'name': name});
    return what == null
        ? tr('travelOrders:onTheWayDone', count: turns, args: {'name': name})
        : tr('travelOrders:headingBuild', count: turns, args: {'name': name, 'at': at, 'building': what});
  }
}
