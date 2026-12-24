// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../l10n/engine_sentences.dart';

/// The dialog lists only technologies known by the owner of the occupied land.
class SpyAction extends ConsumerWidget {
  final GameState state;
  final Unit spy;
  const SpyAction({super.key, required this.state, required this.spy});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = EspionageRules.targetOf(state, spy);
    if (target == null) return Text(context.t('spy:noTarget'));
    final known = state.researchOf(target).completed;
    final radius = StealthRules.rangeOf(Detectors.baseRange(BuildingType.cityCenter, StealthMedium.infiltrator), StealthRules.bonusOf(state, target, StealthMedium.infiltrator), spy.spec.stealth!.signature);
    final choices = TechTree.standard.technologies.where((t) => known.contains(t.id) && !state.researchOf(spy.ownerID).completed.contains(t.id));
    return TextButton.icon(
      icon: const Icon(Icons.visibility_outlined),
      label: Text(context.t('spy:stealLabel', args: {'radius': radius})),
      onPressed: !spy.canAct ? null : () async {
        final selected = await showDialog<Technology>(
          context: context,
          builder: (dialog) => SimpleDialog(
            title: Text(context.t('spy:title')),
            children: [
              if (choices.isEmpty) ListTile(title: Text(context.t('spy:noChoice'))),
              for (final tech in choices)
                Builder(builder: (_) {
                  final reason = EspionageRules.problem(state, spy.ownerID, target, tech.id);
                  return ListTile(
                    title: Text(tech.nameIn(context)),
                    subtitle: Text(reason == null
                        ? tech.descriptionIn(context)
                        : sentence(EspionageRules.problemRef(state, spy.ownerID, target, tech.id), reason)),
                    enabled: reason == null,
                    onTap: reason != null ? null : () => Navigator.pop(dialog, tech),
                  );
                }),
            ],
          ),
        );
        if (selected == null || !context.mounted) return;
        final accept = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text(context.t('spy:confirmTitle', args: {'name': selected.nameIn(context)})),
            content: Text(context.t('spy:confirmBody')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(context.t('common:cancel'))),
              FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(context.t('spy:steal'))),
            ],
          ),
        );
        if (accept != true || !context.mounted) return;
        final result = ref.read(gameControllerProvider).dispatch(StealTechnology(spy.ownerID, spy.id, selected.id));
        if (!result.ok && context.mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(context.t('spy:noLonger'))));
        }
      },
    );
  }
}
