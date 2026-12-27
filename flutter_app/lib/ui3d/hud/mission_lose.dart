// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_scenarios/game_scenarios.dart';

import '../../l10n/app_texts.dart';
import 'hud_style.dart';

/// How the mission [id] is lost, in the words of the briefing: its conditions (`campaign:<id>.lose.n`) and the round
/// limit. A condition whose text is missing is left out (campaign_texts_test fails for it).
List<String> missionLoseLines(BuildContext context, String id) {
  final mission = Campaign.byId(id)?.objectives;
  if (mission == null) return const [];
  return [
    for (var i = 0; i < mission.defeat.length; i++)
      if (context.t('campaign:$id.lose.${i + 1}', fallback: '') case final text when text.isNotEmpty) text,
    if (mission.roundLimit != null) context.t('campaignScreens:roundEnds', args: {'round': mission.roundLimit!}),
  ];
}

/// "You lose if:" over those lines, where the goals are told. Nothing for a mission that cannot be lost.
class LoseBlock extends StatelessWidget {
  final String mission;
  final double size;
  final TextAlign align;

  const LoseBlock(this.mission, {super.key, this.size = 12, this.align = TextAlign.start});

  @override
  Widget build(BuildContext context) {
    final lines = missionLoseLines(context, mission);
    if (lines.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const ValueKey('mission-lose'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: align == TextAlign.center ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
      children: [
        Text(context.t('campaignScreens:loseIf'),
            textAlign: align, style: TextStyle(color: HudStyle.bad, fontSize: size, fontWeight: FontWeight.w700)),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text('• $line', textAlign: align, style: TextStyle(color: HudStyle.text, fontSize: size)),
          ),
      ],
    );
  }
}
