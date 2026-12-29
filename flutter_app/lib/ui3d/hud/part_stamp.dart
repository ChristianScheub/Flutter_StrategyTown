// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../l10n/app_texts.dart';
import 'era_moment.dart';
import 'feel.dart';
import 'hud_style.dart';
import 'mission_lose.dart';
import 'part_news.dart';
import 'scroll_hint.dart';

/// A part of a mission is done, the whole screen: what was done, the new goals, and enemies that came. It stays until
/// "Continue"; "Show on map" goes to the new goal.
class PartStamp extends StatelessWidget {
  final PartNews news;
  final VoidCallback onDone;
  final VoidCallback? onShow;

  const PartStamp({super.key, required this.news, required this.onDone, this.onShow});

  @override
  Widget build(BuildContext context) {
    String goal(String id) => context.t('campaign:${news.mission}.goal.$id');
    final goals = [for (final id in news.goals) goal(id)];
    final low = MediaQuery.sizeOf(context).height < 560;
    final gap = SizedBox(height: low ? 8 : 16);
    const text = TextStyle(color: HudStyle.text, fontSize: 16);
    final buttons = <Widget>[
      if (onShow != null)
        OutlinedButton(
          key: const ValueKey('partShow'),
          style: OutlinedButton.styleFrom(
              foregroundColor: HudStyle.gold,
              side: const BorderSide(color: HudStyle.gold),
              minimumSize: const Size(160, 48),
              shape: const StadiumBorder()),
          onPressed: onShow,
          child: Text(context.t('campaign:showOnMap'), textAlign: TextAlign.center),
        ),
      FilledButton(
        key: const ValueKey('partContinue'),
        style: FilledButton.styleFrom(
            backgroundColor: HudStyle.gold,
            foregroundColor: const Color(0xFF241A08),
            minimumSize: const Size(160, 48),
            shape: const StadiumBorder()),
        onPressed: onDone,
        child: Text(context.t('campaign:continue'), style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    ];
    return Material(
      key: const ValueKey('partStamp'),
      color: const Color(0xFF070B10),
      child: Stack(children: [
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
                        Text(context.t('campaign:${news.mission}.title'),
                            textAlign: TextAlign.center, style: const TextStyle(color: HudStyle.muted, fontSize: 14)),
                        gap,
                        Text(context.t('campaign:partDone', args: {'done': news.done, 'total': news.total}),
                            key: const ValueKey('partTitle'),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: HudStyle.gold, fontSize: low ? 22 : 28, fontWeight: FontWeight.w800)),
                        gap,
                        for (final id in news.finished)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text.rich(
                              TextSpan(children: [
                                const WidgetSpan(
                                    alignment: PlaceholderAlignment.middle,
                                    child: Icon(Icons.check_circle, size: 16, color: HudStyle.good)),
                                TextSpan(text: ' ${goal(id)}'),
                              ]),
                              textAlign: TextAlign.center,
                              style: text,
                            ),
                          ),
                        gap,
                        Text(context.t('campaign:newGoal', count: goals.length, args: {'goals': goals.join(context.t('common:listAnd'))}),
                            textAlign: TextAlign.center, style: text.copyWith(fontWeight: FontWeight.w700)),
                        gap,
                        // The goals that begin come with what loses them.
                        LoseBlock(news.mission, size: 14, align: TextAlign.center),
                        if (news.newEnemies) ...[
                          gap,
                          Text(context.t('campaign:newEnemies'), textAlign: TextAlign.center, style: text),
                        ],
                      ]),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, low ? 8 : 24),
              child: Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 8, children: buttons),
            ),
          ]),
        ),
      ]),
    );
  }
}
