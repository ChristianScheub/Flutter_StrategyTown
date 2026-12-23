// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'hud_style.dart';
import 'hud_window.dart';

/// The keys and mouse actions of the map, opened with `?`.
class KeysWindow extends StatelessWidget {
  const KeysWindow({super.key});

  static const Map<String, List<(String, String)>> groups = {
    'Map': [
      ('Arrow keys', 'Move the map (faster with Shift)'),
      ('+  /  −', 'Zoom'),
      ('M', 'World map'),
      ('C', 'Jump to your first city'),
      ('T', 'Tower reach'),
    ],
    'Turn and units': [
      ('Enter', 'End turn'),
      ('Space', 'Next idle unit'),
      ('N', 'Next thing that needs you'),
      ('B', 'Found a city (settler selected)'),
      ('Esc  /  right click', 'Cancel, close, deselect (one step each)'),
    ],
    'Windows': [
      ('R', 'Research'),
      ('D', 'Diplomacy'),
      ('S', 'Statistics'),
      ('A', 'Army overview'),
      ('?', 'This list'),
    ],
  };

  static Future<void> show(BuildContext context) => HudWindow.show(context, const KeysWindow());

  @override
  Widget build(BuildContext context) {
    return HudWindow(
      title: 'Keys',
      icon: Icons.keyboard,
      maxWidth: 460,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          for (final group in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              child: Text(group.key, style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w700)),
            ),
            for (final (key, what) in group.value)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 140, child: Text(key, style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w600))),
                  Expanded(child: Text(what, style: const TextStyle(color: HudStyle.muted))),
                ]),
              ),
          ],
        ],
      ),
    );
  }
}
