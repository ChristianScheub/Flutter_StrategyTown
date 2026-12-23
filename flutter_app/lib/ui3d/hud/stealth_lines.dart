// ignore: deprecated_member_use (every widget of the app imports material.dart; the move to material_ui is not part of this work)
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import 'hud_style.dart';

/// The stealth lines of the unit panel (arsenal concept, 6.4 "Unit panel", stage 2): the medium and the signature of a stealth unit, whether
/// it is concealed or exposed (an icon and the words, never the colour alone), how far the best detector finds it, and what a detector unit
/// detects. One reusable widget that reads the view-model [StealthInfo] and holds no rule; nothing for an ordinary unit.
class StealthLines extends StatelessWidget {
  final GameState state;
  final Unit unit;

  /// Whether the unit is the viewer's own: only the owner is told "concealed" (for a foreign unit the panel only exists because it was seen).
  final bool mine;
  final double size;
  final Color color;

  const StealthLines({super.key, required this.state, required this.unit, this.mine = true, this.size = 12, this.color = HudStyle.muted});

  @override
  Widget build(BuildContext context) {
    final info = StealthInfo.of(state, unit);
    if (!info.any) return const SizedBox.shrink();
    final s = info.stealth;
    TextStyle style = TextStyle(color: color, fontSize: size, height: 1.25);
    final exposed = info.exposedRounds > 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      if (s != null) ...[
        Text.rich(
          TextSpan(children: [
            WidgetSpan(alignment: PlaceholderAlignment.middle, child: Icon(Icons.visibility_off_outlined, size: 13, color: HudStyle.gold)),
            TextSpan(
                text: context.t('stealthLines:kind', args: {'medium': StealthInfo.mediumLabel(s.medium), 'signature': s.signature}),
                style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800)),
          ]),
          key: const ValueKey('stealthKind'),
          style: style,
        ),
        if (mine)
          Text.rich(
            TextSpan(children: [
              WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Icon(exposed ? Icons.visibility : Icons.visibility_off, size: 13, color: exposed ? HudStyle.bad : HudStyle.good)),
              TextSpan(
                  text: exposed
                      ? context.t('stealthLines:exposed', count: info.exposedRounds)
                      : context.t('stealthLines:concealed'),
                  style: TextStyle(color: exposed ? HudStyle.bad : HudStyle.good, fontWeight: FontWeight.w700)),
            ]),
            key: const ValueKey('stealthState'),
            style: style,
          ),
        Text(
          context.t('stealthLines:range', count: info.farthestFound, args: {'signature': s.signature}),
          key: const ValueKey('stealthRange'),
          style: style,
        ),
      ],
      if (info.detects.isNotEmpty)
        Text(
          context.t('stealthLines:detects', args: {
            'list': info.detects
                .map((d) => context.t('stealthLines:detectEach', args: {'medium': StealthInfo.mediumLabel(d.medium), 'range': d.range}))
                .join(', '),
          }),
          key: const ValueKey('stealthDetects'),
          style: style,
        ),
    ]);
  }
}
