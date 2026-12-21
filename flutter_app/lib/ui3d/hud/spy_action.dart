// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

/// The dialog lists only technologies known by the owner of the occupied land.
class SpyAction extends ConsumerWidget {
  final GameState state;
  final Unit spy;
  const SpyAction({super.key, required this.state, required this.spy});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = EspionageRules.targetOf(state, spy);
    if (target == null) return const Text('Enter rival land within 3 tiles of a city centre to steal research.');
    final known = state.researchOf(target).completed;
    final radius = StealthRules.rangeOf(Detectors.baseRange(BuildingType.cityCenter, StealthMedium.infiltrator), StealthRules.bonusOf(state, target, StealthMedium.infiltrator), spy.spec.stealth!.signature);
    final choices = TechTree.standard.technologies.where((t) => known.contains(t.id) && !state.researchOf(spy.ownerID).completed.contains(t.id));
    return TextButton.icon(
      icon: const Icon(Icons.visibility_outlined),
      label: Text('Steal · city detection $radius tiles'),
      onPressed: !spy.canAct ? null : () async {
        final selected = await showDialog<Technology>(
          context: context,
          builder: (dialog) => SimpleDialog(
            title: const Text('Steal a technology'),
            children: [
              if (choices.isEmpty) const ListTile(title: Text('No new technology here.')),
              for (final tech in choices)
                Builder(builder: (_) {
                  final reason = EspionageRules.problem(state, spy.ownerID, target, tech.id);
                  return ListTile(
                    title: Text(tech.name),
                    subtitle: Text(reason ?? tech.description),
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
            title: Text('Steal ${selected.name}?'),
            content: const Text('The spy will be used up. This counts toward the technology trade limit.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Steal')),
            ],
          ),
        );
        if (accept != true || !context.mounted) return;
        final result = ref.read(gameControllerProvider).dispatch(StealTechnology(spy.ownerID, spy.id, selected.id));
        if (!result.ok && context.mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Theft is no longer possible.')));
        }
      },
    );
  }
}
