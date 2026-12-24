// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../services/blueprint/blueprint.dart';
import '../hud/game_hud_3d.dart' show ScrollsItself, TallPanel;
import '../hud/hud_style.dart';
import 'blueprint_card.dart' show confirmBlueprint;
import 'blueprint_ui.dart';
import 'step_strip.dart' show stepName;

/// "Needs you": an architect with a blueprint is gone.
class OrphanCard extends StatelessWidget {
  final OrphanBlueprint orphan;
  final VoidCallback onTap;
  const OrphanCard({super.key, required this.orphan, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    key: const ValueKey('orphanCard'),
    color: HudStyle.panelSolid,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: HudStyle.bad),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.priority_high_rounded, color: HudStyle.bad),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                context.t('blueprint:needsYou', count: orphan.steps.length, args: {'n': orphan.number}),
                style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700),
              ),
            ),
            const Icon(Icons.chevron_right, color: HudStyle.gold),
          ],
        ),
      ),
    ),
  );
}

/// What happens to a blueprint without architect: another one takes it, it is
/// kept for a new one, or it is thrown away.
class OrphanPanel extends StatelessWidget with ScrollsItself, TallPanel {
  final BlueprintUi ui;
  final GameState state;
  final OrphanBlueprint orphan;
  const OrphanPanel({super.key, required this.ui, required this.state, required this.orphan});

  @override
  Widget build(BuildContext context) {
    final runner = ui.runner();
    final others = [
      for (final u in state.units)
        if (u.ownerID == orphan.owner && u.type == UnitType.architect) u,
    ]..sort((a, b) => runner.numberOf(a).compareTo(runner.numberOf(b)));
    void close() => ui.showOrphan(null);
    Future<void> discard() async {
      if (await confirmBlueprint(
        context,
        context.t('blueprint:discardTitle'),
        context.t('blueprint:clearText', count: orphan.steps.length),
        context.t('blueprint:discard'),
      )) {
        runner.discard(orphan);
        close();
      }
    }

    // A phone held sideways: every choice side by side, nothing hidden below.
    if (MediaQuery.sizeOf(context).height < 500) {
      return Container(
        key: const ValueKey('orphanPanel'),
        decoration: HudStyle.box(color: HudStyle.panelSolid),
        padding: const EdgeInsets.fromLTRB(10, 4, 4, 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: HudStyle.bad, size: 20),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    context.t('blueprint:needsYou', count: orphan.steps.length, args: {'n': orphan.number}),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, color: HudStyle.text),
                  ),
                ),
                IconButton(tooltip: context.t('common:cancel'), onPressed: close, icon: const Icon(Icons.close)),
              ],
            ),
            // (wraps to a second line rather than hiding a choice)
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final u in others)
                  FilledButton(
                    key: ValueKey('orphanGive-${u.id}'),
                    onPressed: () {
                      runner.handOver(orphan, u.id);
                      close();
                    },
                    child: Text(context.t('blueprint:giveTo', args: {'n': runner.numberOf(u)})),
                  ),
                if (!orphan.forNext)
                  OutlinedButton(
                    key: const ValueKey('orphanKeep'),
                    onPressed: () {
                      runner.keepForNext(orphan);
                      close();
                    },
                    child: Text(context.t('blueprint:keepForNew')),
                  ),
                OutlinedButton(
                  key: const ValueKey('orphanDiscard'),
                  onPressed: discard,
                  style: OutlinedButton.styleFrom(foregroundColor: HudStyle.bad),
                  child: Text(context.t('blueprint:discard')),
                ),
              ],
            ),
          ],
        ),
      );
    }
    return Container(
      key: const ValueKey('orphanPanel'),
      decoration: HudStyle.box(color: HudStyle.panelSolid),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: HudStyle.bad),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.t('blueprint:orphanTitle', args: {'n': orphan.number}),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: HudStyle.text),
                ),
              ),
              IconButton(tooltip: context.t('common:cancel'), onPressed: close, icon: const Icon(Icons.close)),
            ],
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < orphan.steps.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            '${i + 1} · ${stepName(context, state, orphan.owner, orphan.steps[i])}',
                            style: const TextStyle(color: HudStyle.text, fontSize: 13),
                          ),
                        ),
                    ],
                  ),
                  if (orphan.forNext)
                    Text(context.t('blueprint:keptText'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                  const SizedBox(height: 8),
                  for (final u in others)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: FilledButton(
                        key: ValueKey('orphanGive-${u.id}'),
                        onPressed: () {
                          runner.handOver(orphan, u.id);
                          close();
                        },
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                        child: Text(context.t('blueprint:giveTo', args: {'n': runner.numberOf(u)})),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Row(
            children: [
              if (!orphan.forNext) ...[
                Expanded(
                  flex: 3,
                  child: OutlinedButton(
                    key: const ValueKey('orphanKeep'),
                    onPressed: () {
                      runner.keepForNext(orphan);
                      close();
                    },
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                    child: Text(context.t('blueprint:keepForNew'), textAlign: TextAlign.center),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                flex: 2,
                child: OutlinedButton(
                  key: const ValueKey('orphanDiscard'),
                  onPressed: discard,
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46), foregroundColor: HudStyle.bad),
                  child: Text(context.t('blueprint:discard')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
