// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../l10n/app_texts.dart';
import '../ui3d/hud/hud_style.dart';

/// The one thing on screen at the bottom while the player chooses a tile on the map (a destination, a march target, a building
/// spot, ...): what to tap and "Cancel". The unit's card, the combat preview and the report step aside, so the map is free.
class MapPickBar extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback onCancel;

  /// The button that carries out what was picked (none while nothing is).
  final String? confirm;
  final VoidCallback? onConfirm;

  /// "Cancel" as ✕, as the preview card of a flight closes (the orders of aircraft).
  final bool cross;

  const MapPickBar(
      {super.key,
      required this.icon,
      required this.text,
      required this.onCancel,
      this.confirm,
      this.onConfirm,
      this.cross = false});

  @override
  Widget build(BuildContext context) => HudPanel(
        key: const ValueKey('mapPickBar'),
        padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
        color: HudStyle.panelSolid,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 18, color: HudStyle.gold),
          const SizedBox(width: 8),
          Flexible(child: Text(text, style: const TextStyle(color: HudStyle.text, fontSize: 13.5))),
          const SizedBox(width: 4),
          if (confirm != null)
            FilledButton(
                key: const ValueKey('mapPickConfirm'),
                style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
                onPressed: onConfirm,
                child: Text(confirm!)),
          if (cross)
            IconButton(
                key: const ValueKey('mapPickCancel'),
                tooltip: context.t('common:cancel'),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: onCancel,
                icon: const Icon(Icons.close, color: HudStyle.text))
          else
            TextButton(
                key: const ValueKey('mapPickCancel'), onPressed: onCancel, child: Text(context.t('common:cancel'))),
        ]),
      );
}
