import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../services/blueprint/blueprint.dart';
import '../../services/blueprint/blueprint_rules.dart';
import '../../utils/amounts.dart';
import '../hud/game_hud_3d.dart' show ScrollsItself, TallPanel;
import '../hud/hud_style.dart';
import '../hud/model_icon.dart';
import '../hud/scroll_hint.dart';
import '../plan/wall_plan.dart';
import '../plan/wall_plan_draft.dart';
import 'blueprint_card.dart' show confirmBlueprint;
import 'blueprint_ui.dart';
import 'step_strip.dart';

/// Out of the blueprint mode without building (the "X", and Back): asks first if something was changed.
Future<void> leaveBlueprint(BuildContext context, BlueprintUi ui) async {
  if (!ui.changed ||
      await confirmBlueprint(context, context.t('blueprint:discardChangesTitle'),
          context.t('blueprint:discardChangesText'), context.t('blueprint:discardChanges'),
          no: context.t('blueprint:keepEditing'))) {
    ui.abort();
  }
}

/// The panel of the blueprint mode, in place of the action panel: the steps,
/// what can be done with the chosen one or with the brush, the brushes, and
/// Undo and Done within the thumb's reach. The map stays free above it.
class BlueprintDock extends StatelessWidget with ScrollsItself, TallPanel {
  final BlueprintUi ui;
  const BlueprintDock({super.key, required this.ui});

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Listenable.merge([ui, ui.runner()]), builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final unit = ui.unit;
    if (unit == null) return const SizedBox.shrink();
    final state = ui.state;
    final me = unit.ownerID;
    final runner = ui.runner();
    final steps = runner.stepsOf(unit.id);
    final other = ui.otherArchitect;
    final d = ui.draft;
    final total = BlueprintRules.totalCost(state, me, steps);
    if (ui.slim) return _slimBar(context, unit, steps);
    final screen = MediaQuery.sizeOf(context);
    // A window both narrow and low (split screen) has no width for the sideways row: a small phone's layout.
    if (d != null && ui.selectedStep == null && ui.pickedCityJob == null && screen.height < 500 && screen.width < 500) {
      return _smallRow(context, unit, d);
    }
    if (screen.height < 500) return _sideways(context, unit, steps);
    // A small phone while a row is drawn: no title, so that the hint is whole and the map keeps its room.
    if (d != null &&
        ui.selectedStep == null &&
        ui.pickedCityJob == null &&
        MediaQuery.sizeOf(context).height / (MediaQuery.textScalerOf(context).scale(10) / 10) < 600) {
      return _smallRow(context, unit, d);
    }
    final brushes = ui.selectedStep == null && ui.pickedCityJob == null && d == null;
    return Container(
      key: const ValueKey('blueprintDock'),
      decoration: HudStyle.box(color: HudStyle.panelSolid),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LayoutBuilder(builder: (context, box) {
          final title = context.t('blueprint:title', args: {'n': runner.numberOf(unit)});
          final long = other == null ? '' : context.t('blueprint:switchTo', args: {'n': runner.numberOf(other)});
          // The long button gives way where it would shrink the title: icon and gap, the button's
          // own padding and icon, and the X stand beside the two texts.
          final short = other != null &&
              28 + _textWidth(context, title, _titleStyle) + 54 +
                      _textWidth(context, long, Theme.of(context).textTheme.labelLarge) + HudStyle.touch >
                  box.maxWidth;
          return Row(children: [
            const Icon(Icons.edit_location_alt_outlined, color: HudStyle.gold, size: 20),
            const SizedBox(width: 8),
            Expanded(
              // The title shrinks rather than losing whom one plans for.
              child: FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: Text(title, maxLines: 1, style: _titleStyle),
              ),
            ),
            if (other != null)
              Tooltip(
                message: short ? long : '',
                child: TextButton.icon(
                  key: const ValueKey('blueprintSwitch'),
                  onPressed: () => _switchTo(context, other),
                  style: TextButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
                  icon: const Icon(Icons.swap_horiz, size: 18),
                  label: short
                      ? Text(context.t('blueprint:tag', args: {'n': runner.numberOf(other)}), semanticsLabel: long)
                      : Text(long),
                ),
              ),
            _abortButton(context),
          ]);
        }),
        Flexible(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // While a row is drawn the map needs the room: only its tools and its sum.
              if (d == null) StepStrip(
                state: state,
                unit: unit,
                steps: steps,
                noWay: runner.noWayOf(unit.id),
                selected: ui.selectedStep,
                drawn: ui.draftTiles.length,
                drawnType: d?.type,
                onTap: (id) => ui.select(id == ui.selectedStep ? null : id),
              ),
              const SizedBox(height: 6),
              _context(context, state, unit, steps, total),
            ]),
          ),
        ),
        // A chosen step or city job takes the brushes' place (tap the step again to get them back): fewer rows over the map.
        if (brushes) ...[
          const SizedBox(height: 6),
          _Brushes(ui: ui),
        ],
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            flex: 2,
            child: OutlinedButton.icon(
              key: const ValueKey('blueprintUndo'),
              onPressed: ui.canUndo ? ui.undo : null,
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
              icon: const Icon(Icons.undo, size: 18),
              label: Text(context.t('blueprint:undo'), maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: FilledButton(
              key: const ValueKey('blueprintDone'),
              onPressed: () => ui.done(byButton: true),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                            child: Text(
                  context.t(_doneKey(unit)),
                  maxLines: 1,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
      ]),
    );
  }

  /// A phone held sideways: one flat row (a second one for the distances of a
  /// ring), so that the map keeps its height.
  Widget _sideways(BuildContext context, Unit unit, List<BuildStep> steps) {
    final state = ui.state;
    final me = unit.ownerID;
    final runner = ui.runner();
    final d = ui.draft;
    final job = ui.pickedCityJob;
    final chosen = steps.indexWhere((s) => s.id == ui.selectedStep);
    final other = ui.otherArchitect;
    Widget icon(String key, IconData data, String tip, VoidCallback? onTap, {bool on = false, Color? color}) => IconButton(
          key: ValueKey(key),
          tooltip: tip,
          isSelected: on,
          onPressed: onTap,
          constraints: const BoxConstraints(minWidth: HudStyle.touch, minHeight: HudStyle.touch),
          padding: EdgeInsets.zero,
          style: on ? IconButton.styleFrom(backgroundColor: const Color(0xFF3A2F17)) : null,
          icon: Icon(data, size: 20, color: color ?? (on ? HudStyle.gold : null)),
        );
    Widget text(String words, {Color color = HudStyle.text}) => Flexible(
          child: Text(words,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: color, height: 1.15)),
        );
    final List<Widget> content;
    // A row's tools, on a line of their own under it.
    final rowTools = <Widget>[];
    // Why the chosen step waits, on a line of its own: a reason is never cut.
    String? why;
    Color? whyColor;
    if (job != null) {
      content = [
        text(context.t('blueprint:cityJob', args: {'name': job.type.nameIn(context)})),
        const SizedBox(width: 6),
        FilledButton(
            key: const ValueKey('blueprintTakeOver'), onPressed: () => ui.takeOver(job), child: Text(context.t('blueprint:takeOver'))),
      ];
    } else if (chosen >= 0) {
      final step = steps[chosen];
      final waits = stepWaits(context, state, me, unit, step, noWay: runner.noWayOf(unit.id).contains(step.id));
      if (ui.movingStep != step.id) {
        why = waits?.$1;
        whyColor = waits?.$3;
      }
      content = [
        icon('step-back', Icons.chevron_left, context.t('blueprint:back'), () => ui.select(null)),
        text(ui.movingStep == step.id ? context.t('blueprint:tapNewTile') : '${chosen + 1} · ${stepName(context, state, me, step)}',
            color: waits?.$3 ?? HudStyle.text),
        icon('stepEarlier', Icons.arrow_back, context.t('blueprint:earlier'), chosen == 0 ? null : () => ui.moveStep(step.id, -1)),
        icon('stepLater', Icons.arrow_forward, context.t('blueprint:later'),
            chosen == steps.length - 1 ? null : () => ui.moveStep(step.id, 1)),
        icon('stepMove', step.isRow ? Icons.edit : Icons.open_with, context.t(step.isRow ? 'blueprint:change' : 'blueprint:move'),
            () => ui.change(step)),
        icon('stepRemove', Icons.delete_outline, context.t('blueprint:remove'), () => ui.removeStep(step.id), color: HudStyle.bad),
      ];
    } else if (d != null) {
      final tiles = ui.draftTiles.length;
      final (_, blocked) = d.openings;
      final open = d.mode == PlanMode.ring && blocked > 0;
      content = [
        icon('blueprintKeepRow', Icons.chevron_left, context.t('blueprint:brushes'), ui.keepRow),
        Expanded(
          flex: 2,
          // (as many lines as it takes: nothing is cut)
          child: _lines(Text(
              '${context.t(_toolKey(d))} · '
              '${context.t(d.isDam ? 'blueprint:damRow' : 'blueprint:wallRow', count: tiles)}'
              '${open ? ' · ${context.t('blueprint:gap', count: blocked)}' : ''}',
              key: const ValueKey('blueprintDrawn'),
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: open ? HudStyle.gold : HudStyle.text, height: 1.15))),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _lines(CostRow({for (final e in ResearchRules.buildCost(state, me, d.type).entries) e.key: e.value * tiles},
              state: state, me: me)),
        ),
      ];
      rowTools.addAll([
        icon('mode-tap', Icons.touch_app, context.t('blueprint:tap'), () {
          d.setGateTool(false);
          d.setMode(PlanMode.tap);
        }, on: d.mode == PlanMode.tap && !d.gateTool),
        icon('mode-line', Icons.timeline, context.t('blueprint:draw'), () {
          d.setGateTool(false);
          d.setMode(PlanMode.line);
        }, on: d.mode == PlanMode.line && !d.gateTool),
        if (!d.isDam) ...[
          icon('mode-ring', Icons.fort, context.t('blueprint:ring'), d.center == null ? null : () {
            d.setGateTool(false);
            d.setMode(PlanMode.ring);
          }, on: d.mode == PlanMode.ring),
          icon('mode-gate', Icons.door_front_door_outlined, context.t('blueprint:gate'), () => d.setGateTool(!d.gateTool), on: d.gateTool),
        ],
      ]);
    } else {
      content = [
        if (steps.isNotEmpty)
          icon('blueprintToggle', ui.stepsShown ? Icons.brush_outlined : Icons.format_list_numbered,
              context.t(ui.stepsShown ? 'blueprint:brushes' : 'blueprint:steps'), ui.toggleSteps),
        Expanded(
          child: ui.stepsShown && steps.isNotEmpty
              ? StepStrip(
                  state: state,
                  unit: unit,
                  steps: steps,
                  noWay: runner.noWayOf(unit.id),
                  onTap: ui.select,
                  compact: true)
              : _Brushes(ui: ui, compact: true),
        ),
      ];
    }
    return LayoutBuilder(builder: (context, box) {
      // Left under the first line: half a target of the tools, so that there is something to scroll to.
      final line = rowTools.isEmpty && why == null ? double.infinity : math.max(HudStyle.touch, box.maxHeight - 8 - HudStyle.touch / 2);
      return Container(
      key: const ValueKey('blueprintDock'),
      decoration: HudStyle.box(color: HudStyle.panelSolid),
      padding: const EdgeInsets.fromLTRB(8, 4, 6, 4),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          _abortButton(context),
          const SizedBox(width: 8),
          if (other != null)
            TextButton(
              key: const ValueKey('blueprintSwitch'),
              onPressed: () => _switchTo(context, other),
              style: TextButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch), padding: EdgeInsets.zero),
              child: Text('${context.t('blueprint:tag', args: {'n': runner.numberOf(unit)})} ⇄'),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(context.t('blueprint:tag', args: {'n': runner.numberOf(unit)}),
                  style: const TextStyle(fontWeight: FontWeight.w800, color: HudStyle.gold)),
            ),
          Expanded(child: ConstrainedBox(constraints: BoxConstraints(maxHeight: line), child: Row(children: content))),
          icon('blueprintUndo', Icons.undo, context.t('blueprint:undo'), ui.canUndo ? ui.undo : null),
          FilledButton(
            key: const ValueKey('blueprintDone'),
            onPressed: () => ui.done(byButton: true),
            style: FilledButton.styleFrom(
                minimumSize: const Size(HudStyle.touch, HudStyle.touch), padding: const EdgeInsets.symmetric(horizontal: 14)),
            child: Text(context.t(_doneKey(unit, short: true)), maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ]),
        if (why != null)
          Flexible(
            child: ScrollHint(
              child: SizedBox(
                width: double.infinity,
                child: Text(why,
                    key: const ValueKey('blueprintStepStatus'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: whyColor, height: 1.15)),
              ),
            ),
          ),
        if (rowTools.isNotEmpty)
          Flexible(
            child: ScrollHint(
              key: const ValueKey('blueprintToolScroll'),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 2,
            children: [
              ...rowTools,
              if (d!.mode == PlanMode.ring && !d.isDam)
                for (var r = 1; r <= WallPlanDraft.maxRadius; r++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: ChoiceChip(
                      key: ValueKey('radius-$r'),
                      label: Text(WallPlanner.aroundLabels[r - 1]),
                      selected: d.radius == r,
                      showCheckmark: false,
                      onSelected: (_) => d.setRadius(r),
                    ),
                  ),
            ],
          ),
              ),
            ),
          ),
      ]),
    );
    });
  }

  /// A part of the first line: as high as its words, scrolling only where the panel is lower than they are.
  static Widget _lines(Widget child) => SingleChildScrollView(child: child);

  /// The mode as one row: what is being put where, the tools, Undo and Done.
  Widget _slimBar(BuildContext context, Unit unit, List<BuildStep> steps) {
    final runner = ui.runner();
    final brush = ui.brush;
    final d = ui.draft;
    final drawn = ui.draftTiles.length;
    final what = ui.movingStep != null
        ? context.t('blueprint:tapNewTile')
        : d != null
            ? (drawn == 0
                ? context.t(d.isDam ? 'blueprint:dam' : 'blueprint:walls')
                : context.t(d.isDam ? 'blueprint:damRow' : 'blueprint:wallRow', count: drawn))
            : brush?.nameIn(context) ?? context.t('blueprint:title', args: {'n': runner.numberOf(unit)});
    return Container(
      key: const ValueKey('blueprintBar'),
      decoration: HudStyle.box(color: HudStyle.panelSolid),
      padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
      child: Row(children: [
        if (brush != null) SizedBox(width: 30, height: 30, child: FittedBox(child: ModelIcon.building(brush, size: 30))),
        const SizedBox(width: 6),
        Expanded(
          child: Text(what,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: HudStyle.text, height: 1.15)),
        ),
        IconButton(
          key: const ValueKey('blueprintExpand'),
          tooltip: context.t('blueprint:tools'),
          onPressed: ui.expand,
          icon: const Icon(Icons.expand_less_rounded),
        ),
        IconButton(
          key: const ValueKey('blueprintUndo'),
          tooltip: context.t('blueprint:undo'),
          onPressed: ui.canUndo ? ui.undo : null,
          icon: const Icon(Icons.undo),
        ),
        const SizedBox(width: 4),
        FilledButton(
          key: const ValueKey('blueprintDone'),
          onPressed: () => ui.done(byButton: true),
          style: FilledButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch), padding: const EdgeInsets.symmetric(horizontal: 14)),
          child: Text(context.t(_doneKey(unit, short: true)), maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }

  static const TextStyle _titleStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: HudStyle.text);

  static double _textWidth(BuildContext context, String text, TextStyle? style) {
    final painter = TextPainter(
        text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context))
      ..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// Out of the mode without building: asks first if something was changed.
  Widget _abortButton(BuildContext context) => IconButton(
        key: const ValueKey('blueprintAbort'),
        tooltip: context.t('blueprint:close'),
        constraints: const BoxConstraints(minWidth: HudStyle.touch, minHeight: HudStyle.touch),
        padding: EdgeInsets.zero,
        icon: const Icon(Icons.close, size: 20),
        onPressed: () => leaveBlueprint(context, ui),
      );

  /// Says that building starts with this button (a held blueprint does not).
  String _doneKey(Unit unit, {bool short = false}) {
    final runner = ui.runner();
    if (!ui.changed) return 'blueprint:close';
    if (runner.stopped() || (runner.planOf(unit.id)?.paused ?? false)) return 'blueprint:done';
    return short ? 'blueprint:startShort' : 'blueprint:start';
  }

  /// Draws for the other architect; the screen's selection follows.
  void _switchTo(BuildContext context, Unit other) => ui.onSwitch?.call(other.id);

  Widget _context(BuildContext context, GameState state, Unit unit, List<BuildStep> steps, Map<ResourceType, int> total) {
    final me = unit.ownerID;
    final job = ui.pickedCityJob;
    if (job != null) {
      return _box([
        Text(context.t('blueprint:cityJob', args: {'name': job.type.nameIn(context)}), style: _bold),
        const SizedBox(height: 6),
        FilledButton(
          key: const ValueKey('blueprintTakeOver'),
          onPressed: () => ui.takeOver(job),
          child: Text(context.t('blueprint:takeOver')),
        ),
      ]);
    }
    final i = steps.indexWhere((s) => s.id == ui.selectedStep);
    if (i >= 0) {
      final step = steps[i];
      final waits = stepWaits(context, state, me, unit, step, noWay: ui.runner().noWayOf(unit.id).contains(step.id));
      final moving = ui.movingStep == step.id;
      return _box([
        Text('${i + 1} · ${stepName(context, state, me, step)}', style: _bold),
        const SizedBox(height: 2),
        Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(moving ? context.t('blueprint:tapNewTile') : waits?.$1 ?? context.t('blueprint:ready'),
              key: const ValueKey('blueprintStepStatus'),
              style: TextStyle(fontSize: 12.5, color: moving ? HudStyle.gold : waits?.$3 ?? HudStyle.muted)),
          CostRow(BlueprintRules.totalCost(state, me, [step])),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          for (final (key, icon, label, onTap) in [
            ('stepEarlier', Icons.arrow_back, context.t('blueprint:earlier'), i == 0 ? null : () => ui.moveStep(step.id, -1)),
            ('stepLater', Icons.arrow_forward, context.t('blueprint:later'), i == steps.length - 1 ? null : () => ui.moveStep(step.id, 1)),
            ('stepMove', step.isRow ? Icons.edit : Icons.open_with, context.t(step.isRow ? 'blueprint:change' : 'blueprint:move'), () => ui.change(step)),
            ('stepRemove', Icons.delete_outline, context.t('blueprint:remove'), () => ui.removeStep(step.id)),
          ])
            Expanded(
              child: InkWell(
                key: ValueKey(key),
                onTap: onTap,
                borderRadius: BorderRadius.circular(10),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: HudStyle.touch),
                  child: Opacity(
                    opacity: onTap == null ? 0.35 : 1,
                    child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(icon, size: 19, color: key == 'stepRemove' ? HudStyle.bad : HudStyle.text),
                      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: HudStyle.text)),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      ]);
    }
    final d = ui.draft;
    if (d != null) return _rowTools(context, state, me, d);
    final brush = ui.brush;
    if (brush != null) {
      return _box([
        Text(context.t('blueprint:tapToPlace', args: {'name': brush.nameIn(context)}), style: _bold),
        const SizedBox(height: 4),
        Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (!ResearchRules.canBuild(state, me, brush))
            Text(context.t('blueprint:waitsResearch'), style: const TextStyle(fontSize: 12.5, color: blueprintAmber)),
          CostRow(ResearchRules.buildCost(state, me, brush)),
        ]),
      ]);
    }
    return _box([
      Text(steps.isEmpty ? context.t('blueprint:pickBrush') : context.t('blueprint:tapStep'),
          style: const TextStyle(fontSize: 12.5, color: HudStyle.muted, height: 1.3)),
      if (steps.isNotEmpty) ...[
        const SizedBox(height: 4),
        Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(
              context.t('blueprint:roundsCount',
                  count: BlueprintRules.rounds(state, me, unit.position, steps)),
              style: const TextStyle(fontSize: 12.5, color: HudStyle.text)),
          CostRow(total, state: state, me: me),
        ]),
      ],
    ]);
  }

  /// The word of the tool in use.
  static String _toolKey(WallPlanDraft d) => d.gateTool
      ? 'blueprint:gate'
      : switch (d.mode) {
          PlanMode.tap => 'blueprint:tap',
          PlanMode.line => 'blueprint:draw',
          PlanMode.ring => 'blueprint:ring',
        };

  /// How a row is put on the map: the tools, a ring's distances and what to do.
  List<Widget> _toolControls(BuildContext context, WallPlanDraft d) {
    Widget tool(Key key, IconData? icon, String label, bool selected, VoidCallback? onTap) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Material(
              key: key,
              color: selected ? const Color(0xFF3A2F17) : const Color(0xFF1E2836),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: selected ? HudStyle.gold : const Color(0x24FFFFFF), width: selected ? 1.5 : 1)),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: HudStyle.touch),
                  child: Opacity(
                    opacity: onTap == null ? 0.4 : 1,
                    child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                      if (icon != null) Icon(icon, size: 18, color: selected ? HudStyle.gold : HudStyle.muted),
                      FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(label,
                              maxLines: 1,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: HudStyle.text))),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        );
    return [
      const SizedBox(height: 4),
      Row(children: [
        tool(const ValueKey('mode-tap'), Icons.touch_app, context.t('blueprint:tap'), d.mode == PlanMode.tap && !d.gateTool, () {
          d.setGateTool(false);
          d.setMode(PlanMode.tap);
        }),
        tool(const ValueKey('mode-line'), Icons.timeline, context.t('blueprint:draw'), d.mode == PlanMode.line && !d.gateTool, () {
          d.setGateTool(false);
          d.setMode(PlanMode.line);
        }),
        if (!d.isDam) ...[
          tool(const ValueKey('mode-ring'), Icons.fort, context.t('blueprint:ring'), d.mode == PlanMode.ring, d.center == null ? null : () {
            d.setGateTool(false);
            d.setMode(PlanMode.ring);
          }),
          tool(const ValueKey('mode-gate'), Icons.door_front_door_outlined, context.t('blueprint:gate'), d.gateTool,
              () => d.setGateTool(!d.gateTool)),
        ],
      ]),
      if (d.mode == PlanMode.ring && !d.isDam) ...[
        const SizedBox(height: 4),
        Row(children: [
          for (var r = 1; r <= WallPlanDraft.maxRadius; r++)
            tool(ValueKey('radius-$r'), null, WallPlanner.aroundLabels[r - 1], d.radius == r, () => d.setRadius(r)),
        ]),
      ],
      const SizedBox(height: 4),
      Text(
          d.gateTool
              ? context.t('blueprint:hintGate')
              : context.t(switch (d.mode) {
                  PlanMode.tap => d.isDam ? 'blueprint:hintTapDam' : 'blueprint:hintTap',
                  PlanMode.line => d.isDam ? 'blueprint:hintDrawDam' : 'blueprint:hintDraw',
                  PlanMode.ring => 'blueprint:hintRing',
                }),
          style: const TextStyle(fontSize: 12, color: HudStyle.muted, height: 1.3)),
    ];
  }

  /// The row tool on a small phone: who, Undo and Start in the first line, then what is drawn.
  Widget _smallRow(BuildContext context, Unit unit, WallPlanDraft d) {
    final state = ui.state;
    final me = unit.ownerID;
    final runner = ui.runner();
    final other = ui.otherArchitect;
    final tiles = ui.draftTiles.length;
    final (gates, blocked) = d.openings;
    final open = d.mode == PlanMode.ring && blocked > 0;
    final tag = context.t('blueprint:tag', args: {'n': runner.numberOf(unit)});
    const target = Size(HudStyle.touch, HudStyle.touch);
    return Container(
      key: const ValueKey('blueprintDock'),
      decoration: HudStyle.box(color: HudStyle.panelSolid),
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          _abortButton(context),
          const SizedBox(width: 8),
          if (other != null)
            TextButton(
              key: const ValueKey('blueprintSwitch'),
              onPressed: () => _switchTo(context, other),
              style: TextButton.styleFrom(minimumSize: target, padding: EdgeInsets.zero),
              child: Text('$tag ⇄'),
            )
          else
            Text(tag, style: const TextStyle(fontWeight: FontWeight.w800, color: HudStyle.gold)),
          const Spacer(),
          IconButton(
            key: const ValueKey('blueprintUndo'),
            tooltip: context.t('blueprint:undo'),
            constraints: const BoxConstraints(minWidth: HudStyle.touch, minHeight: HudStyle.touch),
            onPressed: ui.canUndo ? ui.undo : null,
            icon: const Icon(Icons.undo),
          ),
          const SizedBox(width: 4),
          FilledButton(
            key: const ValueKey('blueprintDone'),
            onPressed: () => ui.done(byButton: true),
            style: FilledButton.styleFrom(minimumSize: target, padding: const EdgeInsets.symmetric(horizontal: 14)),
            child: Text(context.t(_doneKey(unit, short: true)), maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ]),
        Flexible(
          child: ScrollHint(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                IconButton(
                  key: const ValueKey('blueprintKeepRow'),
                  tooltip: context.t('blueprint:brushes'),
                  constraints: const BoxConstraints(minWidth: HudStyle.touch, minHeight: HudStyle.touch),
                  onPressed: ui.keepRow,
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(
                            text: tiles == 0
                                ? context.t(d.isDam ? 'blueprint:dam' : 'blueprint:walls')
                                : context.t(d.isDam ? 'blueprint:damRow' : 'blueprint:wallRow', count: tiles)),
                        if (open)
                          TextSpan(
                              text: ' · ${context.t('blueprint:gap', count: blocked)}',
                              style: const TextStyle(color: HudStyle.gold)),
                      ]),
                      key: const ValueKey('blueprintDrawn'),
                      style: _bold,
                    ),
                    if (tiles > 0)
                      CostRow({for (final e in ResearchRules.buildCost(state, me, d.type).entries) e.key: e.value * tiles},
                          state: state, me: me),
                  ]),
                ),
              ]),
              if (d.mode == PlanMode.ring && !open && gates > 0)
                Text(context.t('blueprint:gates', count: gates), style: const TextStyle(fontSize: 12, color: HudStyle.muted)),
              if (!ResearchRules.canBuild(state, me, d.type))
                Text(context.t('blueprint:waitsResearch'), style: const TextStyle(fontSize: 12, color: blueprintAmber)),
              ..._toolControls(context, d),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _rowTools(BuildContext context, GameState state, String me, WallPlanDraft d) {
    final tiles = ui.draftTiles;
    final cost = ResearchRules.buildCost(state, me, d.type);
    final (gates, blocked) = d.openings;
    return _box([
      Row(children: [
        Expanded(
          child: Text(
              tiles.isEmpty
                  ? context.t(d.isDam ? 'blueprint:dam' : 'blueprint:walls')
                  : context.t(d.isDam ? 'blueprint:damRow' : 'blueprint:wallRow', count: tiles.length),
              key: const ValueKey('blueprintDrawn'),
              style: _bold),
        ),
        TextButton.icon(
          key: const ValueKey('blueprintKeepRow'),
          onPressed: ui.keepRow,
          style: TextButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
          icon: const Icon(Icons.chevron_left, size: 20),
          label: Text(context.t('blueprint:brushes')),
        ),
      ]),
      if (tiles.isNotEmpty) CostRow({for (final e in cost.entries) e.key: e.value * tiles.length}, state: state, me: me),
      if (d.mode == PlanMode.ring && blocked > 0)
        Text(context.t('blueprint:notClosed', count: blocked), style: const TextStyle(fontSize: 12, color: HudStyle.gold))
      else if (d.mode == PlanMode.ring && gates > 0)
        Text(context.t('blueprint:gates', count: gates), style: const TextStyle(fontSize: 12, color: HudStyle.muted)),
      if (!ResearchRules.canBuild(state, me, d.type))
        Text(context.t('blueprint:waitsResearch'), style: const TextStyle(fontSize: 12, color: blueprintAmber)),
      ..._toolControls(context, d),
    ]);
  }

  static const TextStyle _bold = TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: HudStyle.text);

  static Widget _box(List<Widget> children) => Container(
        padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
        decoration: BoxDecoration(color: const Color(0xFF1A2433), borderRadius: BorderRadius.circular(12)),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}

