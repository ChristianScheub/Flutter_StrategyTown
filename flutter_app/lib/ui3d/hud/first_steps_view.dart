// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../services/first_steps/first_steps.dart';
import 'hud_style.dart';
import 'hud_window.dart';

/// The round button of the first steps on the map: with the count while the
/// list is on show, a small dot when the player never opened it.
class FirstStepsMapButton extends ConsumerWidget {
  final GameState state;
  final VoidCallback onOpen;

  const FirstStepsMapButton({super.key, required this.state, required this.onOpen});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(firstStepsProvider);
    final me = state.currentPlayerId;
    final mode = c.button(state, me);
    if (mode == FirstStepsButton.none) return const SizedBox.shrink();
    final done = c.done(state, me).length;
    if (mode == FirstStepsButton.dot) {
      return Tooltip(
        message: context.t('firstStepsView:title'),
        child: InkWell(
          key: const ValueKey('firstStepsDot'),
          customBorder: const CircleBorder(),
          onTap: onOpen,
          child: const SizedBox.square(
            dimension: HudStyle.touch,
            child: Center(child: SizedBox.square(dimension: 12, child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: HudStyle.gold)))),
          ),
        ),
      );
    }
    final button = Stack(clipBehavior: Clip.none, children: [
      HudButton(
          key: const ValueKey('firstStepsButton'),
          icon: Icons.flag_outlined,
          tooltip: context.t('firstStepsView:title'),
          color: HudStyle.gold,
          onPressed: onOpen),
      Positioned(
        top: -3,
        right: -3,
        child: IgnorePointer(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: HudStyle.gold,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: HudStyle.panelSolid, width: 1.5),
            ),
            child: Text('$done/${FirstStep.values.length}',
                key: const ValueKey('firstStepsCount'),
                style: const TextStyle(color: Color(0xFF241A08), fontSize: 11, fontWeight: FontWeight.w800)),
          ),
        ),
      ),
    ]);
    if (!c.showCallout(state, me)) return button;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        key: const ValueKey('firstStepsCallout'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: HudStyle.gold, borderRadius: BorderRadius.circular(8)),
        child: Text(context.t('firstStepsView:callout'),
            style: TextStyle(color: Color(0xFF241A08), fontSize: 12.5, fontWeight: FontWeight.w700)),
      ),
      const SizedBox(width: 8),
      button,
    ]);
  }
}

/// The list of first steps. "Go" on the next one jumps to the place for it.
class FirstStepsSheet extends ConsumerWidget {
  /// What "Go" does for a step (the window closes first).
  final void Function(FirstStep step) onGo;

  /// "How to play" (null: not offered here).
  final VoidCallback? onHowToPlay;

  const FirstStepsSheet({super.key, required this.onGo, this.onHowToPlay});

  static Future<void> show(BuildContext context, WidgetRef ref,
      {required void Function(FirstStep step) onGo, VoidCallback? onHowToPlay}) {
    ref.read(firstStepsProvider).opened();
    return HudWindow.show(context, FirstStepsSheet(onGo: onGo, onHowToPlay: onHowToPlay));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(firstStepsProvider);
    final state = ref.watch(gameStateProvider);
    final me = state.currentPlayerId;
    final done = c.done(state, me);
    final next = c.next(done);
    final total = FirstStep.values.length;
    return HudWindow(
      title: context.t('firstStepsView:title'),
      icon: Icons.flag_outlined,
      maxWidth: 440,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                    key: const ValueKey('firstStepsProgress'),
                    value: done.length / total,
                    minHeight: 6,
                    color: HudStyle.gold,
                    backgroundColor: const Color(0xFF2B3547)),
              ),
            ),
            const SizedBox(width: 10),
            Text(context.t('firstStepsView:progress', args: {'done': done.length, 'total': total}), style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
          ]),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
            children: [
              for (final step in FirstStep.values) _row(context, step, done.contains(step), step == next),
              if (next == null)
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(context.t('firstStepsView:allDone'), style: const TextStyle(color: HudStyle.good, fontSize: 14)),
                ),
            ],
          ),
        ),
        const Divider(height: 1, color: HudStyle.rim),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
          child: Row(children: [
            if (onHowToPlay != null)
              TextButton(
                  key: const ValueKey('firstStepsHow'),
                  onPressed: () {
                    Navigator.of(context).pop();
                    onHowToPlay!();
                  },
                  child: Text(context.t('firstStepsView:howToPlay'))),
            const Spacer(),
            TextButton(
              key: const ValueKey('firstStepsHide'),
              style: TextButton.styleFrom(foregroundColor: HudStyle.muted),
              onPressed: () => _confirmHide(context, c),
              child: Text(context.t('firstStepsView:hideGoals')),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _row(BuildContext context, FirstStep step, bool done, bool now) {
    return Container(
      key: ValueKey('firstStep-${step.name}'),
      margin: const EdgeInsets.only(bottom: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        color: now ? const Color(0x24E3C27E) : null,
        borderRadius: BorderRadius.circular(10),
        border: now ? null : const Border(bottom: BorderSide(color: Color(0x12FFFFFF))),
      ),
      child: Row(children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done ? HudStyle.good : (now ? HudStyle.gold : null),
            border: done || now ? null : Border.all(color: const Color(0xFF4A5568), width: 2),
          ),
          child: done ? const Icon(Icons.check, size: 15, color: Color(0xFF10240E)) : null,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(step.title,
                style: TextStyle(
                    color: done ? HudStyle.muted : HudStyle.text,
                    fontSize: 14.5,
                    decoration: done ? TextDecoration.none : null)),
            if (now) Text(step.hint, style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ]),
        ),
        if (now)
          TextButton(
            key: const ValueKey('firstStepsGo'),
            onPressed: () {
              Navigator.of(context).pop();
              onGo(step);
            },
            child: Text(context.t('firstStepsView:go'), style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
      ]),
    );
  }

  Future<void> _confirmHide(BuildContext context, FirstStepsController c) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => Theme(
        data: HudStyle.theme(Theme.of(context)),
        child: AlertDialog(
          title: Text(context.t('firstStepsView:hideTitle')),
          content: Text(context.t('firstStepsView:hideBody')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(context.t('firstStepsView:keep'))),
            FilledButton(
                key: const ValueKey('firstStepsHideYes'),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(context.t('firstStepsView:hide'))),
          ],
        ),
      ),
    );
    if (sure == true) {
      await c.hide();
      if (context.mounted) Navigator.of(context).pop();
    }
  }
}
