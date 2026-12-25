// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../render/scene_painter.dart' show OwnerColors;
import 'era_help.dart';
import 'era_view.dart';
import 'hud_style.dart';
import '../../l10n/engine_texts.dart';
import '../../l10n/player_names.dart';

/// The roman numeral of an era in a rounded box (gold when it is the player's
/// own, outlined for the others), the mark used in the header, the players
/// list and the comparison.
class EraBadge extends StatelessWidget {
  final String roman;
  final double size;
  final bool filled;
  final Color? color;

  const EraBadge(this.roman, {super.key, this.size = 30, this.filled = true, this.color});

  @override
  Widget build(BuildContext context) {
    final tone = color ?? HudStyle.gold;
    return Container(
      constraints: BoxConstraints(minWidth: size, minHeight: size),
      padding: EdgeInsets.symmetric(horizontal: size * 0.18),
      decoration: BoxDecoration(
        color: filled ? tone : Colors.transparent,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: tone, width: 1.6),
      ),
      // Centred without filling the space the parent offers.
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(roman,
            style: TextStyle(
                color: filled ? const Color(0xFF241A08) : tone,
                fontSize: size * 0.5 < 11 ? 11 : size * 0.5,
                height: 1.1,
                fontWeight: FontWeight.w900)),
      ),
    );
  }
}

/// ONE chip in the header for era and research (the round is on the end turn
/// button): the era of the player, what is being researched and how long it
/// takes. A tap opens the research tree, the arrow beside it the comparison
/// with the rivals .
class EraChip extends StatelessWidget {
  final GameState state;
  final bool compact;
  final VoidCallback onResearch;
  final VoidCallback onCompare;

  static const double _maxTextScale = 1.15;

  const EraChip({super.key, required this.state, required this.compact, required this.onResearch, required this.onCompare});

  /// How much of [a] is done (0..1), from the time it takes now.
  static double progressOf(GameState state, String me, ActiveResearch a) {
    final tech = TechTree.standard.byId(a.techId);
    if (tech == null) return 0;
    final total = ResearchRules.turnsFor(state, me, tech);
    final all = total < a.turnsLeft ? a.turnsLeft : total;
    return all <= 0 ? 0 : (1 - a.turnsLeft / all).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final me = state.currentPlayerId;
    final era = EraRules.eraOf(state, me);
    final roman = EraRules.romanOf(era);
    final active = state.researchOf(me).active.values.toList();
    final idle = active.isEmpty;
    final first = idle ? null : active.first;
    final techName = first == null ? null : techNameIn(context, first.techId);
    final extra = active.length > 1 ? ' +${active.length - 1}' : '';
    final line1 = idle ? (compact ? context.t('eraChip:research') : context.t('eraChip:chooseResearch')) : '$techName$extra';
    final line2 = idle ? eraNameIn(context, era) : context.t('eraChip:rLeft', args: {'count': first!.turnsLeft});
    final progress = idle ? null : progressOf(state, me, first!);
    final label = idle
        ? context.t('eraChip:chipLabelIdle', args: {'roman': roman, 'name': eraNameIn(context, era)})
        : context.t('eraChip:chipLabel', count: first!.turnsLeft, args: {
            'roman': roman,
            'name': eraNameIn(context, era),
            'tech': '$techName',
            'count': first.turnsLeft,
          });

    // Only the lines that fit whole are shown, none cut with "…": the badge says the era, and what a screen reader
    // says stays complete. On a narrow phone the chip takes no more room than it always did.
    final textRoom = compact ? (MediaQuery.sizeOf(context).width - 302).clamp(58.0, 76.0) : 150.0;
    final titleStyle = TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: compact ? 12.5 : 13, height: 1.15);
    final subStyle = TextStyle(color: HudStyle.muted, fontSize: compact ? 11.5 : 12, height: 1.15);
    final scaler = MediaQuery.textScalerOf(context).clamp(minScaleFactor: 1, maxScaleFactor: _maxTextScale);
    bool whole(String text, TextStyle style) {
      final painter = TextPainter(
          text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
          textDirection: Directionality.of(context),
          textScaler: scaler,
          maxLines: 1)
        ..layout();
      final fits = painter.width <= textRoom;
      painter.dispose();
      return fits;
    }