/// A cost with the resource icons; with [state], what the store lacks is red.
class CostRow extends StatelessWidget {
  final Map<ResourceType, int> cost;
  final GameState? state;
  final String? me;
  const CostRow(this.cost, {super.key, this.state, this.me});

  @override
  Widget build(BuildContext context) {
    final have = state?.getPlayerResources(me!);
    return Wrap(spacing: 8, children: [
      for (final e in cost.entries)
        if (e.value > 0)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(shortCost(e.value),
                style: TextStyle(
                    fontSize: 12.5, color: have != null && have.getAmount(e.key) < e.value ? HudStyle.bad : HudStyle.text)),
            const SizedBox(width: 2),
            ResourceIcon(e.key, size: 13),
          ]),
    ]);
  }
}

/// The brushes: walls and dams, the architect's buildings (locked ones can be
/// planned ahead), and the barracks, which only a commander builds.
class _Brushes extends StatelessWidget {
  final BlueprintUi ui;
  final bool compact;
  const _Brushes({required this.ui, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final state = ui.state;
    final me = ui.unit!.ownerID;
    final unit = ui.unit!;
    // What an architect builds, asked of the unit itself (rested, on open land).
    final rested = unit.resetActions();
    final land = Tile(position: unit.position, type: TileType.grass);
    final can = [
      BuildingType.wall,
      BuildingType.dam,
      if (rested is BuilderUnit)
        for (final t in BuildRules.unitBuildableTypes)
          if (t != BuildingType.wall && t != BuildingType.dam && (rested as BuilderUnit).canBuild(t, land)) t,
    ];
    bool known(BuildingType t) => ResearchRules.canBuild(state, me, t);
    final types = [
      for (final t in can)
        if (t == BuildingType.wall || t == BuildingType.dam || known(t)) t,
      BuildingType.barracks,
      for (final t in can)
        if (t != BuildingType.wall && t != BuildingType.dam && !known(t)) t,
    ];
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    return SizedBox(
      height: compact ? 38 + 18 * scale : 46 + 32 * scale,
      child: ListView(
        key: const ValueKey('blueprintBrushes'),
        scrollDirection: Axis.horizontal,
        children: [
          for (final t in types)
            () {
              final barracks = t == BuildingType.barracks;
              final chosen = ui.brush == t;
              final locked = !barracks && !known(t);
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Opacity(
                  opacity: barracks ? 0.45 : 1,
                  child: Material(
                    color: chosen ? const Color(0xFF3A2F17) : const Color(0xFF1E2836),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: chosen ? HudStyle.gold : const Color(0x24FFFFFF), width: chosen ? 2 : 1)),
                    child: InkWell(
                      key: ValueKey('brush-${t.name}'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => barracks ? ui.onMessage?.call(context.t('blueprint:commanderOnly')) : ui.chooseBrush(t),
                      child: SizedBox(
                        // Wide enough that the name is never cut.
                        width: blueprintTileWidth(context, t.nameIn(context), oneLine: compact),
                        child: Stack(children: [
                          if (locked) const Positioned(right: 4, top: 4, child: Icon(Icons.lock_outline, size: 13, color: blueprintAmber)),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(3, 4, 3, 3),
                            child: Column(children: [
                              Expanded(child: Center(child: FittedBox(child: ModelIcon.building(t, size: 30)))),
                              Text(t.nameIn(context),
                                  textAlign: TextAlign.center,
                                  maxLines: compact ? 1 : 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: blueprintTileStyle),
                            ]),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
              );
            }(),
        ],
      ),
    );
  }
}
