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
      this.row = false,
      this.strip = true,
      this.stacked = false});

  /// A phone held sideways: the status and its buttons in one line.
  final bool row;

  /// The steps are shown (a small phone has them under "Info"). With [row] they stand beside the buttons.
  final bool strip;

  /// The status over the buttons, as narrow and tall as the line of the tiles allows.
  final bool stacked;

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
    if (row) {
      Widget icon(String key, IconData data, String tip, VoidCallback? onTap) => IconButton(
            key: ValueKey(key),
            tooltip: tip,
            onPressed: onTap,
            constraints: const BoxConstraints(minWidth: HudStyle.touch, minHeight: HudStyle.touch),
            icon: Icon(data, size: 20),
          );
      // (two lines, and more rather than a cut word)
      final status = Text(text,
          key: const ValueKey('blueprintStatus'), style: TextStyle(fontSize: 12.5, color: color, height: 1.15));
      final buttons = [
        if (stopped)
          icon('blueprintResumeAll', Icons.play_arrow, context.t('blueprint:resumeAll'), onResumeAll)
        else
          icon('blueprintPause', plan.paused ? Icons.play_arrow : Icons.pause,
              context.t(plan.paused ? 'blueprint:resume' : 'blueprint:pause'), () => runner.setPaused(unit.id, !plan.paused)),
        icon('blueprintEdit', Icons.edit, context.t('blueprint:edit'), () => onEdit()),
        icon('blueprintClear', Icons.delete_outline, context.t('blueprint:clear'), () => _clear(context, steps.length)),
      ];
      if (stacked) {
        return SingleChildScrollView(
          key: const ValueKey('blueprintCard'),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            status,
            Row(mainAxisAlignment: MainAxisAlignment.center, children: buttons),
          ]),
        );
      }
      return Container(
        key: const ValueKey('blueprintCard'),
        decoration: HudStyle.box(color: HudStyle.panelSolid),
        padding: const EdgeInsets.fromLTRB(10, 2, 4, 2),
        margin: const EdgeInsets.only(bottom: 4),
        child: strip
            ? Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                status,
                Row(children: [
                  Expanded(
                    child: StepStrip(
                        state: state, unit: unit, steps: steps, noWay: noWay, onTap: (id) => onEdit(id), compact: true),
                  ),
                  ...buttons,
                ]),
              ])
            : Row(children: [Expanded(child: status), ...buttons]),
      );
    }
    return Container(
      key: const ValueKey('blueprintCard'),
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: HudStyle.box(color: HudStyle.panelSolid),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (strip) ...[
          StepStrip(state: state, unit: unit, steps: steps, noWay: noWay, selected: current?.id, onTap: (id) => onEdit(id)),
          const SizedBox(height: 6),
        ],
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
