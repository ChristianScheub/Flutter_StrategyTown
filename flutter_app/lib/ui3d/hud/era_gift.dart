// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_labels.dart';
import 'hud_style.dart';
import 'mastery_panel.dart' show MasteryView;

/// The era gift: one free mastery level in a line the player chooses. Only
/// the line is chosen: instant, free, no research slot. "Later" keeps it
/// waiting (a gold mark stays on the era chip).
class EraGiftDialog extends ConsumerStatefulWidget {
  const EraGiftDialog({super.key});

  static Future<void> show(BuildContext context) => showDialog<void>(
        context: context,
        builder: (c) => HudStyle.themed(
          c,
          Dialog(
            backgroundColor: HudStyle.panelSolid,
            insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640, maxHeight: 560),
              child: const EraGiftDialog(),
            ),
          ),
        ),
      );

  /// The line the gift is advised for: the one with the most units.
  static MasteryLine? recommended(GameState state, String me) {
    MasteryLine? best;
    var most = -1;
    for (final line in MasteryRules.giftLines(state, me)) {
      final n = MasteryView.unitsInLine(state, me, line);
      if (n > most) (best, most) = (line, n);
    }
    return best;
  }

  @override
  ConsumerState<EraGiftDialog> createState() => _EraGiftDialogState();
}

class _EraGiftDialogState extends ConsumerState<EraGiftDialog> {
  MasteryLine? _picked;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameStateProvider);
    final me = state.currentPlayerId;
    final r = state.researchOf(me);
    final lines = MasteryRules.giftLines(state, me);
    final star = EraGiftDialog.recommended(state, me);
    final picked = _picked ?? star;
    final era = EraRules.eraOf(state, me);
    Widget row(MasteryLine line) {
      final level = r.levelOf(line);
      final on = line == picked;
      final units = MasteryView.unitsInLine(state, me, line);
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Semantics(
          button: true,
          selected: on,
          child: InkWell(
            key: ValueKey('gift-${line.name}'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _picked = line),
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: on ? const Color(0x1AE3C27E) : const Color(0x14FFFFFF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: on ? HudStyle.gold : HudStyle.rim, width: on ? 2 : 1),
              ),
              child: Row(children: [
                Icon(on ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: on ? HudStyle.gold : HudStyle.muted),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(masteryLineName(line), style: const TextStyle(color: HudStyle.text, fontSize: 16, fontWeight: FontWeight.w800)),
                      if (line == star)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10), border: Border.all(color: HudStyle.gold)),
                          child: Text(context.t('gift:recommended'),
                              style: TextStyle(color: HudStyle.gold, fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                    ]),
                    Text(
                        '${masteryEffectText(line, level + 1)}'
                        '${line == star && units > 0 ? context.t('gift:largestForce') : ''}',
                        style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                  ]),
                ),
                Text('$level → ${level + 1}', style: const TextStyle(color: HudStyle.text, fontSize: 16, fontWeight: FontWeight.w800)),
              ]),
            ),
          ),
        ),
      );
    }

    return Column(key: const ValueKey('eraGift'), mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Row(children: [
          const Icon(Icons.card_giftcard, color: HudStyle.gold),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('gift:title'),
                  style: TextStyle(color: HudStyle.gold, fontSize: 20, fontWeight: FontWeight.w800)),
              Text(context.t('gift:intro'),
                  style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
            ]),
          ),
        ]),
      ),
      Flexible(
        child: Stack(children: [
        ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(context.t('gift:maxNow', args: {'cap': MasteryRules.eraCap(era), 'roman': EraRules.romanOf(era)}),
                  style: const TextStyle(color: HudStyle.text, fontSize: 13.5)),
            ),
            if (lines.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(context.t('gift:none'),
                    key: ValueKey('giftNone'), style: TextStyle(color: HudStyle.muted, fontSize: 14)),
              ),
            for (final l in lines) row(l),
          ],
        ),
        // A fade at the foot: more lines below.
        const Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 18,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00131A24), Color(0xE6131A24)]),
              ),
            ),
          ),
        ),
        ]),
      ),
      const Divider(height: 1, color: HudStyle.rim),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
        child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          OutlinedButton(
            key: const ValueKey('giftLater'),
            style: OutlinedButton.styleFrom(
                foregroundColor: HudStyle.text,
                side: const BorderSide(color: HudStyle.rim),
                minimumSize: const Size(88, HudStyle.touch),
                visualDensity: VisualDensity.standard,
                shape: const StadiumBorder()),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.t('gift:later'), style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: FilledButton(
              key: const ValueKey('giftConfirm'),
              style: FilledButton.styleFrom(
                  backgroundColor: HudStyle.gold,
                  foregroundColor: const Color(0xFF241A08),
                  minimumSize: const Size(0, HudStyle.touch),
                  shape: const StadiumBorder()),
              onPressed: picked == null
                  ? null
                  : () {
                      final result = ref.read(gameControllerProvider).dispatch(ChooseEraGift(me, picked.name));
                      final messenger = ScaffoldMessenger.maybeOf(context);
                      Navigator.of(context).pop();
                      if (!result.ok) messenger?.showSnackBar(SnackBar(content: Text(context.t('gift:notPossible', args: {'error': switch (result.error) { final e? => actionErrorText(e), null => 'null' }}))));
                    },
              child: Text(
                  picked == null
                      ? context.t('gift:choose')
                      : context.t('gift:chooseLine', args: {'name': masteryLineName(picked), 'level': r.levelOf(picked) + 1}),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
      ),
    ]);
  }
}
