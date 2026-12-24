// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_texts.dart';
import '../../services/autopilot/hub_settings.dart';
import '../../services/autopilot/mode_provider.dart';
import '../../utils/amounts.dart';
import 'hud_nav.dart';
import 'hud_style.dart';
import 'hud_window.dart';
import 'low_rate_spinner.dart';
import '../../l10n/engine_texts.dart';

/// What the computer player did for the player this round (only what happened),
/// and the way on: confirm and end the round, let several rounds run, or take over.
class RoundDigestSheet extends ConsumerWidget {
  const RoundDigestSheet({super.key});

  static Future<void> show(BuildContext context) => HudWindow.show(context, const RoundDigestSheet(), door: HudDoor.more);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runner = ref.watch(modeRunnerProvider);
    final d = runner.pending;
    final lines = d?.lines() ?? const <(String, String)>[];
    void leave() => Navigator.of(context).maybePop();
    return HudWindow(
      title: context.t('roundDigest:title', args: {'title': d?.title ?? context.t('roundDigest:roundFallback')}),
      icon: Icons.assignment_outlined,
      child: Column(children: [
        Expanded(
          child: ListView(
            key: const ValueKey('roundDigest'),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            children: [
              if (d == null)
                Text(context.t('roundDigest:nothingWaiting'), style: const TextStyle(color: HudStyle.muted))
              else ...[
                if (d.rounds > 1)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(context.t('roundDigest:summed', args: {'rounds': d.rounds}),
                        key: const ValueKey('digestSummed'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                  ),
                if (lines.isEmpty)
                  HudCard(
                    child: Text(context.t('roundDigest:didNothing'),
                        style: const TextStyle(color: HudStyle.text)),
                  ),
                for (final (area, what) in lines)
                  HudCard(
                    accent: HudStyle.good,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(area, style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 13)),
                      const SizedBox(height: 2),
                      Text(what, style: const TextStyle(color: HudStyle.text, fontSize: 14)),
                    ]),
                  ),
                if (d.resources.isNotEmpty)
                  HudCard(
                    accent: HudStyle.rim,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(context.t('roundDigest:resources'),
                          style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 13)),
                      const SizedBox(height: 2),
                      Wrap(spacing: 12, children: [
                        for (final e in d.resources.entries)
                          Text('${e.value > 0 ? '+' : '−'}${shortAmount(e.value.abs())} ${e.key.wordIn(context)}',
                              style: TextStyle(color: e.value > 0 ? HudStyle.good : HudStyle.bad, fontSize: 13.5)),
                      ]),
                    ]),
                  ),
                if (d.threats.isNotEmpty)
                  HudCard(
                    key: const ValueKey('digestThreats'),
                    accent: HudStyle.bad,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(context.t('roundDigest:threats'),
                          style: const TextStyle(color: HudStyle.bad, fontWeight: FontWeight.w800, fontSize: 13)),
                      const SizedBox(height: 2),
                      for (final e in d.threats.entries)
                        Text(context.t('roundDigest:fightersNear', count: e.value, args: {'owner': e.key}),
                            style: const TextStyle(color: HudStyle.text, fontSize: 13.5)),
                    ]),
                  ),
              ],
            ],
          ),
        ),
        const Divider(height: 1, color: HudStyle.rim),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          child: Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: [
            HudPill(
              key: const ValueKey('digestTakeOver'),
              label: context.t('roundDigest:takeOver'),
              selected: false,
              onTap: () {
                runner.takeOver(ControlMode.manual);
                leave();
              },
            ),
            if (runner.history.isNotEmpty)
              HudPill(
                key: const ValueKey('digestHistory'),
                label: context.t('roundDigest:history'),
                selected: false,
                onTap: () => RoundHistorySheet.show(context),
              ),
            HudPill(
              key: const ValueKey('digestRun'),
              label: context.t('roundDigest:runRounds', count: runner.settings().full.askEvery),
              selected: false,
              onTap: () {
                runner.confirm(runRounds: runner.settings().full.askEvery);
                leave();
              },
            ),
            HudPill(
              key: const ValueKey('digestConfirm'),
              label: context.t('roundDigest:confirmEnd'),
              selected: true,
              onTap: () {
                runner.confirm();
                leave();
              },
            ),
          ]),
        ),
      ]),
    );
  }
}

