// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import 'battle_view.dart';
import 'hud_style.dart';
import 'scroll_hint.dart';

/// The goals panel of a great battle. Closed: one line with the act, the goal that is open and the enemy's strength.
/// Open: the goals (a tap shows the goal's place on the map), the enemy army and when it flees, the round limit, the
/// bonus goals and the hint. The HUD says how high and wide it may be; what does not fit scrolls.
class ActPanel extends StatefulWidget {
  final GameState state;

  /// Moves the map to a place (null: the goals cannot be tapped).
  final void Function(Position)? onLookAt;

  const ActPanel({super.key, required this.state, this.onLookAt});

  /// The smallest height of a line one taps.
  static const double row = 48;

  @override
  State<ActPanel> createState() => _ActPanelState();
}

class _ActPanelState extends State<ActPanel> {
  bool? _open;

  /// How often each goal was tapped: a goal with several places shows the next one.
  final Map<String, int> _tapped = {};

  void _show(BattleView battle, Goal goal) {
    final places = battle.placesOf(goal);
    if (places.isEmpty) return;
    final n = _tapped[goal.id] ?? 0;
    _tapped[goal.id] = n + 1;
    widget.onLookAt?.call(places[n % places.length]);
  }

  @override
  Widget build(BuildContext context) {
    final battle = BattleView.of(widget.state)!;
    final open = _open ?? MediaQuery.sizeOf(context).shortestSide >= 600;
    return Material(
      type: MaterialType.transparency,
      child: open ? _panel(context, battle) : _line(context, battle),
    );
  }

  Widget _line(BuildContext context, BattleView battle) {
    final view = ObjectiveView(battle.state, battle.progress, battle.state.turn);
    final goals = battle.stage.goals;
    final goal = goals.where((g) => !g.when.holds(view)).firstOrNull ?? goals.last;
    final enemy = battle.state.fogOfWar
        ? null
        : context.t('campaign:enemyShort', args: {'left': battle.left, 'total': battle.total});
    return Container(
      decoration: HudStyle.box(),
      child: InkWell(
        key: const ValueKey('mission-goals-open'),
        borderRadius: BorderRadius.circular(HudStyle.radius),
        onTap: () => setState(() => _open = true),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: ActPanel.row),
          child: ScrollHint(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: ActPanel.row - 16),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                // One line where there is room; with large text it goes on below rather than losing its end.
                Text.rich(
                  TextSpan(children: [
                    TextSpan(
                        text: context.t('campaign:actShort', args: {'number': battle.act}),
                        style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w700)),
                    TextSpan(text: ' · ${context.t('campaign:${battle.id}.goal.${goal.id}')}'),
                    if (enemy != null) TextSpan(text: ' · $enemy'),
                  ]),
                  key: const ValueKey('act-line'),
                  style: const TextStyle(color: HudStyle.text, fontSize: 13),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel(BuildContext context, BattleView battle) {
    final state = battle.state;
    final view = ObjectiveView(state, battle.progress, state.turn);
    final objectives = battle.mission;
    final hint = objectives.hints.where((h) => h.when.holds(view)).firstOrNull;
    const small = TextStyle(color: HudStyle.muted, fontSize: 12);
    return Container(
      key: const ValueKey('mission-goals'),
      width: 300,
      decoration: HudStyle.box(color: HudStyle.panelSolid),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          key: const ValueKey('mission-goals-close'),
          borderRadius: BorderRadius.circular(HudStyle.radius),
          onTap: () => setState(() => _open = false),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: ActPanel.row),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: Row(children: [
                Expanded(
                    child: Text(
                        context.t('campaign:actTitle',
                            args: {'number': battle.act, 'name': context.t('campaign:act.${battle.actName}')}),
                        style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w700, fontSize: 14))),
                Icon(Icons.expand_less, size: 20, color: HudStyle.muted, semanticLabel: context.t('campaign:hideGoals')),
              ]),
            ),
          ),
        ),
        Flexible(
          child: ScrollHint(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final g in battle.stage.goals) _goal(context, battle, g, g.when.holds(view)),
              if (!state.fogOfWar)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(context.t('campaign:enemyArmy', args: {'left': battle.left, 'total': battle.total}),
                      style: const TextStyle(color: HudStyle.text, fontSize: 12)),
                ),
              if (!battle.broken)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                    state.fogOfWar
                        ? context.t('campaign:fleeRuleFog')
                        : context.t('campaign:fleeRule', args: {'count': battle.battle.fleesBelow}),
                    style: small),
              ),
              if (objectives.roundLimit != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(context.t('campaign:roundLimit', args: {'round': state.turn, 'limit': objectives.roundLimit!}),
                      style: small),
                ),
              for (final g in objectives.stars)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.star_border, size: 16, color: HudStyle.muted),
                    const SizedBox(width: 6),
                    Expanded(child: Text(context.t('campaign:${battle.id}.goal.${g.id}'), style: small)),
                  ]),
                ),
              if (hint != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(context.t('campaign:${battle.id}.hint.${hint.id}'),
                      style: const TextStyle(color: HudStyle.text, fontSize: 12, fontStyle: FontStyle.italic)),
                ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _goal(BuildContext context, BattleView battle, Goal g, bool done) {
    final name = context.t('campaign:${battle.id}.goal.${g.id}');
    return Semantics(
      button: true,
      label: context.t(done ? 'campaign:goalDone' : 'campaign:goalOpen', args: {'goal': name}),
      onTap: () => _show(battle, g),
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('act-goal-${g.id}'),
        onTap: () => _show(battle, g),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: ActPanel.row),
          child: Row(children: [
            Icon(done ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 18, color: done ? HudStyle.good : HudStyle.muted),
            const SizedBox(width: 8),
            Expanded(child: Text(name, style: const TextStyle(color: HudStyle.text, fontSize: 13))),
            const Icon(Icons.my_location, size: 16, color: HudStyle.gold),
          ]),
        ),
      ),
    );
  }
}
