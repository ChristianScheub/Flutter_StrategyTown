// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../plan/wall_plan.dart';
import '../plan/wall_plan_draft.dart';
import 'action_panel_3d.dart';
import 'game_hud_3d.dart' show ScrollsItself;
import 'hud_style.dart';
import 'model_icon.dart' show ResourceIcon;
import '../../utils/amounts.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';

/// Laying out a wall plan for an architect: a ring around a city, a line
/// drawn on the map, or tiles tapped one by one. Shown in place of the
/// action panel; the map shows the plan as it takes shape.
class WallPlanSheet extends StatelessWidget with ScrollsItself {
  final WallPlanDraft draft;
  final void Function(WallPlan plan) onStart;
  final VoidCallback onCancel;

  const WallPlanSheet({super.key, required this.draft, required this.onStart, required this.onCancel});

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: draft, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final big = ActionPanel3D.touch(context);
    final state = draft.state;
    final unit = GameState.unitById(state.units, draft.unitId);
    final player = unit?.ownerID ?? state.currentPlayerId;
    final plan = draft.plan;
    final walls = draft.wallsToBuild;
    final dam = draft.isDam;
    final cost = WallPlanner.costOf(state, player, type: draft.type);
    final affordable = WallPlanner.affordable(state, player, type: draft.type);
    final researched = ResearchRules.canBuild(state, player, draft.type);
    final hasCity = draft.center != null;
    final double gap = 8;
    return Container(
      key: const ValueKey('wallPlanSheet'),
      decoration: HudStyle.box(color: HudStyle.panelSolid),
      padding: EdgeInsets.fromLTRB(14, 10, 8, big ? 14 : 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(dam ? Icons.water_rounded : Icons.fort, color: HudStyle.gold, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                  dam ? (draft.changing ? context.t('wallPlan:changeDamPlan') : context.t('wallPlan:planADam')) : (draft.changing ? context.t('wallPlan:changeWallPlan') : context.t('wallPlan:planWalls')),
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: HudStyle.text)),
            ),
            if (big && !dam)
              Tooltip(
                key: const ValueKey('planLegend'),
                triggerMode: TooltipTriggerMode.tap,
                showDuration: const Duration(seconds: 6),
                message: context.t('wallPlan:legendTip'),
                child: const SizedBox(
                  width: HudStyle.touch,
                  height: HudStyle.touch,
                  child: Icon(Icons.help_outline, color: HudStyle.muted),
                ),
              ),
            IconButton(
              tooltip: context.t('common:cancel'),
              onPressed: onCancel,
              icon: const Icon(Icons.close),
            ),
          ]),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: draft.mode == PlanMode.ring && _ringNote(context, draft) != null
                        ? Text(context.t('wallPlan:ringNoteTap', args: {'note': _ringNote(context, draft)!}),
                            key: const ValueKey('ringNote'),
                            style: const TextStyle(fontSize: 13, color: HudStyle.muted, height: 1.3))
                        : Text(_hint(context, big), style: const TextStyle(fontSize: 13, color: HudStyle.muted, height: 1.3)),
                  ),
                  SizedBox(height: gap),
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Row(children: [
                      for (final (mode, icon, label) in [
                        (PlanMode.tap, Icons.touch_app, context.t('wallPlan:modeTap')),
                        if (!dam) (PlanMode.ring, Icons.fort, context.t('wallPlan:modeRing')),
                        (PlanMode.line, Icons.timeline, context.t('wallPlan:modeLine')),
                      ]) ...[
                        if (mode != PlanMode.tap) const SizedBox(width: 8),
                        Expanded(
                            child: _ModeButton(
                          key: ValueKey('mode-${mode.name}'),
                          icon: icon,
                          label: label,
                          selected: draft.mode == mode,
                          enabled: mode != PlanMode.ring || hasCity,
                          onTap: () => draft.setMode(mode),
                        )),
                      ],
                    ]),
                  ),
                  SizedBox(height: gap),
                  if (draft.mode == PlanMode.ring)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(key: const ValueKey('ringDistance'), children: [
                          for (var r = 1; r <= WallPlanDraft.maxRadius; r++) ...[
                            if (r > 1) const SizedBox(width: 6),
                            Expanded(
                              child: _Pill(
                                key: ValueKey('radius-$r'),
                                label: WallPlanner.aroundLabels[r - 1],
                                sub: context.t('wallPlan:wallsAt', count: draft.wallsAt(r)),
                                selected: draft.radius == r,
                                onTap: () => draft.setRadius(r),
                              ),
                            ),
                          ],
                        ]),
                      ]),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Row(children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const ValueKey('planUndo'),
                            onPressed: draft.canUndo ? draft.undo : null,
                            icon: const Icon(Icons.undo, size: 18),
                            label: Text(draft.mode == PlanMode.line ? context.t('wallPlan:undoCorner') : context.t('wallPlan:undoTile')),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            key: const ValueKey('planClear'),
                            onPressed: draft.canUndo ? draft.clear : null,
                            child: Text(context.t('wallPlan:clear')),
                          ),
                        ),
                      ]),
                    ),
                ],
              ),
            ),
          ),
          // On a phone the marks are explained behind the help button. Outside
          // the scrolling part, so the summary below never covers the legend.
          if (!big && !dam) ...[
            SizedBox(height: gap),
            const Padding(padding: EdgeInsets.only(right: 6), child: _Legend()),
          ],
          SizedBox(height: gap),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: _Summary(
              walls: walls,
              rounds: draft.rounds,
              openings: draft.mode == PlanMode.ring ? draft.openings : null,
              cost: cost,
              affordable: affordable,
              researched: researched,
              dam: dam,
            ),
          ),
          SizedBox(height: gap),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Row(children: [
              OutlinedButton(onPressed: onCancel, child: Text(context.t('common:cancel'))),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  key: const ValueKey('startWallPlan'),
                  onPressed: plan == null || !researched ? null : () => onStart(plan),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  child: Text(draft.changing ? context.t('wallPlan:goOn') : (dam ? context.t('wallPlan:startDam') : context.t('wallPlan:startWall')),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }

  /// What to do on the map; shorter on a phone, where the map is small.
  String _hint(BuildContext context, bool short) => switch (draft.mode) {
        PlanMode.line when draft.isDam => context.t('wallPlan:hintLineDam'),
        PlanMode.tap when draft.isDam => context.t('wallPlan:hintTapDam'),
        PlanMode.ring when short => context.t('wallPlan:hintRingShort'),
        PlanMode.ring => context.t('wallPlan:hintRing'),
        PlanMode.line when short => context.t('wallPlan:hintLineShort'),
        PlanMode.line => context.t('wallPlan:hintLine'),
        PlanMode.tap when short => context.t('wallPlan:hintTapShort'),
        PlanMode.tap => context.t('wallPlan:hintTap'),
      };
}

class _ModeButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _ModeButton(
      {super.key,
      required this.icon,
      required this.label,
      required this.selected,
      required this.enabled,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fg = !enabled ? HudStyle.muted.withValues(alpha: 0.5) : (selected ? const Color(0xFFF2D9A6) : HudStyle.text);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? const Color(0xFF3A2F17) : const Color(0xFF1E2836),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? HudStyle.gold : const Color(0x1FFFFFFF), width: selected ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: enabled ? onTap : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 20, color: fg),
                const SizedBox(height: 2),
                Text(label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg, height: 1.15)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Where the ring stands, and a warning while the city can still grow
/// (its city tiles then reach a close ring).
String? _ringNote(BuildContext context, WallPlanDraft draft) {
  final id = draft.cityId;
  if (id == null) return null;
  final city = draft.state.buildings.firstWhere((b) => b.id == id);
  final n = draft.radius;
  final where = n == WallPlanDraft.maxRadius
      ? context.t('wallPlan:aroundFarmland')
      : n == 1
          ? context.t('wallPlan:rightOutside')
          : context.t('wallPlan:roomOutside', count: n - 1);
  if (city.level >= 5) return where;
  final grows = city.level < 3 ? context.t('wallPlan:levels3and5') : context.t('wallPlan:level5');
  return n <= 2 ? context.t('wallPlan:growsAt', args: {'where': where, 'grows': grows}) : where;
}

class _Pill extends StatelessWidget {
  final String label;
  final String? sub;
  final bool selected;
  final VoidCallback onTap;

  const _Pill({super.key, required this.label, this.sub, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? const Color(0xFF3A2F17) : const Color(0xFF1E2836),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: selected ? HudStyle.gold : const Color(0x24FFFFFF), width: selected ? 1.5 : 1),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: SizedBox(
              width: sub == null ? HudStyle.touch : null,
              height: HudStyle.touch,
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(label,
                      maxLines: 1,
                      style: TextStyle(
                          height: 1.1,
                          fontSize: sub == null ? 15 : 13.5,
                          fontWeight: FontWeight.w700,
                          color: selected ? const Color(0xFFF2D9A6) : HudStyle.text)),
                  if (sub != null)
                    Text(sub!, maxLines: 1, style: const TextStyle(fontSize: 11, height: 1.1, color: HudStyle.muted)),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// What the marks on the map mean.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget item(String mark, Color bg, Color fg, String text, {bool outlined = true}) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              constraints: const BoxConstraints(minWidth: 22),
              height: 20,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(10),
                border: outlined ? Border.all(color: fg, width: 1.3) : null,
              ),
              child: Text(mark, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: fg, height: 1)),
            ),
            const SizedBox(width: 6),
            Text(text, style: const TextStyle(fontSize: 12, color: HudStyle.muted)),
          ],
        );
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: [
        item('1', const Color(0xFFE6EEFA), const Color(0xFF1A2230), context.t('wallPlan:legendOrder'), outlined: false),
        item('~', const Color(0xFF0F2A3A), const Color(0xFF9AD3F0), context.t('wallPlan:legendWater')),
        item(context.t('wallPlan:legendGateMark'), const Color(0xFF131A24), HudStyle.gold, context.t('wallPlan:legendOpen')),
        item('×', const Color(0xFF2A1512), HudStyle.bad, context.t('wallPlan:legendBlocked')),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  final int walls;
  final Map<ResourceType, int> cost;
  final int rounds;

  /// For a ring: the gates left open and the tiles where a building is in
  /// the way (null for other plans).
  final (int, int)? openings;
  final int affordable;
  final bool researched;
  final bool dam;

  const _Summary(
      {required this.walls,
      required this.rounds,
      required this.openings,
      required this.cost,
      required this.affordable,
      required this.researched,
      this.dam = false});

  @override
  Widget build(BuildContext context) {
    final stone = (cost[ResourceType.stone] ?? 0) * walls;
    final wood = (cost[ResourceType.wood] ?? 0) * walls;
    // A missing research stops the plan; short stone only slows it down.
    final String? warning = researched
        ? null
        : (dam ? context.t('wallPlan:damsNotResearched') : context.t('wallPlan:wallsNotResearched'));
    final String? note = !researched || walls == 0 || affordable >= walls
        ? null
        : affordable == 0
            ? (dam ? context.t('wallPlan:notEnoughDam') : context.t('wallPlan:notEnoughWall'))
            : context.t('wallPlan:canPayNow', args: {'n': affordable});
    final o = openings;
    final (String, Color, IconData)? closure = o == null || walls == 0
        ? null
        : o.$2 > 0
            ? (
                context.t('wallPlan:notClosed', count: o.$2),
                HudStyle.gold,
                Icons.lock_open_rounded
              )
            : o.$1 > 0
                ? (context.t('wallPlan:ringClosedGates', count: o.$1), HudStyle.good, Icons.lock_outline)
                : (context.t('wallPlan:ringClosed'), HudStyle.good, Icons.lock_outline);
    Widget line(IconData icon, Color color, String text) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 6),
            Expanded(child: Text(text, style: TextStyle(fontSize: 13, color: color, height: 1.3))),
          ]),
        );
    return Container(
      key: const ValueKey('wallPlanSummary'),
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      decoration: BoxDecoration(color: const Color(0xFF1A2433), borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text(
              dam
                  ? (walls == 0 ? context.t('wallPlan:noWater') : context.t('wallPlan:stretchCount', count: walls))
                  : (walls == 0 ? context.t('wallPlan:noWalls') : context.t('wallPlan:wallCount', count: walls)),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: HudStyle.text)),
          if (walls > 0)
            Text(context.t('wallPlan:roundsCount', count: rounds),
                style: const TextStyle(fontSize: 13, color: HudStyle.muted)),
          if (walls > 0)
            Expanded(
              // The same drawn icons as the resources in the top bar; on a
              // narrow screen the costs shrink rather than run out.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  for (final (type, amount) in [(ResourceType.stone, stone), (ResourceType.wood, wood)]) ...[
                    const SizedBox(width: 10),
                    ResourceIcon(type, size: 16),
                    const SizedBox(width: 4),
                    Text(shortCost(amount),
                        key: ValueKey('wallCost-${type.name}'),
                        style: const TextStyle(fontSize: 13, color: HudStyle.text)),
                  ],
                ]),
              ),
            ),
        ]),
        if (closure != null) line(closure.$3, closure.$2, closure.$1),
        if (warning != null) line(Icons.warning_amber_rounded, HudStyle.bad, warning),
        if (note != null) line(Icons.info_outline, HudStyle.gold, note),
      ]),
    );
  }
}

