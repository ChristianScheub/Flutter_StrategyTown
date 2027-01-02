// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../ui3d/hud/hud_style.dart';
import 'playstyles.dart';

/// The choice for one rival: how well it plays (the level) and how it plays (the
/// playstyle), in one sheet. A dialog on a wide screen, a bottom sheet on a phone.
typedef RivalChoice = ({String level, String? style});

Future<RivalChoice?> showRivalSheet(BuildContext context, {required int number, required String level, required String? style}) {
  final wide = MediaQuery.of(context).size.width >= 900;
  final sheet = RivalSheet(number: number, level: level, style: style, wide: wide);
  // This sheet covers a busy screen: fully opaque, unlike the other HUD panels.
  final background = HudStyle.panelSolid.withValues(alpha: 1);
  if (wide) {
    return showDialog<RivalChoice>(
      context: context,
      builder: (_) => Theme(
        data: HudStyle.theme(Theme.of(context)),
        child: Dialog(
          backgroundColor: background,
          insetPadding: const EdgeInsets.all(24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(HudStyle.radius), side: const BorderSide(color: HudStyle.rim)),
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1180, maxHeight: 700), child: sheet),
        ),
      ),
    );
  }
  return showModalBottomSheet<RivalChoice>(
    context: context,
    isScrollControlled: true,
    backgroundColor: background,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)), side: BorderSide(color: HudStyle.rim)),
    builder: (_) => Theme(
      data: HudStyle.theme(Theme.of(context)),
      child: FractionallySizedBox(heightFactor: .86, child: sheet),
    ),
  );
}

class RivalSheet extends StatefulWidget {
  final int number;
  final String level;
  final String? style;
  final bool wide;
  const RivalSheet({super.key, required this.number, required this.level, required this.style, required this.wide});

  @override
  State<RivalSheet> createState() => _RivalSheetState();
}

class _RivalSheetState extends State<RivalSheet> {
  late String _level = widget.level;
  late String? _style = widget.style;
  int _tab = 0;

  bool get _allows => (AiDifficulty.byName(_level)?.allowsPlaystyle) ?? false;

  void _pickLevel(String name) => setState(() {
        _level = name;
        if (!(AiDifficulty.byName(name)?.allowsPlaystyle ?? false)) _style = null;
      });

  Widget _levels() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Label(context.t('rivalSheet:difficulty')),
          for (final info in LevelInfo.available)
            LevelRow(info: info, selected: info.level.name == _level, onTap: () => _pickLevel(info.level.name)),
          const SizedBox(height: 6),
          Text(
            context.t('rivalSheet:challengeNote', args: {'level': AiDifficulty.mediumEnhanced.nameIn(context)}),
            style: const TextStyle(fontSize: 13, color: HudStyle.muted),
          ),
        ],
      );

  Widget _styles() {
    final info = LevelInfo.of(_level);
    if (!_allows) {
      final why = info.different
          ? context.t('rivalSheet:adaptiveOwnStyle')
          : context.t('rivalSheet:levelOwnStyle', args: {'level': info.level.nameIn(context)});
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Label(context.t('rivalSheet:playstyle')),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(10), border: Border.all(color: HudStyle.rim)),
          child: Text(context.t('rivalSheet:playstyleLocked', args: {'why': why}),
              key: const ValueKey('playstyle-locked'), style: const TextStyle(fontSize: 14, color: HudStyle.text)),
        ),
        const SizedBox(height: 12),
        Text(PlayStyle.all.map((s) => s.nameIn(context)).join(' · '), style: const TextStyle(fontSize: 13, color: HudStyle.muted)),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Label(context.t('rivalSheet:playstyle')),
      Wrap(spacing: 10, runSpacing: 10, children: [
        for (final s in PlayStyle.all)
          StyleCard(style: s, selected: s.doctrine == _style, onTap: () => setState(() => _style = s.doctrine)),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final styleLabel = _allows
        ? PlayStyle.of(_style).nameIn(context)
        : context.t(LevelInfo.of(_level).different ? 'rivalSheet:adapts' : 'rivalSheet:standard');
    final levelLabel = AiDifficulty.byName(_level)?.nameIn(context) ?? _level;
    final head = Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 12, 6),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.t('setup:rivalNumber', args: {'number': widget.number}), style: const TextStyle(fontSize: 22, color: HudStyle.text)),
            Text(context.t('rivalSheet:summary', args: {'level': levelLabel, 'style': styleLabel}),
                style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
          ]),
        ),
        IconButton(tooltip: context.t('common:close'), onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
      ]),
    );
    final body = widget.wide
        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 470, child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 4, 10, 12), child: _levels())),
            Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(10, 4, 20, 12), child: _styles())),
          ])
        : Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                for (final (i, t) in [context.t('rivalSheet:difficulty'), context.t('rivalSheet:playstyle')].indexed)
                  Expanded(
                    child: InkWell(
                      key: ValueKey('tab-$i'),
                      onTap: () => setState(() => _tab = i),
                      child: Container(
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _tab == i ? const Color(0x33E3C27E) : const Color(0xFF1D2736),
                          border: Border.all(color: HudStyle.rim),
                        ),
                        child: Text(t, style: TextStyle(color: _tab == i ? HudStyle.gold : HudStyle.text)),
                      ),
                    ),
                  ),
              ]),
            ),
            Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 12), child: _tab == 0 ? _levels() : _styles())),
          ]);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      head,
      if (widget.wide) Flexible(child: body) else Expanded(child: body),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: HudStyle.rim))),
        child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          Expanded(
            flex: widget.wide ? 0 : 1,
            child: SizedBox(
              width: widget.wide ? 120 : null,
              height: 48,
              child: OutlinedButton(onPressed: () => Navigator.pop(context), child: Text(context.t('common:cancel'))),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: widget.wide ? 0 : 1,
            child: SizedBox(
              width: widget.wide ? 120 : null,
              height: 48,
              child: FilledButton(
                key: const ValueKey('rival-done'),
                onPressed: () => Navigator.pop<RivalChoice>(context, (level: _level, style: _style)),
                child: Text(context.t('common:done')),
              ),
            ),
          ),
        ]),
      ),
    ]);
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text.toUpperCase(), style: const TextStyle(fontSize: 13, color: HudStyle.muted, letterSpacing: .8)),
      );
}

