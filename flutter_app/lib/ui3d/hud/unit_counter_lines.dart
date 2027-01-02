// ignore: deprecated_member_use (every widget of the app imports material.dart; the move to material_ui is not part of this work)
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import 'hud_style.dart';
import '../../l10n/engine_texts.dart';

/// The role of a unit and what the counter table says of it (arsenal concept, 6.4 "Unit panel", stage 1): a badge with the role
/// ("Role: Pikeman"), "Strong against" with the roles and the factor of one strike, "Weak against" the same, and what an aircraft
/// that this unit can shoot at is called ("Shoots at aircraft"). One reusable widget, no screen of its own; it reads the view-model
/// [UnitCounterInfo] and holds no rule. Nothing is told by colour alone: the words come first.
class UnitCounterLines extends StatelessWidget {
  final UnitSpec spec;
  final double size;
  final Color color;

  const UnitCounterLines({super.key, required this.spec, this.size = 12, this.color = HudStyle.muted});

  /// A factor as the screens write it after "x": 1.6 as "1.6", 2 as "2", 1.0499999 (a domain factor times a role factor) as "1.05".
  static String factorText(double f) {
    final text = f.toStringAsFixed(2);
    return text.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  @override
  Widget build(BuildContext context) {
    final previous = [
      for (final t in UnitType.values)
        if (UnitSpecs.of(t).successor case final next? when identical(UnitSpecs.of(next), spec)) t,
    ];
    final info = UnitCounterInfo.of(spec);
    if (info == null) return const SizedBox.shrink();
    Widget line(Key key, String head, List<CounterEntry> entries, Color tone) => Text.rich(
          TextSpan(children: [
            TextSpan(text: '$head: ', style: TextStyle(color: tone, fontWeight: FontWeight.w700)),
            TextSpan(
              text: entries
                  .map((e) => context.t('unitCounterLines:entry', args: {'role': e.role.nameIn(context), 'factor': factorText(e.factor)}))
                  .join(', ')),
          ]),
          key: key,
          style: TextStyle(color: color, fontSize: size, height: 1.25),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text.rich(
        TextSpan(children: [
          const WidgetSpan(alignment: PlaceholderAlignment.middle, child: Icon(Icons.shield_outlined, size: 13, color: HudStyle.gold)),
          TextSpan(text: context.t('unitCounterLines:role', args: {'role': info.role.nameIn(context)}), style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800)),
          if (info.hitsAir) TextSpan(text: context.t('unitCounterLines:shootsAir')),
        ]),
        key: const ValueKey('unitRole'),
        style: TextStyle(color: color, fontSize: size, height: 1.25),
      ),
      if (spec.successor != null)
        Text(context.t('unitCounterLines:successor', args: {'name': spec.successor!.nameIn(context)}), style: TextStyle(color: color, fontSize: size)),
      if (previous.isNotEmpty)
        Text(context.t('unitCounterLines:replaces', args: {'name': previous.map((t) => t.nameIn(context)).join(', ')}), style: TextStyle(color: color, fontSize: size)),
      if (spec.role == CombatRole.gas)
        Text(context.t('unitCounterLines:gasOnly'), style: TextStyle(color: color, fontSize: size)),
      if (info.strongAgainst.isNotEmpty) line(const ValueKey('strongAgainst'), context.t('unitCounterLines:strong'), info.strongAgainst, HudStyle.good),
      if (info.weakAgainst.isNotEmpty) line(const ValueKey('weakAgainst'), context.t('unitCounterLines:weak'), info.weakAgainst, HudStyle.bad),
    ]);
  }
}