/// Under the architect's header: his running plan (progress, why it waits,
/// pause, change, stop), or the button that starts planning.
class WallPlanCard extends StatelessWidget {
  final GameState gameState;
  final Unit unit;
  final WallPlan? plan;
  final (PlanHold, Position?)? hold;
  final VoidCallback onPlan;

  /// Plans a dam (null: not researched).
  final VoidCallback? onPlanDam;
  final VoidCallback onEdit;
  final void Function(bool paused) onPause;
  final VoidCallback onStop;

  const WallPlanCard({
    super.key,
    required this.gameState,
    required this.unit,
    required this.plan,
    required this.hold,
    required this.onPlan,
    this.onPlanDam,
    required this.onEdit,
    required this.onPause,
    required this.onStop,
  });

  /// Shown for architects of the current, human player.
  static bool offeredFor(GameState state, Unit unit) =>
      unit.type == UnitType.architect && unit.ownerID == state.currentPlayerId && state.isHumanPlayer(unit.ownerID);

  @override
  Widget build(BuildContext context) {
    final p = plan;
    if (p == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Wrap(spacing: 8, runSpacing: 6, children: [
          OutlinedButton.icon(
            key: const ValueKey('planWalls'),
            onPressed: onPlan,
            icon: const Icon(Icons.fort, size: 18),
            label: Text(context.t('wallPlan:planWalls')),
          ),
          if (onPlanDam != null)
            OutlinedButton.icon(
              key: const ValueKey('planDam'),
              onPressed: onPlanDam,
              icon: const Icon(Icons.water_rounded, size: 18),
              label: Text(context.t('wallPlan:planDam')),
            ),
        ]),
      );
    }
    final remaining = WallPlanner.remaining(gameState, unit.ownerID, p).length;
    final built = p.total - remaining;
    final status = p.paused
        ? context.t('wallPlan:paused')
        : switch (hold?.$1) {
            PlanHold.resources => p.isDam
                ? context.t('wallPlan:waitsResourcesDam', args: {'cost': _costText(context)})
                : context.t('wallPlan:waitsResourcesWall', args: {'cost': _costText(context)}),
            PlanHold.noWay => p.isDam ? context.t('wallPlan:noWayDam') : context.t('wallPlan:noWayWall'),
            PlanHold.notResearched => p.isDam
                ? context.t('wallPlan:notResearchedDam')
                : context.t('wallPlan:notResearchedWall'),
            null => p.isDam
                ? context.t('wallPlan:builtDam', args: {'n': built + 1, 'total': p.total})
                : context.t('wallPlan:builtWall', args: {'n': built + 1, 'total': p.total}),
          };
    return Container(
      key: const ValueKey('wallPlanCard'),
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(color: const Color(0xFF1A2433), borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(p.isDam ? Icons.water_rounded : Icons.fort, size: 18, color: HudStyle.gold),
          const SizedBox(width: 6),
          Expanded(
            child: Text(p.isDam
                ? context.t('wallPlan:progressDam', args: {'built': built, 'total': p.total})
                : context.t('wallPlan:progressWall', args: {'built': built, 'total': p.total}),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: HudStyle.text)),
          ),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: p.total == 0 ? 0 : built / p.total,
            minHeight: 6,
            backgroundColor: const Color(0xFF263040),
            color: p.paused || hold != null ? HudStyle.gold : HudStyle.good,
          ),
        ),
        const SizedBox(height: 6),
        Text(status,
            style:
                TextStyle(fontSize: 13, color: hold != null && !p.paused ? HudStyle.bad : HudStyle.muted, height: 1.3)),
        const SizedBox(height: 8),
        Row(children: [
          for (final (key, icon, label, onTap) in [
            (
              'planPause',
              p.paused ? Icons.play_arrow : Icons.pause,
              p.paused ? context.t('wallPlan:resume') : context.t('wallPlan:pause'),
              () => onPause(!p.paused)
            ),
            ('planEdit', Icons.edit, context.t('wallPlan:change'), onEdit),
            ('planStop', Icons.close, context.t('wallPlan:stop'), onStop),
          ]) ...[
            if (key != 'planPause') const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                key: ValueKey(key),
                onPressed: onTap,
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
                icon: Icon(icon, size: 18),
                label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
        ]),
      ]),
    );
  }

  String _costText(BuildContext context) {
    final cost = WallPlanner.costOf(gameState, unit.ownerID, type: plan?.type ?? BuildingType.wall);
    return [
      for (final e in cost.entries)
        if (e.value > 0) '${shortCost(e.value)} ${e.key.wordIn(context)}'
    ].join(' + ');
  }
}
