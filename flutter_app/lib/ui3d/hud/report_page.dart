// The page "Report a problem", in "About" and in the More window: what goes with a report, and two ways to send it.
// Nothing is sent by the game itself.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_texts.dart';
import '../../services/app_info.dart';
import '../../services/problem_report.dart';
import '../../ui_scene/map_style.dart';
import 'hud_style.dart';
import 'scroll_hint.dart';
import 'version_line.dart';

class ReportProblemPage extends ConsumerStatefulWidget {
  /// The round of the running game; null without one.
  final int? round;

  /// The mission being played; null for a free game.
  final String? mission;

  const ReportProblemPage({super.key, this.round, this.mission});

  @override
  ConsumerState<ReportProblemPage> createState() => _ReportProblemPageState();
}

class _ReportProblemPageState extends ConsumerState<ReportProblemPage> {
  /// What the last button did, said under the buttons (a snack bar would be behind the window).
  String? _status;

  /// What goes with a report, one line each. Nothing about the player.
  String _details(BuildContext context) {
    final media = MediaQuery.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final scale = (media.textScaler.scale(14) / 14).toStringAsFixed(1);
    return [
      versionLine(context),
      context.t('report:platform', args: {'platform': platformName()}),
      context.t('report:screen', args: {
        'size': '${media.size.width.round()}×${media.size.height.round()}',
        'scale': language == 'de' ? scale.replaceAll('.', ',') : scale,
      }),
      context.t('report:language', args: {'lang': language}),
      context.t('report:map', args: {'style': ref.watch(mapStyleProvider).label}),
      if (widget.round case final round?) context.t('report:round', args: {'round': round}),
      if (widget.mission case final mission?) context.t('report:mission', args: {'id': mission}),
    ].join('\n');
  }

  Future<void> _write(String details) async {
    final build = buildNumber;
    final opened = await openMail(problemMail(
      subject: build == null ? context.t('report:subjectNoBuild') : context.t('report:subject', args: {'build': build}),
      body: '${context.t('report:what')}\n\n\n\n$details',
    ));
    if (!mounted) return;
    setState(() => _status = opened ? null : context.t('report:noMailApp', args: {'address': supportAddress}));
  }

  Future<void> _copy(String details) async {
    await Clipboard.setData(
        ClipboardData(text: '${context.t('report:to', args: {'address': supportAddress})}\n\n$details'));
    if (!mounted) return;
    setState(() => _status = context.t('report:copied'));
  }

  @override
  Widget build(BuildContext context) {
    final details = _details(context);
    const text = TextStyle(color: HudStyle.text, fontSize: 14, height: 1.4);
    return ScrollHint(
      key: const ValueKey('reportPage'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(context.t('report:intro'), style: text),
        const SizedBox(height: 8),
        SelectableText(context.t('report:to', args: {'address': supportAddress}),
            style: const TextStyle(color: HudStyle.muted, fontSize: 14)),
        const SizedBox(height: 8),
        // The buttons and what they did come before the details: a low window shows them without scrolling.
        Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: [
          TextButton(
            key: const ValueKey('reportCopy'),
            style: TextButton.styleFrom(minimumSize: const Size(88, HudStyle.touch)),
            onPressed: () => _copy(details),
            child: Text(context.t('report:copy')),
          ),
          FilledButton(
            key: const ValueKey('reportWrite'),
            style: FilledButton.styleFrom(minimumSize: const Size(88, HudStyle.touch)),
            onPressed: () => _write(details),
            child: Text(context.t('report:write')),
          ),
        ]),
        if (_status case final status?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(liveRegion: true, child: Text(status, key: const ValueKey('reportStatus'), style: text)),
          ),
        const SizedBox(height: 12),
        Text(context.t('report:details'), style: text),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: const Color(0x0DFFFFFF), borderRadius: BorderRadius.circular(HudStyle.radius)),
          child: SelectableText(details, key: const ValueKey('reportDetails'), style: text),
        ),
      ]),
    );
  }
}
