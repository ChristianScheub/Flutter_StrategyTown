// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../services/autopilot/hub_settings.dart';
import '../../services/autopilot/savings.dart';
import '../../utils/amounts.dart';
import 'hud_style.dart';
import 'hud_window.dart';

/// Who gets the money first: the areas in order, each with its switch to save up and, under a saving one, the line that says
/// what is held back from the areas below.
class MoneyOrder extends StatelessWidget {
  const MoneyOrder(
      {super.key, required this.settings, required this.savings, required this.state, required this.isOn, required this.onChanged});

  final HubSettings settings;
  final Savings savings;
  final GameState state;
  final bool Function(AutopilotArea) isOn;
  final ValueChanged<HubSettings> onChanged;

  static const double _switchWidth = 68, _arrowWidth = HudStyle.touch;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(context.t('autopilotHub:moneyFirst'),
          style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
      const SizedBox(height: 4),
      Text(context.t('autopilotHub:moneyHint'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
      // "Stop all" rests every switch below; its button may be scrolled out of sight.
      if (settings.paused) ...[
        const SizedBox(height: 4),
        Text(context.t('savings:paused'),
            key: const ValueKey('hubMoneyPaused'),
            style: const TextStyle(color: HudStyle.bad, fontWeight: FontWeight.w700, fontSize: 12.5)),
      ],
      if (state.isHumanPlayer(state.currentPlayerId))
        if (savings.firstOf(state, state.currentPlayerId) case final kept when kept.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
              context.t('savings:capital', args: {
                'cost': kept.entries.map((e) => '${shortCost(e.value)} ${e.key.wordIn(context)}').join(', ')
              }),
              key: const ValueKey('hubMoneyCapital'),
              style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
        ],
      const SizedBox(height: 8),
      _header(context),
      for (final a in settings.order) ...[
        _row(context, a),
        // Worked out from the player's own store and research, so not while another player is moving.
        if (settings.saving.contains(a) && !settings.areasPaused && state.isHumanPlayer(state.currentPlayerId))
          _line(context, a),
      ],
    ]);
  }

  Widget _header(BuildContext context) {
    Widget word(String key, {TextAlign align = TextAlign.center}) => Text(context.t(key).toUpperCase(),
        textAlign: align,
        style: const TextStyle(color: HudStyle.muted, fontWeight: FontWeight.w800, fontSize: 11, letterSpacing: .5));
    return Padding(
      padding: const EdgeInsets.fromLTRB(35, 0, 2, 4),
      child: Row(children: [
        Expanded(child: word('savings:area', align: TextAlign.left)),
        SizedBox(width: _switchWidth, child: word('savings:saveUp')),
        SizedBox(width: 2 * _arrowWidth, child: word('savings:order')),
      ]),
    );
  }

  /// Whether what [a] saves is held back right now.
  bool _holds(AutopilotArea a) => settings.saving.contains(a) && isOn(a) && !settings.areasPaused;

  Widget _row(BuildContext context, AutopilotArea a) {
    final rank = settings.rankOf(a);
    Widget arrow(String key, String tip, IconData icon, int by, bool blocked) => IconButton(
          key: ValueKey('$key-${a.name}'),
          tooltip: context.t(tip),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: _arrowWidth, minHeight: _arrowWidth),
          icon: Icon(icon, size: 20),
          onPressed: blocked ? null : () => onChanged(settings.moved(a, by)),
        );
    return HudCard(
      key: ValueKey('hubOrder-${a.name}'),
      accent: _holds(a) ? HudStyle.gold : HudStyle.rim,
      padding: const EdgeInsets.fromLTRB(10, 4, 2, 4),
      child: Row(children: [
        SizedBox(
          width: 22,
          child: Text('${rank + 1}', style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 16)),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(a.label, style: const TextStyle(color: HudStyle.text)),
            // Says why the switch beside it does nothing.
            if (HubSettings.paying.contains(a) && !isOn(a))
              Text(context.t('autopilotHub:off'),
                  key: ValueKey('hubOff-${a.name}'), style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ]),
        ),
        SizedBox(
          width: _switchWidth,
          child: !HubSettings.paying.contains(a)
              ? null
              : Center(
                  child: Semantics(
                    label: context.t('savings:saveUpFor', args: {'area': a.label}),
                    // An area that rests keeps its switch as it was, dimmed.
                    child: Switch(
                      key: ValueKey('hubSave-${a.name}'),
                      value: settings.saving.contains(a),
                      onChanged: isOn(a) && !settings.areasPaused ? (v) => onChanged(settings.withSaving(a, v)) : null,
                    ),
                  ),
                ),
        ),
        arrow('hubUp', 'autopilotHub:earlier', Icons.arrow_upward, -1, rank == 0),
        arrow('hubDown', 'autopilotHub:later', Icons.arrow_downward, 1, rank == settings.order.length - 1),
      ]),
    );
  }

  /// What the line under a saving area says.
  String _text(BuildContext context, AutopilotArea a) {
    if (!isOn(a)) return context.t('savings:areaOff');
    final below = settings.order.skip(settings.rankOf(a) + 1);
    if (!below.any((b) => HubSettings.paying.contains(b) && isOn(b))) return context.t('savings:noneBelow');
    final me = state.currentPlayerId;
    final target = savings.targetOf(a, state, me);
    if (target == null) return context.t('savings:nothing');
    // What is left after the saving areas above took theirs.
    final free = Savings.without(state.getPlayerResources(me), savings.heldFrom(a, state, me));
    final need = savings.needOf(a, state, me);
    if (free.hasEnoughMultiple(need)) {
      return '${context.t('savings:readyFor', args: {'name': target.name})}\n${context.t('savings:ready')}';
    }
    final parts = [
      for (final e in need.entries)
        context.t('savings:progress', args: {
          'resource': e.key.nameIn(context),
          'have': free.getAmount(e.key) < e.value ? free.getAmount(e.key) : e.value,
          'need': e.value,
        }),
    ];
    return [
      context.t('savings:heldFor', args: {'name': target.name}),
      parts.join(' · '),
      // Why the amounts are more than the price.
      if (target.reserve > 0) context.t('savings:withReserve', args: {'percent': target.reserve}),
    ].join('\n');
  }

  Widget _line(BuildContext context, AutopilotArea a) {
    final color = _holds(a) ? HudStyle.gold : HudStyle.muted;
    final rule = Container(width: 20, height: 2, color: color);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
      child: Row(children: [
        rule,
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(_text(context, a),
                key: ValueKey('hubSaveLine-${a.name}'),
                textAlign: TextAlign.center,
                style: TextStyle(color: color, fontSize: 12)),
          ),
        ),
        rule,
      ]),
    );
  }
}
