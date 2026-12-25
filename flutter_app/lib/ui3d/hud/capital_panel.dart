// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../utils/amounts.dart';
import 'hud_style.dart';
import '../../l10n/player_names.dart';

/// The countdowns of captured capitals that concern [me], standing on the map
/// (where a mission shows its goals, and a mission has no countdowns): the own
/// lost capital, and the old capitals of others it holds. It folds into a chip
/// with the rounds left.
class CapitalPanel extends StatefulWidget {
  final GameState state;
  final String me;

  /// Takes the view to a city.
  final void Function(Position) onLookAt;

  /// Opens the ways out of the own countdown, giving up among them; null: there is none to offer.
  final VoidCallback? onOptions;

  const CapitalPanel({super.key, required this.state, required this.me, required this.onLookAt, this.onOptions});

  /// The countdowns that concern [me]: the own one first.
  static List<CapitalClaim> claimsOf(GameState state, String me) => [
        for (final c in state.capitalClaims)
          if (c.loser == me) c,
        for (final c in state.capitalClaims)
          if (c.holder == me) c,
      ];

  @override
  State<CapitalPanel> createState() => _CapitalPanelState();
}

class _CapitalPanelState extends State<CapitalPanel> {
  bool? _open;

  @override
  void didUpdateWidget(CapitalPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A countdown that is new to the player, and another player at the same screen, are shown as at first.
    final was = CapitalPanel.claimsOf(oldWidget.state, oldWidget.me);
    final news = CapitalPanel.claimsOf(widget.state, widget.me)
        .any((c) => !was.any((w) => w.loser == c.loser && w.cityId == c.cityId && w.holder == c.holder));
    if (oldWidget.me != widget.me || news) _open = null;
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final me = widget.me;
    final claims = CapitalPanel.claimsOf(state, me);
    if (claims.isEmpty) return const SizedBox.shrink();
    final first = claims.first;
    final lost = first.loser == me;
    // The own countdown is shown open; the others start folded on a small screen.
    final open = _open ?? (lost || MediaQuery.sizeOf(context).shortestSide >= 600);
    final color = lost ? HudStyle.bad : HudStyle.gold;
    if (!open) {
      return Container(
        decoration: HudStyle.box(),
        child: TextButton.icon(
          key: const ValueKey('capital-countdown-open'),
          icon: Icon(Icons.workspace_premium_rounded, color: color, size: 20),
          label: Text(context.t('capital:chip', args: {'count': CapitalRules.roundsLeft(state, first)}),
              style: TextStyle(color: color, fontWeight: FontWeight.w700)),
          onPressed: () => setState(() => _open = true),
        ),
      );
    }
    final area = CityArea.of(state);
    String nameOf(String id) => playerNameIn(state, id);
    Widget entry(CapitalClaim claim) {
      final mine = claim.loser == me;
      final city = area.nameOf(claim.cityId);
      final rounds = CapitalRules.roundsLeft(state, claim);
      final at = state.buildings.where((b) => b.id == claim.cityId).firstOrNull?.position;
      final price = !mine
          ? null
          : CapitalRules.moveCost(state, me)
              .entries
              .map((e) => '${shortCost(e.value)} ${e.key.wordIn(context)}')
              .join(', ');
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              mine
                  ? context.t('capital:lost', args: {'holder': nameOf(claim.holder), 'city': city}, count: rounds)
                  : context.t('capital:holding', args: {'loser': nameOf(claim.loser), 'city': city}, count: rounds),
              key: ValueKey('capital-countdown-${claim.loser}'),
              style: const TextStyle(color: HudStyle.text, fontSize: 13, height: 1.3)),
          if (price != null)
            Text(context.t('capital:price', args: {'cost': price}),
                style: const TextStyle(color: HudStyle.muted, fontSize: 12, height: 1.3)),
          if (at != null)
            TextButton.icon(
              key: ValueKey('capital-show-${claim.loser}'),
              style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
              icon: const Icon(Icons.my_location, size: 16, color: HudStyle.gold),
              label: Text(context.t('capital:show', args: {'city': city}), style: const TextStyle(color: HudStyle.gold)),
              onPressed: () => widget.onLookAt(at),
            ),
        ]),
      );
    }

    return Container(
      key: const ValueKey('capital-countdown'),
      width: 260,
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 8),
      decoration: HudStyle.box(color: HudStyle.panelSolid),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * (widget.onOptions == null ? 0.4 : 0.5)),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.workspace_premium_rounded, color: color, size: 18),
            const SizedBox(width: 6),
            Expanded(
                child: Text(context.t('capital:title'),
                    style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 14))),
            IconButton(
              key: const ValueKey('capital-countdown-close'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.expand_less, size: 18, color: HudStyle.muted),
              onPressed: () => setState(() => _open = false),
            ),
          ]),
          Flexible(
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final c in claims) entry(c)]),
            ),
          ),
          if (lost && widget.onOptions != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, right: 6),
              child: OutlinedButton(
                key: const ValueKey('capital-options'),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, HudStyle.touch),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    foregroundColor: HudStyle.text,
                    side: const BorderSide(color: HudStyle.rim)),
                onPressed: widget.onOptions,
                child: Text(context.t('giveUp:options'), textAlign: TextAlign.center),
              ),
            ),
        ]),
      ),
    );
  }
}