/// The challenge as a row of bars that grow; the Adaptive AI shows dashed upper bars: it is
/// different, not harder.
class ChallengeMeter extends StatelessWidget {
  final LevelInfo info;
  final bool small;

  /// The colour of the filled bars.
  final Color color;
  const ChallengeMeter({super.key, required this.info, this.small = false, this.color = HudStyle.gold});

  @override
  Widget build(BuildContext context) {
    final w = small ? 5.0 : 7.0;
    return Semantics(
      label: context.t(info.different ? 'rivalSheet:challengeDifferent' : 'rivalSheet:challenge', args: {'number': info.challenge}),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 6; i++)
            Container(
              width: w,
              height: (small ? 6.0 : 7.0) + i * (small ? 1.5 : 2.0),
              margin: const EdgeInsets.only(right: 2),
              decoration: BoxDecoration(
                color: i < info.challenge ? color : (info.different ? Colors.transparent : const Color(0xFF2B3547)),
                border: info.different && i >= info.challenge ? Border.all(color: const Color(0xFF8A93A0)) : null,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
        ],
      ),
    );
  }
}

class LevelRow extends StatelessWidget {
  final LevelInfo info;
  final bool selected;
  final VoidCallback onTap;
  const LevelRow({super.key, required this.info, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        key: ValueKey('level-${info.level.name}'),
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: selected ? const Color(0x1FE3C27E) : null,
            border: Border.all(color: selected ? HudStyle.gold : Colors.transparent, width: selected ? 2 : 1),
          ),
          child: Row(children: [
            SizedBox(width: 56, child: ChallengeMeter(info: info)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(info.level.nameIn(context), style: const TextStyle(fontSize: 16, color: HudStyle.text)),
                  _Badge(context.t(info.bonusStart ? 'rivalSheet:bonusStart' : 'rivalSheet:noBonus'),
                      info.bonusStart ? HudStyle.gold : const Color(0xFFAEB6C1)),
                  if (info.different) _Badge(context.t('rivalSheet:differentPlaystyle'), HudStyle.own),
                ]),
                Text(info.blurbIn(context), style: const TextStyle(fontSize: 13, color: HudStyle.muted)),
              ]),
            ),
            if (selected) const Icon(Icons.check, color: HudStyle.gold),
          ]),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;
  const _Badge(this.text, this.color);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), border: Border.all(color: color.withValues(alpha: .6))),
        child: Text(text, style: TextStyle(fontSize: 12, color: color)),
      );
}

class StyleCard extends StatelessWidget {
  final PlayStyle style;
  final bool selected;
  final VoidCallback onTap;
  const StyleCard({super.key, required this.style, required this.selected, required this.onTap});

  Widget _bar(String label, int n) => Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Row(children: [
          SizedBox(width: 56, child: Text(label, style: const TextStyle(fontSize: 12, color: HudStyle.muted))),
          for (var i = 0; i < 5; i++)
            Container(width: 13, height: 6, margin: const EdgeInsets.only(right: 3), color: i < n ? HudStyle.gold : const Color(0xFF232B39)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final t = style.traits;
    return SizedBox(
      width: 168,
      child: InkWell(
        key: ValueKey('style-${style.doctrine ?? 'adaptive'}'),
        borderRadius: BorderRadius.circular(HudStyle.radius),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(HudStyle.radius),
            color: selected ? const Color(0xFF222A35) : const Color(0xFF18212F),
            border: Border.all(color: selected ? HudStyle.gold : HudStyle.rim, width: selected ? 2 : 1),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(style.icon, color: HudStyle.gold, size: 30),
            const SizedBox(height: 4),
            Text(style.nameIn(context), style: const TextStyle(fontSize: 17, color: HudStyle.text)),
            Text(style.lineIn(context), style: const TextStyle(fontSize: 13, color: HudStyle.muted)),
            const SizedBox(height: 6),
            if (t == null)
              Text(context.t('rivalSheet:adaptsToGame'), style: const TextStyle(fontSize: 12, color: HudStyle.own))
            else ...[_bar(context.t('rivalSheet:attack'), t.$1), _bar(context.t('rivalSheet:defence'), t.$2), _bar(context.t('rivalSheet:growth'), t.$3)],
            if (selected)
              Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.check, size: MediaQuery.textScalerOf(context).scale(15), color: HudStyle.gold),
                    const SizedBox(width: 4),
                    Flexible(
                        child: Text(context.t('rivalSheet:selected'), style: const TextStyle(fontSize: 13, color: HudStyle.gold))),
                  ])),
          ]),
        ),
      ),
    );
  }
}
