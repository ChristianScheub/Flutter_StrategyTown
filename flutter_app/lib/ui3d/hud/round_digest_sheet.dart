// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/autopilot/hub_settings.dart';
import '../../services/autopilot/mode_provider.dart';
import '../../utils/amounts.dart';
import 'hud_style.dart';
import 'hud_window.dart';

/// What the computer player did for the player this round (only what happened),
/// and the way on: confirm and end the round, let several rounds run, or take over.
class RoundDigestSheet extends ConsumerWidget {
  const RoundDigestSheet({super.key});

  static Future<void> show(BuildContext context) => HudWindow.show(context, const RoundDigestSheet());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runner = ref.watch(modeRunnerProvider);
    final d = runner.pending;
    final lines = d?.lines() ?? const <(String, String)>[];
    void leave() => Navigator.of(context).maybePop();
    return HudWindow(
      title: 'Round ${d?.round ?? ''} · what was done',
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
            HudPill(
              key: const ValueKey('digestRun5'),
              label: 'Run 5 rounds',
              selected: false,
              onTap: () {
                runner.confirm(runRounds: 5);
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
