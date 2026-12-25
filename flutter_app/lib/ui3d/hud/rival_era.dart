// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import 'era_chip.dart';
import 'era_view.dart';
import 'hud_style.dart';
import 'tech_tree_3d.dart' show TechStatus, TechTree3D;
import '../../l10n/engine_texts.dart';

/// Under a rival's card in the diplomacy window: how the two of you stand in
/// eras, and the technologies the rival knows that you lack with the time
/// that catching up saves. A chip leads on: into the deal builder with the
/// technology preselected (not at war) or into the research
/// tree. Shows only what the game lets the player know (a rival that is not
/// seen says so and shows nothing).
class RivalEraBlock extends StatelessWidget {
  final GameState state;
  final String me, other, otherName;

  /// A deal can be made (not at war).
  final bool canDeal;

  /// A chip was tapped (the technology id): opens a deal with it taken.
  final ValueChanged<String> onDeal;

  /// A chip leads to the research tree (the technology id, null: no one).
  final ValueChanged<String?> onTree;

  /// How many chips show before "+n more".
  static const int maxChips = 6;

  const RivalEraBlock({
    super.key,
    required this.state,
    required this.me,
    required this.other,
    required this.otherName,
    required this.canDeal,
    required this.onDeal,
    required this.onTree,
  });

