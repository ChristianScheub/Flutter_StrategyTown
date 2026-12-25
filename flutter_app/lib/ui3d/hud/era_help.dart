// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import 'hud_style.dart';
import '../../l10n/engine_texts.dart';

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
                child: Text(context.t('eraHelp:tip'), style: const TextStyle(color: Color(0xFF241A08), fontSize: 13, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 10),
              Flexible(child: Text(title, style: const TextStyle(color: HudStyle.text, fontSize: 17, fontWeight: FontWeight.w800))),
            ]),
            const SizedBox(height: 8),
            Text(text, style: const TextStyle(color: HudStyle.text, fontSize: 14, height: 1.3)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                  child: Text(context.t('eraHelp:stays'),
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
                child: Text(context.t('eraHelp:understood'), style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ]),
          ]),
        ),
      );
}

/// The first hint of the era chip.
class EraCoach extends StatelessWidget {
  final VoidCallback onUnderstood;

  /// The era's number, for its name.
  final int era;

  const EraCoach({super.key, required this.era, required this.onUnderstood});

  @override
  Widget build(BuildContext context) => CoachCard(
        title: context.t('eraHelp:coachTitle'),
        text: context.t('eraHelp:coachText', args: {'era': eraNameIn(context, era), 'roman': EraRules.romanOf(era)}),
        onUnderstood: onUnderstood,
      );
}

/// What the words of the era screens mean ("?").
abstract final class EraHelp {
  /// [capped]: a mission set in its time, where no next era opens.
  static Future<void> show(BuildContext context, {bool capped = false}) => showDialog<void>(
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
                  Expanded(
                      child: Text(context.t('eraHelp:title'),
                          style: TextStyle(color: HudStyle.text, fontSize: 20, fontWeight: FontWeight.w800))),
                  IconButton(icon: const Icon(Icons.close), tooltip: context.t('common:close'), onPressed: () => Navigator.of(dialogContext).pop()),
                ]),
              ),
              Flexible(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), shrinkWrap: true, children: [
                  _item(context.t('eraHelp:itemEra'),
                      context.t('eraHelp:eraText', args: {
                        'count': EraRules.eras.length,
                        'list': EraRules.eras.map((e) => '${e.roman} ${e.nameIn(context)}').join(', '),
                        'last': EraRules.eras.last.nameIn(context),
                        'prev': EraRules.info(EraRules.eras.last.number - 1).nameIn(context),
                      })),
                  _item(context.t('eraHelp:itemGate'),
                      capped
                          ? context.t('researchPhone:notInMission')
                          : context.t('eraHelp:gateText', args: {'percent': (TechTree.eraProgress * 100).round()})),
                  _item(context.t('eraHelp:itemCatchUp'),
                      context.t('eraHelp:catchUpText', count: EraRules.minTurns, args: {
                        'rival': (EraRules.rivalShare * 100).round(),
                        'ally': (EraRules.allyShare * 100).round(),
                        'count': EraRules.minTurns,
                      })),
                  _item(context.t('eraHelp:itemGap'),
                      context.t('eraHelp:gapText', args: {'max': EraRules.gapDefenceMax})),
                  _item(context.t('eraHelp:itemTrade'),
                      context.t('eraHelp:tradeText', args: {
                        'human': EraRules.humanWindow,
                        'ai': EraRules.aiWindow,
                        'resale': EraRules.resaleBan,
                      })),
                  _item(context.t('eraHelp:itemRound'), context.t('eraHelp:roundText')),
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
