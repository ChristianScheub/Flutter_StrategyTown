import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the borders of the land are drawn on the map (the switch under the globe button; it only hides the drawing).
final territoryLayerProvider = StateProvider<bool>((ref) => true);

/// The switch under the globe button that shows or hides the borders of the land on the map (a drawing only: no rule depends on it).
class TerritoryLayerButton extends StatelessWidget {
  final bool on;
  final VoidCallback onPressed;
  const TerritoryLayerButton({super.key, required this.on, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.65),
      shape: const CircleBorder(),
      child: IconButton(
        key: const ValueKey('territory-layer'),
        tooltip: on ? 'Hide borders' : 'Show borders',
        icon: Icon(Icons.flag_outlined, color: on ? Colors.white : Colors.white38),
        onPressed: onPressed,
      ),
    );
  }
}
