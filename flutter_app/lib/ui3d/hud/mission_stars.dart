// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'hud_style.dart';

/// Three stars, [won] of them filled.
class MissionStars extends StatelessWidget {
  final int won;
  final double size;
  const MissionStars(this.won, {super.key, this.size = 18});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < 3; i++)
          Icon(i < won ? Icons.star : Icons.star_border, size: size, color: i < won ? HudStyle.gold : HudStyle.muted),
      ]);
}