    final showTitle = whole(line1, titleStyle);
    final showSub = whole(line2, subStyle);

    final main = Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: HudStyle.withKey(context, context.t('eraChip:researchTip'), 'R'),
        child: InkWell(
          key: const ValueKey('researchButton'),
          borderRadius: BorderRadius.circular(24),
          onTap: onResearch,
          onLongPress: onCompare,
          child: ConstrainedBox(
            // The whole chip is the button, not only its text.
            constraints: const BoxConstraints(minHeight: 45),
            child: Padding(
            // The era badge is square: it needs room inside the round end of the chip.
            padding: EdgeInsets.fromLTRB(compact ? 11 : 12, 0, 6, 0),
            // The contents stand in the middle of the chip; the progress line runs along its
            // lower edge. (Contents hung at the bottom before and stuck out of the round end.)
            // A big text size of the phone must not push them out of the fixed height.
            child: MediaQuery.withClampedTextScaling(
              minScaleFactor: 1,
              maxScaleFactor: _maxTextScale,
              child: Stack(alignment: Alignment.center, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                EraBadge(roman, size: compact ? 28 : 30, key: ValueKey('eraBadge-$roman')),
                SizedBox(width: compact ? 6 : 8),
                if (showTitle || showSub)
                  Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (showTitle)
                      Text(line1, key: const ValueKey('eraChipTitle'), maxLines: 1, softWrap: false, style: titleStyle),
                    if (showSub) Text(line2, key: const ValueKey('eraChipSub'), maxLines: 1, softWrap: false, style: subStyle),
                  ])
                else
                  const Icon(Icons.science, key: ValueKey('eraChipIcon'), size: 20, color: HudStyle.gold),
              ]),
              if (progress != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 4,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: SizedBox(
                      height: 3,
                      child: LinearProgressIndicator(
                        key: const ValueKey('researchProgress'),
                        value: progress,
                        backgroundColor: const Color(0x33FFFFFF),
                        color: HudStyle.gold,
                      ),
                    ),
                  ),
                ),
            ]),
            ),
          )),
        ),
      ),
    );

    final gifts = state.researchOf(me).giftsPending;
    final chip = Material(
      color: Colors.transparent,
      child: Container(
        key: const ValueKey('eraChip'),
        height: 47,
        decoration: BoxDecoration(
          color: HudStyle.panel,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: idle ? HudStyle.gold : HudStyle.rim, width: idle ? 1.6 : 1),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          main,
          ...[
            Container(width: 1, height: 26, color: HudStyle.rim),
            Tooltip(
              message: context.t('eraChip:compareTip'),
              child: InkWell(
                key: const ValueKey('eraCompare'),
                customBorder: const CircleBorder(),
                onTap: onCompare,
                child: const SizedBox(width: HudStyle.touch, height: HudStyle.touch, child: Icon(Icons.expand_more, size: 24)),
              ),
            ),
          ],
        ]),
      ),
    );
    if (gifts == 0) return chip;
    // The gift waits: a gold "!" on the rim, until it is chosen.
    return Stack(clipBehavior: Clip.none, children: [
      chip,
      Positioned(
        top: -4,
        left: 24,
        child: IgnorePointer(
          child: Container(
            key: const ValueKey('giftBadge'),
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: HudStyle.gold, shape: BoxShape.circle, border: Border.all(color: HudStyle.panelSolid, width: 1.5)),
            child: const Text('!', style: TextStyle(color: Color(0xFF241A08), fontSize: 13, fontWeight: FontWeight.w900)),
          ),
        ),
      ),
    ]);
  }
}


/// The comparison of eras (popover under the chip): the player and every
/// rival the player may see, with era, technologies and the way to the next
/// era. A rival that is not seen shows nothing but its name: the screens do
/// not tell more than the game lets the player know ([EraRules.visibleRivals]).
class EraComparison extends StatelessWidget {
  final GameState state;
  final VoidCallback onClose;

  /// Shown inside another page (the Eras tab): no box and no close button.
  final bool embedded;

  /// Brings the first hint back (null: only the word list opens).
  final VoidCallback? onHelp;

