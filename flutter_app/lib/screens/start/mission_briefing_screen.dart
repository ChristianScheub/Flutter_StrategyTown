// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../ui3d/hud/hud_style.dart';
import '../../ui3d/hud/scroll_hint.dart';
import 'campaign_common.dart';
import 'mission_map.dart';

/// The briefing of [mission], a screen of its own; true when the player starts it.
Future<bool> showMissionBriefing(BuildContext context, Scenario mission) async =>
    await Navigator.of(context).push<bool>(campaignRoute(context, (_) => MissionBriefingScreen(mission: mission))) ?? false;

/// A sword, and the words "Great battle": for a mission played in acts.
class GreatBattleLine extends StatelessWidget {
  const GreatBattleLine({super.key});

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(children: [
          WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: CustomPaint(size: const Size.square(14), painter: const _SwordPainter()),
              )),
          TextSpan(text: context.t('campaignScreens:greatBattle')),
        ]),
        style: const TextStyle(color: HudStyle.gold, fontSize: 13, fontWeight: FontWeight.w600),
      );
}

/// A sword, point to the upper right (there is none among the icons).
class _SwordPainter extends CustomPainter {
  const _SwordPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final p = Paint()
      ..color = HudStyle.gold
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * .14;
    canvas.drawLine(Offset(s * .32, s * .68), Offset(s * .9, s * .1), p);
    canvas.drawLine(Offset(s * .14, s * .46), Offset(s * .54, s * .86), p);
    canvas.drawLine(Offset(s * .34, s * .66), Offset(s * .1, s * .9), p);
  }

  @override
  bool shouldRepaint(_SwordPainter old) => false;
}

/// The lines of "How to win" without their bullets: the goals of all stages (a great battle's under their acts), when
/// the enemy flees, and how the mission is lost.
List<({String text, bool heading})> howToWin(BuildContext context, Scenario mission) {
  final o = mission.objectives!;
  final battle = o.battle;
  ({String text, bool heading}) line(String text) => (text: text, heading: false);
  ({String text, bool heading}) head(String text) => (text: text, heading: true);
  return [
    for (final (i, stage) in o.stages.indexed) ...[
      if (battle != null)
        head(context.t('campaign:actStamp', args: {
          'number': i + 1,
          'name': context.t('campaign:act.${const ['deploy', 'battle', 'decision'][i.clamp(0, 2)]}'),
        })),
      for (final goal in stage.goals) line(context.t('campaign:${mission.id}.goal.${goal.id}')),
    ],
    // A battle whose army does not break has no flee rule to tell.
    if (battle?.fleesBelow case final fleesBelow?) ...[
      if (battle!.generalBelow case final shaken?) ...[
        // Its general counts only once the army is worn down: two lines, the ordinary rule first.
        line(context.t('campaign:fleeRuleCount', args: {'count': fleesBelow})),
        line(context.t('campaign:fleeRuleShakenLine',
            args: {'act': o.stages.indexWhere((s) => s.id == battle.generalFrom) + 1, 'general': shaken})),
      ] else ...[
        if (battle.generalFrom case final from?)
          line(context.t('campaign:fleeRuleFogLater', args: {'act': o.stages.indexWhere((s) => s.id == from) + 1}))
        else
          line(context.t('campaign:fleeRuleFog')),
        // Under fog of war the strength of the enemy is not told.
        if (!(mission.start as PlacedStart).fogOfWar) line(context.t(battle.waitsFor == null ? 'campaignScreens:fleeFew' : 'campaignScreens:fleeFewReserve', args: {'count': fleesBelow})),
      ],
    ],
    if (o.defeat.isNotEmpty || o.roundLimit != null) ...[
      head(context.t('campaignScreens:loseIf')),
      // (a condition whose text is missing is left out; campaign_texts_test fails for it)
      for (var i = 0; i < o.defeat.length; i++)
        if (context.t('campaign:${mission.id}.lose.${i + 1}', fallback: '') case final text when text.isNotEmpty) line(text),
      if (o.roundLimit != null) line(context.t('campaignScreens:roundEnds', args: {'round': o.roundLimit!})),
    ],
  ];
}

