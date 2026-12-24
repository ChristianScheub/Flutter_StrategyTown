// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../services/blueprint/blueprint_rules.dart';
import '../../services/blueprint/blueprint_runner.dart';
import '../hud/game_hud_3d.dart' show ScrollsItself;
import '../hud/hud_style.dart';
import 'step_strip.dart';

/// The button under an architect without a blueprint.
class BlueprintButton extends StatelessWidget {
  final VoidCallback onPressed;
  const BlueprintButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        key: const ValueKey('openBlueprint'),
        onPressed: onPressed,
        icon: const Icon(Icons.edit_location_alt_outlined, size: 18),
        label: Text(context.t('blueprint:open')),
      );
}

/// Under the architect's header: the blueprint being carried out, why it
/// waits, pause, edit and clear.
class BlueprintCard extends StatelessWidget with ScrollsItself {
  final GameState state;
  final Unit unit;
  final BlueprintRunner runner;

  /// "Stop all" of the autopilot holds the blueprints.
  final bool stopped;
  final VoidCallback onResumeAll;

  /// Opens the blueprint mode (with a step picked).
  final void Function([int? step]) onEdit;

  const BlueprintCard(
      {super.key,
      required this.state,
      required this.unit,
      required this.runner,
      required this.stopped,
      required this.onResumeAll,
      required this.onEdit,
      this.bar = false,
      this.onPanel,
      this.onClose});

  /// A phone held sideways: one row in place of the whole panel.
  final bool bar;

  /// From the row to the architect's whole panel, and closing it.
  final VoidCallback? onPanel;
  final VoidCallback? onClose;

  Future<void> _clear(BuildContext context, int steps) async {
    if (await confirmBlueprint(context, context.t('blueprint:clearTitle'),
        context.t('blueprint:clearText', count: steps), context.t('blueprint:clear'))) {
      runner.clear(unit.id);
    }
  }

  /// Shown for architects of the current, human player.
  static bool offeredFor(GameState state, Unit unit) =>
      unit.type == UnitType.architect && unit.ownerID == state.currentPlayerId && state.isHumanPlayer(unit.ownerID);

  @override
  Widget build(BuildContext context) {
    final plan = runner.planOf(unit.id);
    if (plan == null) return const SizedBox.shrink();
    final me = unit.ownerID;
    final steps = plan.steps;
    final noWay = runner.noWayOf(unit.id);
    final current = BlueprintRules.current(state, me, unit, steps, noWay: noWay);
    final shown = current ?? steps.first;
    final waits = stepWaits(context, state, me, unit, shown, noWay: noWay.contains(shown.id));
    final (String text, Color color) = stopped
        ? (context.t('blueprint:stopped'), blueprintAmber)
        : plan.paused
            ? (context.t('blueprint:paused'), blueprintAmber)
            : runner.hasOrder(unit.id)
                ? (context.t('blueprint:onTrip'), HudStyle.muted)
                : waits != null
                    ? (waits.$1, waits.$3)
                    : (context.t('blueprint:building', args: {'name': stepName(context, state, me, shown)}), HudStyle.muted);
    Widget button(String key, IconData icon, String label, VoidCallback onTap) => Expanded(
          child: OutlinedButton.icon(
            key: ValueKey(key),
            onPressed: onTap,
            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
            icon: Icon(icon, size: 18),
            // The word shrinks rather than being cut.
            label: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
          ),
        );
    if (bar) {
      Widget icon(String key, IconData data, String tip, VoidCallback? onTap) => IconButton(
            key: ValueKey(key),
            tooltip: tip,
            onPressed: onTap,
            constraints: const BoxConstraints(minWidth: HudStyle.touch, minHeight: HudStyle.touch),
            icon: Icon(data, size: 20),
          );
      return Container(
        key: const ValueKey('blueprintCard'),
        decoration: HudStyle.box(color: HudStyle.panelSolid),
        padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
        child: Row(children: [
          Text(context.t('blueprint:tag', args: {'n': runner.numberOf(unit)}),
              style: const TextStyle(fontWeight: FontWeight.w800, color: HudStyle.gold)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                key: const ValueKey('blueprintStatus'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: color, height: 1.15)),
          ),
          if (stopped)
            icon('blueprintResumeAll', Icons.play_arrow, context.t('blueprint:resumeAll'), onResumeAll)
          else
            icon('blueprintPause', plan.paused ? Icons.play_arrow : Icons.pause,
                context.t(plan.paused ? 'blueprint:resume' : 'blueprint:pause'), () => runner.setPaused(unit.id, !plan.paused)),
          icon('blueprintEdit', Icons.edit, context.t('blueprint:edit'), () => onEdit()),
          icon('blueprintClear', Icons.delete_outline, context.t('blueprint:clear'), () => _clear(context, steps.length)),
          icon('blueprintPanel', Icons.more_horiz, context.t('blueprint:tools'), onPanel),
          icon('blueprintBarClose', Icons.close, context.t('blueprint:close'), onClose),
        ]),
      );
    }
    final strip = StepStrip(
            state: state, unit: unit, steps: steps, noWay: noWay, selected: current?.id, onTap: (id) => onEdit(id));
    return Container(
      key: const ValueKey('blueprintCard'),
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(color: const Color(0xFF1A2433), borderRadius: BorderRadius.circular(12)),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // A phone held sideways shows little of the panel: why and the buttons first, the steps below.
        if (MediaQuery.sizeOf(context).height >= 500) strip,
        const SizedBox(height: 6),
        Text(text, key: const ValueKey('blueprintStatus'), style: TextStyle(fontSize: 13, color: color, height: 1.3)),
        if (!stopped && !plan.paused && waits != null && BlueprintRules.problemOf(state, me, unit, shown) == StepProblem.money)
          Text(context.t('blueprint:moneyKept'), style: const TextStyle(fontSize: 12, color: HudStyle.muted)),
        const SizedBox(height: 8),
        Row(children: [
          if (stopped)
            button('blueprintResumeAll', Icons.play_arrow, context.t('blueprint:resumeAll'), onResumeAll)
          else
            button(
                'blueprintPause',
                plan.paused ? Icons.play_arrow : Icons.pause,
                plan.paused ? context.t('blueprint:resume') : context.t('blueprint:pause'),
                () => runner.setPaused(unit.id, !plan.paused)),
          const SizedBox(width: 8),
          button('blueprintEdit', Icons.edit, context.t('blueprint:edit'), () => onEdit()),
          const SizedBox(width: 8),
          button('blueprintClear', Icons.close, context.t('blueprint:clear'), () => _clear(context, steps.length)),
        ]),
        if (MediaQuery.sizeOf(context).height < 500) ...[const SizedBox(height: 6), strip],
      ]),
    );
  }
}

/// A question before something of a blueprint is thrown away.
Future<bool> confirmBlueprint(BuildContext context, String title, String text, String yes, {String? no}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => HudStyle.themed(
          context,
          AlertDialog(
            title: Text(title),
            content: Text(text),
            actions: [
              TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(no ?? context.t('common:cancel'))),
              FilledButton(
                  key: const ValueKey('blueprintConfirm'), onPressed: () => Navigator.of(c).pop(true), child: Text(yes)),
            ],
          )),
    ) ??
    false;
