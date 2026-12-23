// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';
import '../utils/amounts.dart';

/// Words and colours for [UpgradePayback]: what an upgrade of a farm, lumber
/// camp or mine brings each round and when it pays itself back. The same
/// text is used in the 2D panel, the 3D panel and the help.
class UpgradePaybackText {
  UpgradePaybackText._();

  static const _names = {
    ResourceType.food: 'food',
    ResourceType.wood: 'wood',
    ResourceType.stone: 'stone',
    ResourceType.iron: 'iron',
  };

  /// "+12 wood per round" (several: "+30 stone, +11 iron per round").
  static String gain(UpgradePayback p) {
    final parts = [
      for (final e in p.gain.entries) '+${shortAmount(e.value)} ${_names[e.key]}',
    ];
    return tr('paybackText:perRound', args: {'gains': parts.join(', ')});
  }

  /// "pays back in 9 rounds", "pays back in 1 round", or
  /// "pays back in more than 60 rounds".
  static String when(UpgradePayback p) {
    final n = p.shownRounds;
    if (n == null) return tr('paybackText:moreThan', args: {'max': UpgradePayback.shownUpTo});
    return tr('paybackText:paysBack', count: n);
  }

  /// The hint on how good it is.
  static String toneWord(PaybackTone t) => switch (t) {
        PaybackTone.good => tr('paybackText:toneGood'),
        PaybackTone.ok => tr('paybackText:toneOk'),
        PaybackTone.slow => tr('paybackText:toneSlow'),
      };

  /// A short form for a small tile: "back in 9 rounds".
  static String tile(UpgradePayback p) {
    final n = p.shownRounds;
    if (n == null) return tr('paybackText:tileMoreThan', args: {'max': UpgradePayback.shownUpTo});
    return tr('paybackText:tileBackIn', count: n);
  }

  /// The colour of the hint on the dark 3D panel and on the light 2D panel.
  static Color color(PaybackTone t, {required bool dark}) => switch (t) {
        PaybackTone.good => dark ? const Color(0xFF8FD48A) : const Color(0xFF2E7D32),
        PaybackTone.ok => dark ? const Color(0xFFE3C27E) : const Color(0xFF8A6A00),
        PaybackTone.slow => dark ? const Color(0xFFFF8A7A) : const Color(0xFFC62828),
      };
}

/// The two lines under an upgrade: what it brings and when it pays back.
/// Nothing for a building whose upgrade does not pay through yield.
class UpgradePaybackLine extends StatelessWidget {
  final GameState state;
  final Building building;

  /// On the dark 3D panel (else on the light classic panel).
  final bool dark;

  const UpgradePaybackLine({super.key, required this.state, required this.building, this.dark = false});

  @override
  Widget build(BuildContext context) {
    final p = UpgradePayback.of(state, building.ownerID, building);
    if (p == null || !p.paysBack) return const SizedBox.shrink();
    final color = UpgradePaybackText.color(p.tone, dark: dark);
    final base = dark ? const Color(0xFFEFE8DA) : Theme.of(context).colorScheme.onSurface;
    return Column(
      key: const ValueKey('upgradePayback'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(context.t('upgradePaybackView:upgrade', args: {'gain': UpgradePaybackText.gain(p)}),
            key: const ValueKey('upgradeGain'), style: TextStyle(color: base, fontSize: 12.5, height: 1.3)),
        Text(context.t('upgradePaybackView:whenTone', args: {'when': UpgradePaybackText.when(p), 'tone': UpgradePaybackText.toneWord(p.tone)}),
            key: const ValueKey('upgradeWhen'),
            style: TextStyle(color: color, fontSize: 12.5, height: 1.3, fontWeight: FontWeight.w700)),
      ],
    );
  }
}
