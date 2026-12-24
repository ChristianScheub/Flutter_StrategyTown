// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../l10n/app_texts.dart';
import 'hud_style.dart';

/// The one-time hint on the map: how the game is won is in the Empire. A tap opens it, "✕" closes the hint for good.
class VictoryHint extends StatelessWidget {
  const VictoryHint({super.key, required this.onOpen, required this.onClose});

  final VoidCallback onOpen;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const ValueKey('victoryHint'),
      color: HudStyle.gold,
      borderRadius: BorderRadius.circular(HudStyle.radius),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: InkWell(
            borderRadius: BorderRadius.circular(HudStyle.radius),
            onTap: onOpen,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: HudStyle.touch),
              // In the middle of the pill's height, also when the text is one line.
              child: Align(
                widthFactor: 1,
                heightFactor: 1,
                child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
                child: Text('${context.t('victoryView:hintTitle')} ${context.t('victoryView:hintOpen')}',
                    style: const TextStyle(color: Color(0xFF241A08), fontSize: 14, fontWeight: FontWeight.w800)),
              ),
              ),
            ),
          ),
        ),
        IconButton(
          key: const ValueKey('victoryHintClose'),
          tooltip: context.t('common:close'),
          constraints: const BoxConstraints(minWidth: HudStyle.touch, minHeight: HudStyle.touch),
          icon: const Icon(Icons.close, size: 18, color: Color(0xFF241A08)),
          onPressed: onClose,
        ),
      ]),
    );
  }
}