  /// The technologies [other] knows and [me] lacks and could use: the ones
  /// that can be started now first, then the rest by era.
  static List<Technology> missing(GameState state, String me, String other) {
    final theirs = state.researchOf(other).completed;
    final mine = state.researchOf(me).completed;
    final out = [
      for (final t in TechTree.standard.technologies)
        if (t.implemented && theirs.contains(t.id) && !mine.contains(t.id)) t,
    ];
    int rank(Technology t) => TechTree3D.statusOf(state, me, t) == TechStatus.available ? 0 : 1;
    out.sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      return r != 0 ? r : a.era.compareTo(b.era);
    });
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final vis = EraRules.visibleRivals(state, me);
    final seen = vis.contains(other);
    if (!seen) {
      return Padding(
        key: ValueKey('rival-era-$other'),
        padding: const EdgeInsets.only(top: 10),
        child: Row(children: [
          const Icon(Icons.visibility_off, size: 18, color: HudStyle.muted),
          const SizedBox(width: 8),
          Expanded(
              child: Text(context.t('rivalEra:notSeen', args: {'name': otherName}),
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5))),
        ]),
      );
    }
    final rows = EraView.standings(state, me);
    final mine = rows.first;
    final theirs = rows.firstWhere((r) => r.id == other);
    final ally = state.diplomacy.alliesOf(me).contains(other);
    final share = ((ally ? EraRules.allyShare : EraRules.rivalShare) * 100).round();
    final list = missing(state, me, other);
    final shown = list.take(maxChips).toList();

    Widget line(String label, Widget mineCell, Widget theirCell) => Row(children: [
          Expanded(flex: 2, child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: HudStyle.muted, fontSize: 13.5))),
          Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: mineCell)),
          Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: theirCell)),
        ]);
    Text t(String s, {Color? color}) => Text(s, style: TextStyle(color: color ?? HudStyle.text, fontSize: 14, fontWeight: FontWeight.w600));
    final cmp = EraView.against(mine, theirs);
    Widget up(String s) => Row(mainAxisSize: MainAxisSize.min, children: [
          if ((theirs.techs ?? 0) > (mine.techs ?? 0)) const Icon(Icons.arrow_upward, size: 15, color: HudStyle.bad),
          t(s),
        ]);

    return Column(
      key: ValueKey('rival-era-$other'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: BoxDecoration(
            color: const Color(0x0DFFFFFF),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: HudStyle.rim),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                  flex: 2,
                  child: Text(context.t('rivalEra:eraComparison'),
                      style: const TextStyle(color: HudStyle.gold, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.1))),
              Expanded(flex: 2, child: Text(context.t('rivalEra:you'), style: const TextStyle(color: HudStyle.own, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1))),
              Expanded(
                  flex: 2,
                  child: Text(otherName.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: HudStyle.bad, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1))),
            ]),
            const SizedBox(height: 4),
            line(
                context.t('rivalEra:era'),
                Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  EraBadge(EraRules.romanOf(mine.era!), size: 26),
                  Text(eraNameIn(context, mine.era!), style: const TextStyle(color: HudStyle.text, fontSize: 12.5, fontWeight: FontWeight.w600)),
                ]),
                Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    EraBadge(EraRules.romanOf(theirs.era!), size: 26, filled: false),
                    if (cmp != null && cmp != 0) ...[
                      const SizedBox(width: 4),
                      Icon(cmp > 0 ? Icons.arrow_upward : Icons.arrow_downward, size: 16, color: cmp > 0 ? HudStyle.bad : HudStyle.good),
                      Text(cmp > 0 ? context.t('rivalEra:ahead') : context.t('rivalEra:behind'), style: TextStyle(color: cmp > 0 ? HudStyle.bad : HudStyle.good, fontSize: 12)),
                    ],
                  ]),
                  Text(eraNameIn(context, theirs.era!), style: const TextStyle(color: HudStyle.text, fontSize: 12.5, fontWeight: FontWeight.w600)),
                ])),
            const SizedBox(height: 4),
            line(context.t('rivalEra:technologies'), t('${mine.techs}'), up('${theirs.techs}')),
            // (a mission set in its time has no next era)
            if (!ResearchRules.eraCapped(state)) ...[
            const SizedBox(height: 4),
            line(
                context.t('rivalEra:nextEra'),
                t(mine.next == null
                    ? context.t('rivalEra:lastEra')
                    : context.t('rivalEra:percentTo', args: {'percent': '${mine.percent}', 'next': EraRules.romanOf(mine.next!)})),
                t(theirs.next == null
                    ? context.t('rivalEra:lastEra')
                    : context.t('rivalEra:percentTo', args: {'percent': '${theirs.percent}', 'next': EraRules.romanOf(theirs.next!)}))),
            ],
          ]),
        ),
        if (list.isNotEmpty)
          Container(
            key: ValueKey('catch-up-$other'),
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            decoration: BoxDecoration(
              color: const Color(0x14E3C27E),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: HudStyle.gold.withValues(alpha: 0.6)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.south_east, size: 16, color: HudStyle.gold),
                const SizedBox(width: 6),
                Text(context.t('rivalEra:catchUp'),
                    style: TextStyle(color: HudStyle.gold, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
              ]),
              const SizedBox(height: 4),
              Text(
                  context.t('rivalEra:catchUpLine', count: list.length, args: {
                    'count': list.length,
                    'percent': share,
                    'ally': ally ? context.t('rivalEra:allyTag') : '',
                    'action': canDeal ? context.t('rivalEra:tapOffer') : context.t('rivalEra:tapTree'),
                  }),
                  style: const TextStyle(color: HudStyle.text, fontSize: 13.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final tech in shown) _chip(context, tech),
                if (list.length > shown.length)
                  _more(context, list.length - shown.length),
              ]),
            ]),
          ),
      ],
    );
  }

  Widget _chip(BuildContext context, Technology tech) {
    final time = EraView.timeOf(state, me, tech);
    final status = TechTree3D.statusOf(state, me, tech);
    final locked = status == TechStatus.locked;
    final roman = EraRules.romanOf(tech.era);
    final sub = locked
        ? context.t('rivalEra:chipLocked', args: {'roman': roman})
        : context.t('rivalEra:chipTime', args: {
            'roman': roman,
            'time': time.shortened ? '${time.base} → ${time.now}' : '${time.now}',
          });
    return Semantics(
      button: true,
      label: '${tech.nameIn(context)}, $sub. ${canDeal ? context.t('rivalEra:makeOffer') : context.t('rivalEra:showTree')}',
      child: InkWell(
        key: ValueKey('catch-up-chip-${tech.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => canDeal ? onDeal(tech.id) : onTree(tech.id),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 120),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0x1A8FD48A),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: HudStyle.good.withValues(alpha: 0.75)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.south_east, size: 18, color: HudStyle.good),
            const SizedBox(width: 8),
            Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tech.nameIn(context), style: const TextStyle(color: HudStyle.text, fontSize: 14, fontWeight: FontWeight.w700)),
              Text(sub, style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _more(BuildContext context, int n) => InkWell(
        key: ValueKey('catch-up-more-$other'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => onTree(null),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 64),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: HudStyle.rim)),
          child: Text(context.t('rivalEra:more', args: {'count': n}), style: const TextStyle(color: HudStyle.text, fontSize: 14, fontWeight: FontWeight.w700)),
        ),
      );
}
