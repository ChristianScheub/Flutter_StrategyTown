// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import 'hud_style.dart';

/// The first step of an airlift (concept air force 6.4): the player taps the troops to take; those of the tapped tile
/// stand here to be chosen, and "Next" goes on to where they are set down.
class AirLiftBar extends StatelessWidget {
  final List<Unit> here;
  final List<String> chosen;
  final int seats;

  /// Nothing is in reach.
  final bool none;
  final ValueChanged<String> onToggle;
  final VoidCallback? onNext;
  final VoidCallback onCancel;

  const AirLiftBar(
      {super.key,
      required this.here,
      required this.chosen,
      required this.seats,
      required this.none,
      required this.onToggle,
      required this.onNext,
      required this.onCancel});

  @override
  Widget build(BuildContext context) => HudPanel(
        key: const ValueKey('airLift'),
        color: HudStyle.panelSolid,
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.t(none ? 'air:noTroops' : 'air:pickTroops'),
              style: const TextStyle(color: HudStyle.text, fontSize: 13.5)),
          if (here.length > 1)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final u in here)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      key: ValueKey('lift-${u.id}'),
                      label: Text('${u.type.nameIn(context)} ${u.currentHealth}'),
                      selected: chosen.contains(u.id),
                      onSelected: chosen.contains(u.id) || chosen.length < seats ? (_) => onToggle(u.id) : null,
                    ),
                  ),
              ]),
            ),
          Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(context.t('air:chosen', args: {'count': chosen.length, 'seats': seats}),
                style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
            FilledButton(
                key: const ValueKey('liftNext'),
                style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
                onPressed: onNext,
                child: Text(context.t('air:next'))),
            IconButton(
                key: const ValueKey('liftCancel'),
                tooltip: context.t('common:cancel'),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: onCancel,
                icon: const Icon(Icons.close, color: HudStyle.text)),
          ]),
        ]),
      );
}