  /// Opens the mastery tab and the choice of the era gift (null: not offered).
  final VoidCallback? onMastery;
  final VoidCallback? onGift;

  const EraComparison(
      {super.key, required this.state, required this.onClose, this.embedded = false, this.onHelp, this.onMastery, this.onGift});

  @override
  Widget build(BuildContext context) {
    final me = state.currentPlayerId;
    final rows = EraView.standings(state, me);
    final mine = rows.first;
    final others = {
      for (final u in state.units)
        if (u.ownerID != me) u.ownerID,
      for (final b in state.buildings)
        if (b.ownerID != me) b.ownerID,
    };
    final colors = OwnerColors.of(others);
    final hidden = rows.any((r) => !r.seen);
    return Container(
      key: const ValueKey('eraComparison'),
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 10),
      decoration: embedded ? null : HudStyle.box(color: const Color(0xFA131A24), radius: 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.account_balance, color: HudStyle.gold, size: 22),
          const SizedBox(width: 10),
          Expanded(
              child: Text(context.t('eraChip:erasCompared'),
                  style: TextStyle(color: HudStyle.text, fontSize: 18, fontWeight: FontWeight.w700))),
          IconButton(
            key: const ValueKey('eraHelpButton'),
            tooltip: context.t('eraChip:helpTip'),
            icon: const Icon(Icons.help_outline),
            onPressed: onHelp ?? () => EraHelp.show(context, capped: ResearchRules.eraCapped(state)),
          ),
          if (!embedded)
            IconButton(
              key: const ValueKey('eraCompareClose'),
              tooltip: context.t('common:close'),
              icon: const Icon(Icons.close),
              onPressed: onClose,
            ),
        ]),
        Flexible(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (state.researchOf(me).giftsPending > 0 && onGift != null) _giftRow(context, state.researchOf(me).giftsPending),
              if (onMastery != null) _masteryRow(context, state.researchOf(me)),
              for (final r in rows)
                _row(context, r, mine, colors.of(r.id, own: r.id == me), isMe: r.id == me),
              if (hidden)
                Padding(
                  padding: const EdgeInsets.only(top: 6, right: 6),
                  child: Text(context.t('eraChip:hiddenHint'),
                      style: TextStyle(color: HudStyle.muted, fontSize: 12)),
                ),
            ]),
          ),
        ),
      ]),
    );
  }

  /// Military mastery: a row of its own at the top, with how many levels can be had free.
  Widget _masteryRow(BuildContext context, PlayerResearch r) => Padding(
        padding: const EdgeInsets.only(top: 6, right: 6),
        child: OutlinedButton(
          key: const ValueKey('eraOpenMastery'),
          onPressed: onMastery,
          style: OutlinedButton.styleFrom(
            foregroundColor: HudStyle.text,
            side: const BorderSide(color: HudStyle.rim),
            minimumSize: const Size(0, 52),
            visualDensity: VisualDensity.standard,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Row(children: [
            const Icon(Icons.shield, size: 22, color: HudStyle.gold),
            const SizedBox(width: 10),
            Expanded(child: Text(context.t('eraChip:militaryMastery'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
            if (r.giftsPending > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: HudStyle.gold, borderRadius: BorderRadius.circular(12)),
                child: Text(context.t('eraChip:freeCount', args: {'count': r.giftsPending}), style: const TextStyle(color: Color(0xFF241A08), fontSize: 13, fontWeight: FontWeight.w800)),
              ),
            const Icon(Icons.chevron_right),
          ]),
        ),
      );

  Widget _giftRow(BuildContext context, int n) => Container(
        key: const ValueKey('eraGiftRow'),
        margin: const EdgeInsets.only(top: 6, right: 6),
        padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
        decoration: BoxDecoration(
          color: const Color(0x1AE3C27E),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: HudStyle.gold.withValues(alpha: 0.8)),
        ),
        child: Row(children: [
          const Icon(Icons.card_giftcard, color: HudStyle.gold, size: 22),
          const SizedBox(width: 10),
          Expanded(
              child: Text(context.t('eraChip:giftOpen', args: {'count': n}),
                  style: const TextStyle(color: HudStyle.gold, fontSize: 14, fontWeight: FontWeight.w800))),
          FilledButton(
            key: const ValueKey('eraGiftChoose'),
            style: FilledButton.styleFrom(
                backgroundColor: HudStyle.gold,
                foregroundColor: const Color(0xFF241A08),
                minimumSize: const Size(0, HudStyle.touch),
                shape: const StadiumBorder()),
            onPressed: onGift,
            child: Text(context.t('eraChip:choose'), style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ]),
      );

  Widget _row(BuildContext context, EraStanding r, EraStanding mine, Color dot, {required bool isMe}) {
    final cmp = EraView.against(mine, r);
    final name = isMe ? context.t('eraChip:you') : r.name;
    final next = r.next == null ? null : EraRules.romanOf(r.next!);
    final diff = r.techs == null || mine.techs == null ? 0 : r.techs! - mine.techs!;
    final String detail;
    if (!r.seen) {
      detail = context.t('eraChip:notSeen');
    } else {
      final techCount = r.techs ?? 0;
      final diffText = !isMe && diff != 0 ? ' (${diff > 0 ? '+' : '−'}${diff.abs()})' : '';
      final techs = context.t('eraChip:techs', count: techCount, args: {'count': techCount}) + diffText;
      detail = next == null
          // (in a mission set in its time there is no next era, and this is not the last one either)
          ? ResearchRules.eraCapped(state) ? techs : context.t('eraChip:techsLastEra', args: {'techs': techs})
          : context.t('eraChip:techsToNext', args: {'techs': techs, 'percent': '${r.percent}', 'next': next});
    }
    final (IconData, Color, String)? trend = switch (cmp) {
      null => null,
      0 => (Icons.drag_handle, HudStyle.muted, context.t('eraChip:levelWithYou')),
      > 0 => (Icons.arrow_upward, HudStyle.bad, context.t('eraChip:aheadOfYou')),
      _ => (Icons.arrow_downward, HudStyle.good, context.t('eraChip:behindYou')),
    };
    return Container(
      key: ValueKey('eraRow-${r.id}'),
      constraints: const BoxConstraints(minHeight: 54),
      margin: const EdgeInsets.only(top: 6, right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isMe ? HudStyle.gold.withValues(alpha: 0.8) : HudStyle.rim),
      ),
      child: Row(children: [
        Container(width: 11, height: 11, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        SizedBox(
            width: 64,
            child: Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: HudStyle.text, fontSize: 14, fontWeight: isMe ? FontWeight.w800 : FontWeight.w600))),
        if (r.seen) EraBadge(EraRules.romanOf(r.era!), size: 28, filled: isMe) else const Icon(Icons.visibility_off, size: 22, color: HudStyle.muted),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (r.seen)
              Text(eraNameIn(context, r.era!), style: const TextStyle(color: HudStyle.text, fontSize: 13.5, fontWeight: FontWeight.w700)),
            Text(detail, style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ]),
        ),
        if (trend != null)
          Tooltip(message: trend.$3, child: Icon(trend.$1, size: 22, color: trend.$2, semanticLabel: trend.$3)),
      ]),
    );
  }
}

class ResearchRaceBadge extends StatelessWidget {
  const ResearchRaceBadge(this.state, {super.key});
  final GameState state;

  @override
  Widget build(BuildContext context) {
    final lines = <String>[];
    for (final e in ResearchRules.raceOf(state).entries) {
      final a = e.value.running;
      if (e.value.stage == 0 && a?.techId != ResearchRules.victoryTech) continue;
      final name = playerNameIn(state, e.key);
      final progress = a == null
          ? context.t(e.value.stage == 2 ? 'eraChip:agiTwo' : 'eraChip:agiOne')
          : context.t('eraChip:raceToVictory', count: a.turnsLeft, args: {'count': a.turnsLeft});
      lines.add('$name · $progress');
    }
    if (lines.isEmpty) return const SizedBox.shrink();
    final details = lines.join('\n');
    return Tooltip(message: details, child: Container(
      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .53),
      decoration: BoxDecoration(color: const Color(0xEB101D2A), borderRadius: BorderRadius.circular(10)),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Text('${context.t('eraChip:researchRace')}\n$details', maxLines: 4, overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: HudStyle.text, fontSize: 12)),
    ));
  }
}
