// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../services/blueprint/blueprint.dart';
import '../../services/blueprint/blueprint_rules.dart';
import '../../utils/amounts.dart';
import '../hud/hud_style.dart';
import '../hud/model_icon.dart';

/// The amber of "waiting".
const Color blueprintAmber = Color(0xFFE3A84E);

/// Why a step waits, as the player reads it (null: it does not).
(String, IconData, Color)? stepWaits(BuildContext context, GameState state, String me, Unit unit, BuildStep step,
    {bool noWay = false}) {
  if (noWay) return (context.t('blueprint:noWay'), Icons.wrong_location_outlined, HudStyle.bad);
  switch (BlueprintRules.problemOf(state, me, unit, step)) {
    case null:
      return null;
    case StepProblem.money:
      final have = state.getPlayerResources(me);
      final short = [
        for (final e in ResearchRules.buildCost(state, me, step.type).entries)
          if (e.value > have.getAmount(e.key)) '${shortCost(e.value - have.getAmount(e.key))} ${e.key.wordIn(context)}'
      ].join(', ');
      return (context.t('blueprint:waitsMoney', args: {'short': short}), Icons.schedule_rounded, blueprintAmber);
    case StepProblem.research:
      return (context.t('blueprint:waitsResearch'), Icons.lock_outline, blueprintAmber);
    case StepProblem.blocked:
      // A row has many tiles and no one reason.
      final why = step.isRow ? null : BlueprintRules.reason(state, step.site, BlueprintRules.buildError(state, me, unit, step), type: step.type);
      return (
        why == null ? context.t('blueprint:waitsTile') : context.t('blueprint:waitsTileWhy', args: {'reason': why}),
        Icons.block,
        HudStyle.bad
      );
  }
}

/// The name of a step: the building, or the walls with their number.
String stepName(BuildContext context, GameState state, String me, BuildStep step) => step.isRow
    ? context.t(step.type == BuildingType.dam ? 'blueprint:damRow' : 'blueprint:wallRow',
        count: BlueprintRules.open(state, me, step).length)
    : step.type.nameIn(context);

/// The names on brush and step tiles.
const TextStyle blueprintTileStyle = TextStyle(fontSize: 12, height: 1.2, color: HudStyle.text, fontWeight: FontWeight.w600);

/// How wide a brush or step tile is, so that [name] is never cut: all of it in
/// one line, or its longest word when it may take two.
double blueprintTileWidth(BuildContext context, String name, {required bool oneLine}) {
  final style = DefaultTextStyle.of(context).style.merge(blueprintTileStyle);
  var width = 72.0;
  for (final part in oneLine ? [name] : name.split(' ')) {
    final painter = TextPainter(
        text: TextSpan(text: part, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context))
      ..layout();
    if (painter.width + 14 > width) width = (painter.width + 14).ceilToDouble();
    painter.dispose();
  }
  return width;
}

/// The steps of a blueprint in their order, each with its number and name.
class StepStrip extends StatelessWidget {
  final GameState state;
  final Unit unit;
  final List<BuildStep> steps;
  final Set<int> noWay;
  final int? selected;

  /// How many tiles the row being drawn has (0: none is drawn).
  final int drawn;
  final BuildingType? drawnType;
  final void Function(int stepId) onTap;

  /// A flat strip for a phone held sideways: the name in one line.
  final bool compact;

  const StepStrip(
      {super.key,
      required this.state,
      required this.unit,
      required this.steps,
      required this.onTap,
      this.noWay = const {},
      this.selected,
      this.drawn = 0,
      this.drawnType,
      this.compact = false});

  @override
  Widget build(BuildContext context) {
    final me = unit.ownerID;
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    Widget tile({Key? key, required int n, required BuildingType type, required String name, Color accent = HudStyle.gold, IconData? mark, bool chosen = false, VoidCallback? onTap}) =>
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: Material(
            key: key,
            color: chosen ? const Color(0xFF3A2F17) : const Color(0xFF1A2433),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: chosen ? HudStyle.gold : accent.withValues(alpha: 0.55), width: chosen ? 2 : 1.2)),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: SizedBox(
                width: blueprintTileWidth(context, name, oneLine: compact),
                child: Stack(children: [
                  Positioned(left: 6, top: 3, child: Text('$n', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: accent))),
                  if (mark != null) Positioned(right: 4, top: 4, child: Icon(mark, size: 15, color: accent)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(3, 6, 3, 3),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Expanded(child: Center(child: FittedBox(child: ModelIcon.building(type, size: 30)))),
                      Text(name,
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
        );

    final current = BlueprintRules.current(state, me, unit, steps, noWay: noWay)?.id;
    return SizedBox(
      height: compact ? 40 + 18 * scale : 48 + 32 * scale,
      child: ListView(
        key: const ValueKey('blueprintSteps'),
        scrollDirection: Axis.horizontal,
        children: [
          for (var i = 0; i < steps.length; i++)
            () {
              final s = steps[i];
              var waits = stepWaits(context, state, me, unit, s, noWay: noWay.contains(s.id));
              // Short of money only the step the architect is at waits; the others are just later.
              if (s.id != current && BlueprintRules.problemOf(state, me, unit, s) == StepProblem.money) waits = null;
              return tile(
                  key: ValueKey('step-${s.id}'),
                  n: i + 1,
                  type: s.type,
                  name: stepName(context, state, me, s),
                  accent: waits?.$3 ?? HudStyle.gold,
                  mark: waits?.$2,
                  chosen: s.id == selected,
                  onTap: () => onTap(s.id));
            }(),
          if (drawn > 0 && drawnType != null)
            tile(
                key: const ValueKey('step-drawn'),
                n: steps.length + 1,
                type: drawnType!,
                name: context.t(drawnType == BuildingType.dam ? 'blueprint:damRow' : 'blueprint:wallRow', count: drawn),
                chosen: true),
          if (steps.isEmpty && drawn == 0)
            Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(context.t('blueprint:empty'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
            ),
        ],
      ),
    );
  }
}
