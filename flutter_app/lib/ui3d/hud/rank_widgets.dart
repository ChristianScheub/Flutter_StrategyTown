// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import 'hud_style.dart';

/// The colour of a rank: grey for a recruit, bronze for a veteran, gold for
/// an elite (the sign is never the only cue: the word and the number of
/// chevrons say it too).
Color rankColor(UnitRank r) => switch (r) {
      UnitRank.recruit => const Color(0xFF9AA3AF),
      UnitRank.veteran => const Color(0xFFD08A4E),
      UnitRank.elite => HudStyle.gold,
    };

/// The name of a rank in the language of the player.
String rankLabel(BuildContext context, UnitRank r) => switch (r) {
      UnitRank.recruit => context.t('rank:recruit'),
      UnitRank.veteran => context.t('rank:veteran'),
      UnitRank.elite => context.t('rank:elite'),
    };

/// The sign of a rank: one chevron for a veteran, two in a ring for an elite.
/// A recruit has no sign on the map; with [showRecruit] it is a hollow dot
/// (in lists, so that the row reads the same for every rank).
class RankMark extends StatelessWidget {
  final UnitRank rank;
  final double size;
  final bool showRecruit;

  const RankMark(this.rank, {super.key, this.size = 18, this.showRecruit = false});

  @override
  Widget build(BuildContext context) => Semantics(
        label: rankLabel(context, rank),
        child: SizedBox.square(dimension: size, child: CustomPaint(painter: RankPainter(rank, showRecruit))),
      );
}

class RankPainter extends CustomPainter {
  final UnitRank rank;
  final bool showRecruit;
  const RankPainter(this.rank, this.showRecruit);

  /// Paints the sign into [size] (also used by the map for troop badges).
  static void paintSign(Canvas canvas, Size size, UnitRank rank, {bool showRecruit = false}) {
    final color = rankColor(rank);
    final c = size.center(Offset.zero);
    final w = size.width;
    if (rank == UnitRank.recruit) {
      if (showRecruit) {
        canvas.drawCircle(
            c,
            w * 0.22,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = w * 0.1
              ..color = color);
      }
      return;
    }
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w * 0.13
      ..color = color;
    if (rank == UnitRank.elite) {
      canvas.drawCircle(c, w * 0.48, Paint()..style = PaintingStyle.stroke..strokeWidth = w * 0.07..color = color);
    }
    final chevrons = rank == UnitRank.elite ? 2 : 1;
    final gap = w * 0.2;
    final top = c.dy - (chevrons - 1) * gap / 2 - w * 0.08;
    for (var i = 0; i < chevrons; i++) {
      final y = top + i * gap;
      canvas.drawPath(
          Path()
            ..moveTo(c.dx - w * 0.22, y + w * 0.1)
            ..lineTo(c.dx, y - w * 0.06)
            ..lineTo(c.dx + w * 0.22, y + w * 0.1),
          stroke);
    }
  }

  @override
  void paint(Canvas canvas, Size size) => paintSign(canvas, size, rank, showRecruit: showRecruit);

  @override
  bool shouldRepaint(covariant RankPainter old) => old.rank != rank || old.showRecruit != showRecruit;
}

/// The experience of a unit as a bar to the Elite threshold with the marks of
/// the Veteran and Elite thresholds.
class XpBar extends StatelessWidget {
  final int xp;
  const XpBar(this.xp, {super.key});

  @override
  Widget build(BuildContext context) {
    final rank = VeteranRules.rankFor(xp);
    const full = VeteranRules.eliteXp;
    final next = switch (rank) {
      UnitRank.recruit => context.t('rank:veteranAt', args: {'xp': VeteranRules.veteranXp}),
      UnitRank.veteran => context.t('rank:eliteAt', args: {'xp': VeteranRules.eliteXp}),
      UnitRank.elite => context.t('rank:highest'),
    };
    return Column(key: const ValueKey('xpBar'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        RankMark(rank, size: 20, showRecruit: true),
        const SizedBox(width: 6),
        Text(rankLabel(context, rank), style: TextStyle(color: rankColor(rank), fontSize: 13, fontWeight: FontWeight.w800)),
        const SizedBox(width: 4),
        Expanded(child: Text(context.t('rank:xp', args: {'xp': xp, 'next': next}), textAlign: TextAlign.end,
            style: const TextStyle(color: HudStyle.muted, fontSize: 12))),
      ]),
      const SizedBox(height: 4),
      SizedBox(
        height: 12,
        child: LayoutBuilder(builder: (context, box) {
          double at(int v) => box.maxWidth * (v / full).clamp(0.0, 1.0);
          return Stack(clipBehavior: Clip.none, alignment: Alignment.centerLeft, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                height: 6,
                width: double.infinity,
                child: LinearProgressIndicator(
                    value: (xp / full).clamp(0.0, 1.0), backgroundColor: const Color(0x33FFFFFF), color: rankColor(rank)),
              ),
            ),
            for (final m in [VeteranRules.veteranXp, VeteranRules.eliteXp])
              Positioned(left: at(m) - 1, top: 0, bottom: 0, child: Container(width: 2, color: HudStyle.text)),
          ]);
        }),
      ),
    ]);
  }
}

/// How the units of a troop or an army stand on the ranks: a bar in three
/// parts and a legend with the words (and the average attack bonus).
class RankSummary extends StatelessWidget {
  final RankCounts counts;
  final String? title;
  const RankSummary({super.key, required this.counts, this.title});

  /// The average attack bonus from ranks, in percent (rounded).
  double get averageAttack =>
      counts.total == 0
          ? 0
          : (counts.veterans * VeteranRules.veteranAttack + counts.elites * VeteranRules.eliteAttack) * 100 / counts.total;

  @override
  Widget build(BuildContext context) {
    if (counts.total == 0) return const SizedBox.shrink();
    Widget legend(UnitRank r, String word) => Row(mainAxisSize: MainAxisSize.min, children: [
          RankMark(r, size: 18, showRecruit: true),
          const SizedBox(width: 4),
          Text('${counts.of(r)} $word',
              style: TextStyle(color: HudStyle.text, fontSize: 13, fontWeight: counts.of(r) > 0 ? FontWeight.w700 : FontWeight.w400)),
        ]);
    final avg = averageAttack;
    return Container(
      key: const ValueKey('rankSummary'),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: const Color(0x0DFFFFFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: HudStyle.rim),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text(title ?? context.t('rank:ranks'), style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
          const Spacer(),
          if (avg > 0)
            Text(context.t('rank:averageAttack', args: {'value': avg.toStringAsFixed(1)}),
                style: const TextStyle(color: HudStyle.good, fontSize: 13, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 8,
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final r in UnitRank.values)
                if (counts.of(r) > 0) Expanded(flex: counts.of(r), child: ColoredBox(color: rankColor(r))),
            ]),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(spacing: 12, runSpacing: 4, children: [
          legend(UnitRank.recruit, context.t('rank:recruit', count: counts.recruits)),
          legend(UnitRank.veteran, context.t('rank:veteran', count: counts.veterans)),
          legend(UnitRank.elite, context.t('rank:elite')),
        ]),
        const SizedBox(height: 2),
        Text(context.t('rank:noSign'),
            style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
      ]),
    );
  }
}