/// The digests of the last rounds the computer player played (newest first),
/// to look back at what happened in round 9.
class RoundHistorySheet extends ConsumerWidget {
  const RoundHistorySheet({super.key});

  static Future<void> show(BuildContext context) => HudWindow.show(context, const RoundHistorySheet(), door: HudDoor.more);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runner = ref.watch(modeRunnerProvider);
    final all = runner.history.reversed.toList();
    return HudWindow(
      title: context.t('roundDigest:historyTitle'),
      icon: Icons.history,
      child: ListView(
        key: const ValueKey('roundHistory'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        children: [
          if (all.isEmpty)
            Text(context.t('roundDigest:historyEmpty'), style: const TextStyle(color: HudStyle.muted)),
          for (final d in all)
            HudCard(
              key: ValueKey('history-${d.round}'),
              accent: HudStyle.rim,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.title, style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
                const SizedBox(height: 4),
                if (d.lines().isEmpty)
                  Text(context.t('roundDigest:nothingHappened'), style: const TextStyle(color: HudStyle.muted, fontSize: 13))
                else
                  for (final (area, what) in d.lines())
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text.rich(TextSpan(children: [
                        TextSpan(text: '$area: ', style: const TextStyle(color: HudStyle.muted)),
                        TextSpan(text: what, style: const TextStyle(color: HudStyle.text)),
                      ]), style: const TextStyle(fontSize: 13.5)),
                    ),
                if (d.threats.isNotEmpty)
                  Text(
                      context.t('roundDigest:threatsList',
                          args: {
                          'list': d.threats.entries.map((e) => context.t('roundDigest:threatOf', args: {'number': e.value, 'name': e.key})).join(', ')
                        }),
                      style: const TextStyle(color: HudStyle.bad, fontSize: 13)),
              ]),
            ),
        ],
      ),
    );
  }
}

/// A calm strip while rounds run on their own: where it is, and a pause.
class AutoplayStrip extends ConsumerWidget {
  const AutoplayStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runner = ref.watch(modeRunnerProvider);
    if (!runner.running) return const SizedBox.shrink();
    final left = runner.skipLeft;
    return Material(
      color: Colors.transparent,
      child: Container(
        key: const ValueKey('autoplayStrip'),
        padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
        decoration: HudStyle.box(radius: 22),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(width: 14, height: 14, child: LowRateSpinner(color: HudStyle.gold)),
          const SizedBox(width: 10),
          Text(context.t('roundDigest:playingFor', count: left),
              style: const TextStyle(color: HudStyle.text, fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(width: 6),
          TextButton(
            key: const ValueKey('autoplayPause'),
            onPressed: runner.stopAfterRound,
            style: TextButton.styleFrom(minimumSize: const Size(0, HudStyle.touch), foregroundColor: HudStyle.gold),
            child: Text(context.t('roundDigest:pause')),
          ),
        ]),
      ),
    );
  }
}

/// "Round N reached: back to you": shown once the hand-back round of the full
/// mode has come and the player plays by hand again.
class HandBackDialog extends StatelessWidget {
  final int round;
  const HandBackDialog({super.key, required this.round});

  static Future<void> show(BuildContext context, int round) => showDialog<void>(
        context: context,
        builder: (_) => HudStyle.themed(context, HandBackDialog(round: round)),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        key: const ValueKey('handBackDialog'),
        title: Text(context.t('roundDigest:handBackTitle', args: {'round': round})),
        content: Text(context.t('roundDigest:handBackBody')),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('roundDigest:ok')))],
      );
}
