// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../l10n/app_texts.dart';
import 'battle_view.dart';
import 'era_moment.dart';
import 'feel.dart';
import 'hud_style.dart';
import 'scroll_hint.dart';

/// A new act of a great battle, the whole screen: what changed and the new goals. It stays until "Continue".
class ActStamp extends StatelessWidget {
  final BattleView battle;
  final VoidCallback onDone;

  const ActStamp({super.key, required this.battle, required this.onDone});

  /// "Act 2 · Battle", or where that does not fit "Act 2" and "Battle" below each other.
  Widget _title(BuildContext context, TextStyle style) {
    final args = {'number': battle.act, 'name': context.t('campaign:act.${battle.actName}')};
    final one = context.t('campaign:actStamp', args: args);
    return LayoutBuilder(builder: (context, constraints) {
      final painter = TextPainter(
          text: TextSpan(text: one, style: DefaultTextStyle.of(context).style.merge(style)),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context))
        ..layout();
      final fits = painter.width <= constraints.maxWidth;
      painter.dispose();
      return Text(fits ? one : '${context.t('campaign:actShort', args: args)}\n${args['name']}',
          key: const ValueKey('actTitle'), textAlign: TextAlign.center, style: style);
    });
  }

  @override
  Widget build(BuildContext context) {
    final goals = [for (final g in battle.stage.goals) context.t('campaign:${battle.id}.goal.${g.id}')];
    final low = MediaQuery.sizeOf(context).height < 560;
    final gap = SizedBox(height: low ? 8 : 16);
    return Material(
      key: const ValueKey('actStamp'),
      color: const Color(0xF2070B10),
      child: Stack(children: [
        // Behind the text, which stands on a ground of its own; none with reduced motion.
        if (!MediaQuery.disableAnimationsOf(context))
          const Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: StampSparks()))),
        SafeArea(
          child: Column(children: [
            Expanded(
              child: Center(
                child: ScrollHint(
                  strip: true,
                  padding: const EdgeInsets.all(16),
                  child: PopIn(
                    child: ColoredBox(
                    color: const Color(0xFF070B10),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(context.t('campaign:${battle.id}.title'),
                          textAlign: TextAlign.center, style: const TextStyle(color: HudStyle.muted, fontSize: 14)),
                      gap,
                      _title(context, TextStyle(color: HudStyle.gold, fontSize: low ? 24 : 32, fontWeight: FontWeight.w800)),
                      gap,
                      Text(context.t('campaign:${battle.id}.act.${battle.stage.id}'),
                          textAlign: TextAlign.center, style: const TextStyle(color: HudStyle.text, fontSize: 16)),
                      gap,
                      Text(context.t('campaign:newGoal', count: goals.length, args: {'goals': goals.join(context.t('common:listAnd'))}),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: HudStyle.text, fontSize: 16, fontWeight: FontWeight.w700)),
                    ]),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, low ? 8 : 24),
              child: FilledButton(
                key: const ValueKey('actContinue'),
                style: FilledButton.styleFrom(
                    backgroundColor: HudStyle.gold,
                    foregroundColor: const Color(0xFF241A08),
                    minimumSize: const Size(200, 48),
                    shape: const StadiumBorder()),
                onPressed: onDone,
                child: Text(context.t('campaign:continue'), style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// The enemy army broke: says so and why. It stays until it is tapped or closed and takes only its own room on the map.
class FleeMessage extends StatelessWidget {
  final bool generalFell;
  final VoidCallback onClose;

  const FleeMessage({super.key, required this.generalFell, required this.onClose});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        liveRegion: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Material(
            type: MaterialType.transparency,
            child: Container(
              key: const ValueKey('fleeMessage'),
              decoration: HudStyle.box(color: HudStyle.panelSolid),
              child: InkWell(
                borderRadius: BorderRadius.circular(HudStyle.radius),
                onTap: onClose,
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Flexible(
                    child: ScrollHint(
                      strip: true,
                      padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(context.t('campaign:fled'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: HudStyle.gold, fontSize: 18, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        Text(context.t(generalFell ? 'campaign:fledGeneral' : 'campaign:fledFew'),
                            textAlign: TextAlign.center, style: const TextStyle(color: HudStyle.text, fontSize: 14)),
                      ]),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('fleeClose'),
                    tooltip: context.t('common:close'),
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: const Icon(Icons.close, color: HudStyle.text),
                    onPressed: onClose,
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}
