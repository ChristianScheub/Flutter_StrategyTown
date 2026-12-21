// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'hud_style.dart';

/// A first-time hint: "Tip", a title, a text, and "Understood". It stays until
/// the player taps (the words can be looked up under "?").
class CoachCard extends StatelessWidget {
  final String title, text;
  final VoidCallback onUnderstood;

  const CoachCard({super.key, required this.title, required this.text, required this.onUnderstood});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: Container(
          key: const ValueKey('eraCoach'),
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          decoration: HudStyle.box(color: const Color(0xF5131A24), radius: 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: HudStyle.gold, borderRadius: BorderRadius.circular(12)),
                child: const Text('Tip', style: TextStyle(color: Color(0xFF241A08), fontSize: 13, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 10),
              Flexible(child: Text(title, style: const TextStyle(color: HudStyle.text, fontSize: 17, fontWeight: FontWeight.w800))),
            ]),
            const SizedBox(height: 8),
            Text(text, style: const TextStyle(color: HudStyle.text, fontSize: 14, height: 1.3)),
            const SizedBox(height: 8),
            Row(children: [
              const Expanded(
                  child: Text('Stays until you tap. The words are explained under ?.',
                      style: TextStyle(color: HudStyle.muted, fontSize: 12))),
              const SizedBox(width: 8),
              FilledButton(
                key: const ValueKey('eraCoachDone'),
                style: FilledButton.styleFrom(
                    backgroundColor: HudStyle.gold,
                    foregroundColor: const Color(0xFF241A08),
                    minimumSize: const Size(0, HudStyle.touch),
                    shape: const StadiumBorder()),
                onPressed: onUnderstood,
                child: const Text('Understood', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ]),
          ]),
        ),
      );
}

/// The first hint of the era chip.
class EraCoach extends StatelessWidget {
  final String roman;
  final VoidCallback onUnderstood;

  const EraCoach({super.key, required this.roman, required this.onUnderstood});

  @override
  Widget build(BuildContext context) => CoachCard(
        title: 'Your era',
        text: '$roman is your era, and next to it your research runs. A tap opens the research tree, '
            'the arrow \u25be compares eras with the rivals and opens military mastery.',
        onUnderstood: onUnderstood,
      );
}

/// What the words of the era screens mean ("?").
abstract final class EraHelp {
  static Future<void> show(BuildContext context) => showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog(
          backgroundColor: HudStyle.panelSolid,
          insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: ConstrainedBox(
            key: const ValueKey('eraHelp'),
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 620),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 6, 0),
                child: Row(children: [
                  const Expanded(
                      child: Text('What the words mean',
                          style: TextStyle(color: HudStyle.text, fontSize: 20, fontWeight: FontWeight.w800))),
                  IconButton(icon: const Icon(Icons.close), tooltip: 'Close', onPressed: () => Navigator.of(dialogContext).pop()),
                ]),
              ),
              Flexible(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), shrinkWrap: true, children: [
                  _item('Era',
                      '${EraRules.eras.length} eras: ${EraRules.eras.map((e) => '${e.roman} ${e.name}').join(', ')}. Your era is the highest one that is open to you. A later era takes longer to research. One technology of the ${EraRules.eras.last.name} costs less than one of the ${EraRules.info(EraRules.eras.last.number - 1).name}, but the era holds many more of them, so once it is complete it costs more as a whole.'),
                  _item('Gate',
                      'The next era opens when ${(TechTree.eraProgress * 100).round()} % of the technologies of your era are researched and its key technology too.'),
                  _item('Catch-up (seen: −30 %)',
                      'A technology that a rival you can see already knows takes ${(EraRules.rivalShare * 100).round()} % less time, one an ally knows ${(EraRules.allyShare * 100).round()} % less, but never less than ${EraRules.minTurns} rounds. The cost stays.'),
                  _item('Era gap',
                      'In your own city you defend better against an attacker from a later era: one defence point per era, up to ${EraRules.gapDefenceMax}.'),
                  _item('Trading a technology',
                      'One technology per deal, of your era or an earlier one, and the receiver needs a library. Between a person and a computer player one trade in ${EraRules.humanWindow} rounds, between two computer players one in ${EraRules.aiWindow}. A bought technology cannot be sold on for ${EraRules.resaleBan} rounds.'),
                  _item('R', 'Rounds.'),
                ]),
              ),
            ]),
          ),
        ),
      );

  static Widget _item(String title, String text) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: HudStyle.gold, fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(text, style: const TextStyle(color: HudStyle.text, fontSize: 14, height: 1.3)),
        ]),
      );
}