class MissionBriefingScreen extends StatelessWidget {
  final Scenario mission;

  const MissionBriefingScreen({super.key, required this.mission});

  static const _heading = TextStyle(color: HudStyle.gold, fontSize: 17, fontWeight: FontWeight.w600);
  static const _body = TextStyle(color: HudStyle.text, fontSize: 14);

  Widget _bullet(Widget sign, String text) => Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 18, height: 20, child: Align(alignment: Alignment.centerLeft, child: sign)),
          Expanded(child: Text(text, style: _body)),
        ]),
      );

  /// An optional text of the mission ('' where it has none).
  String _text(BuildContext context, String key) => context.t('campaign:${mission.id}.$key', fallback: '');

  /// When and where the mission takes place; nothing for a mission without it.
  List<Widget> _when(BuildContext context) => [
        if (_text(context, 'when') case final line when line.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(line, style: const TextStyle(color: HudStyle.gold, fontSize: 13, fontWeight: FontWeight.w700)),
          ),
      ];

  /// How the mission is won and lost.
  List<Widget> _goals(BuildContext context) => [
        if (mission.objectives!.battle != null) ...[const GreatBattleLine(), const SizedBox(height: 8)],
        Semantics(header: true, child: Text(context.t('campaignScreens:howToWin'), style: _heading)),
        for (final line in howToWin(context, mission))
          line.heading
              ? Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(line.text, style: const TextStyle(color: HudStyle.gold, fontSize: 14, fontWeight: FontWeight.w600)),
                )
              : _bullet(const Icon(Icons.circle, size: 6, color: HudStyle.text), line.text),
      ];

  /// The map, the bonus stars and the story.
  List<Widget> _more(BuildContext context) {
    final stars = mission.objectives!.stars;
    return [
      MissionMap(mission: mission),
      const SizedBox(height: 12),
      if (stars.isNotEmpty) ...[
        Text(context.t('campaign:bonus'), style: _heading),
        for (final goal in stars) _bullet(const Icon(Icons.star, size: 14, color: HudStyle.gold), context.t('campaign:${mission.id}.goal.${goal.id}')),
        const SizedBox(height: 12),
      ],
      // What led to the mission, above the order; when and where stands here again, beside it.
      ..._when(context),
      if (_text(context, 'story') case final story when story.isNotEmpty)
        Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(story, style: _body)),
      Text(context.t('campaign:${mission.id}.brief'), style: const TextStyle(color: HudStyle.text, fontSize: 16, fontStyle: FontStyle.italic)),
    ];
  }

  /// A part that scrolls on its own; its scroll mark has a strip below the text.
  Widget _scrolling(String key, EdgeInsets padding, double maxWidth, List<Widget> children) => ScrollHint(
        key: ValueKey(key),
        strip: true,
        padding: padding,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return CampaignScaffold(
      title: context.t('campaign:${mission.id}.title'),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          // Sideways: how to win on the left, the rest beside it.
          child: size.width > size.height
              ? Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 900),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(
                          child: _scrolling('briefing-goals', const EdgeInsets.fromLTRB(16, 4, 8, 4), 560,
                              [..._when(context), ..._goals(context)])),
                      Expanded(child: _scrolling('briefing-more', const EdgeInsets.fromLTRB(8, 4, 16, 4), 560, _more(context))),
                    ]),
                  ),
                )
              : _scrolling('briefing-page', const EdgeInsets.fromLTRB(16, 4, 16, 4), 560,
                  [..._when(context), ..._goals(context), const SizedBox(height: 10), ..._more(context)]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
          child: Center(
            child: FilledButton(
                key: const ValueKey('mission-start'),
                style: campaignButton,
                onPressed: () => Navigator.pop(context, true),
                child: Text(context.t('campaign:start'))),
          ),
        ),
      ]),
    );
  }
}
