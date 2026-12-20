// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/autopilot/hub_settings.dart';
import '../../services/autopilot/mode_provider.dart';
import '../../utils/amounts.dart';
import 'hud_nav.dart';
import 'hud_style.dart';
import 'hud_window.dart';
import 'low_rate_spinner.dart';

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
      title: '${d?.title ?? 'Round'} · what was done',
      icon: Icons.assignment_outlined,
      child: Column(children: [
        Expanded(
          child: ListView(
            key: const ValueKey('roundDigest'),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            children: [
              if (d == null)
                const Text('Nothing is waiting for you.', style: TextStyle(color: HudStyle.muted))
              else ...[
                if (d.rounds > 1)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('The ${d.rounds} rounds that ran on their own, added up.',
                        key: const ValueKey('digestSummed'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                  ),
                if (lines.isEmpty)
                  const HudCard(
                    child: Text('The computer player did nothing this round.',
                        style: TextStyle(color: HudStyle.text)),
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
                      const Text('Resources', style: TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 13)),
                      const SizedBox(height: 2),
                      Wrap(spacing: 12, children: [
                        for (final e in d.resources.entries)
                          Text('${e.value > 0 ? '+' : '−'}${shortAmount(e.value.abs())} ${e.key.name}',
                              style: TextStyle(color: e.value > 0 ? HudStyle.good : HudStyle.bad, fontSize: 13.5)),
                      ]),
                    ]),
                  ),
                if (d.threats.isNotEmpty)
                  HudCard(
                    key: const ValueKey('digestThreats'),
                    accent: HudStyle.bad,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Threats', style: TextStyle(color: HudStyle.bad, fontWeight: FontWeight.w800, fontSize: 13)),
                      const SizedBox(height: 2),
                      for (final e in d.threats.entries)
                        Text('${e.value} ${e.value == 1 ? 'fighter' : 'fighters'} of ${e.key} near your cities',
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
              label: 'Take over',
              selected: false,
              onTap: () {
                runner.takeOver(ControlMode.manual);
                leave();
              },
            ),
            if (runner.history.isNotEmpty)
              HudPill(
                key: const ValueKey('digestHistory'),
                label: 'History',
                selected: false,
                onTap: () => RoundHistorySheet.show(context),
              ),
            HudPill(
              key: const ValueKey('digestRun'),
              label: 'Run ${runner.settings().full.askEvery} rounds',
              selected: false,
              onTap: () {
                runner.confirm(runRounds: runner.settings().full.askEvery);
                leave();
              },
            ),
            HudPill(
              key: const ValueKey('digestConfirm'),
              label: 'Confirm & end round',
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
      title: 'Rounds played for you',
      icon: Icons.history,
      child: ListView(
        key: const ValueKey('roundHistory'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        children: [
          if (all.isEmpty)
            const Text('Nothing yet. The computer player has not played a round for you.', style: TextStyle(color: HudStyle.muted)),
          for (final d in all)
            HudCard(
              key: ValueKey('history-${d.round}'),
              accent: HudStyle.rim,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.title, style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
                const SizedBox(height: 4),
                if (d.lines().isEmpty)
                  const Text('Nothing happened.', style: TextStyle(color: HudStyle.muted, fontSize: 13))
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
                      'Threats: ${d.threats.entries.map((e) => '${e.value} of ${e.key}').join(', ')}',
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
          const SizedBox(width: 14, height: 14, child: LowRateSpinner(strokeWidth: 2, color: HudStyle.gold)),
          const SizedBox(width: 10),
          Text('Playing for you · $left more ${left == 1 ? 'round' : 'rounds'}',
              style: const TextStyle(color: HudStyle.text, fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(width: 6),
          TextButton(
            key: const ValueKey('autoplayPause'),
            onPressed: runner.stopAfterRound,
            style: TextButton.styleFrom(minimumSize: const Size(0, HudStyle.touch), foregroundColor: HudStyle.gold),
            child: const Text('Pause'),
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
        title: Text('Round $round: back to you'),
        content: const Text('The computer player has handed your side back. You play by hand again. '
            'You can hand over again or choose single areas in the Autopilot window.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
      );
}
