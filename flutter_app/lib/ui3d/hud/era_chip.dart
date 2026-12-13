// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../render/scene_painter.dart' show OwnerColors;
import 'era_help.dart';
import 'era_view.dart';
import 'hud_style.dart';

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
    final techName = first == null ? null : (TechTree.standard.byId(first.techId)?.name ?? first.techId);
    final extra = active.length > 1 ? ' +${active.length - 1}' : '';
    final line1 = idle ? (compact ? 'Research' : 'Choose research') : '$techName$extra';
    final line2 = idle ? EraRules.nameOf(era) : '${first!.turnsLeft} R left';
    final progress = idle ? null : progressOf(state, me, first!);
    final label = idle
        ? 'Era $roman ${EraRules.nameOf(era)}. Nothing is researched. Opens the research tree.'
        : 'Era $roman ${EraRules.nameOf(era)}. Researching $techName, ${first!.turnsLeft} rounds left. Opens the research tree.';

    final main = Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: HudStyle.withKey(context, 'Research (R = rounds)', 'R'),
        child: InkWell(
          key: const ValueKey('researchButton'),
          borderRadius: BorderRadius.circular(24),
          onTap: onResearch,
          onLongPress: onCompare,
          child: Padding(
            padding: EdgeInsets.fromLTRB(compact ? 6 : 7, 0, 6, 0),
            child: Stack(alignment: Alignment.bottomCenter, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                EraBadge(roman, size: compact ? 28 : 30, key: ValueKey('eraBadge-$roman')),
                SizedBox(width: compact ? 6 : 8),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: compact ? 58 : 150),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(line1,
                        key: const ValueKey('eraChipTitle'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: compact ? 12.5 : 13, height: 1.15)),
                    Text(line2,
                        key: const ValueKey('eraChipSub'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: HudStyle.muted, fontSize: compact ? 11.5 : 12, height: 1.15)),
                  ]),
                ),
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
        ),
      ),
    );

    return Material(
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
              message: 'Compare eras with the rivals',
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
  }
}

/// The comparison of eras (popover under the chip): the player and every
/// rival the player may see, with era, technologies and the way to the next
/// era. A rival that is not seen shows nothing but its name: the screens do
/// not tell more than the game lets the player know ([EraRules.visibleRivals]).
class EraComparison extends StatelessWidget {
  final GameState state;
  final VoidCallback onClose;

  /// Brings the first hint back (null: only the word list opens).
  final VoidCallback? onHelp;

  const EraComparison({super.key, required this.state, required this.onClose, this.onHelp});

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
      decoration: HudStyle.box(color: const Color(0xFA131A24), radius: 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.account_balance, color: HudStyle.gold, size: 22),
          const SizedBox(width: 10),
          const Expanded(
              child: Text('Eras compared',
                  style: TextStyle(color: HudStyle.text, fontSize: 18, fontWeight: FontWeight.w700))),
          IconButton(
            key: const ValueKey('eraHelpButton'),
            tooltip: 'What the words mean',
            icon: const Icon(Icons.help_outline),
            onPressed: onHelp ?? () => EraHelp.show(context),
          ),
          IconButton(
            key: const ValueKey('eraCompareClose'),
            tooltip: 'Close',
            icon: const Icon(Icons.close),
            onPressed: onClose,
          ),
        ]),
        Flexible(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final r in rows)
                _row(r, mine, colors.of(r.id, own: r.id == me), isMe: r.id == me),
              if (hidden)
                const Padding(
                  padding: EdgeInsets.only(top: 6, right: 6),
                  child: Text('You only see the research of rivals you can see or share research with.',
                      style: TextStyle(color: HudStyle.muted, fontSize: 12)),
                ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _row(EraStanding r, EraStanding mine, Color dot, {required bool isMe}) {
    final cmp = EraView.against(mine, r);
    final name = isMe ? 'You' : r.name;
    final next = r.next == null ? null : EraRules.romanOf(r.next!);
    final diff = r.techs == null || mine.techs == null ? 0 : r.techs! - mine.techs!;
    final String detail;
    if (!r.seen) {
      detail = 'Not seen: no information';
    } else {
      final techs = '${r.techs} technologies${!isMe && diff != 0 ? ' (${diff > 0 ? '+' : '−'}${diff.abs()})' : ''}';
      detail = next == null ? '$techs · last era' : '$techs · ${r.percent} % of 60 % to $next';
    }
    final (IconData, Color, String)? trend = switch (cmp) {
      null => null,
      0 => (Icons.drag_handle, HudStyle.muted, 'Level with you'),
      > 0 => (Icons.arrow_upward, HudStyle.bad, 'Ahead of you'),
      _ => (Icons.arrow_downward, HudStyle.good, 'Behind you'),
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
              Text(EraRules.nameOf(r.era!), style: const TextStyle(color: HudStyle.text, fontSize: 13.5, fontWeight: FontWeight.w700)),
            Text(detail, style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ]),
        ),
        if (trend != null)
          Tooltip(message: trend.$3, child: Icon(trend.$1, size: 22, color: trend.$2, semanticLabel: trend.$3)),
      ]),
    );
  }
}
