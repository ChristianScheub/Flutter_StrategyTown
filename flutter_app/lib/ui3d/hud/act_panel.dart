import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import 'battle_view.dart';
import 'group_quota.dart';
import 'hud_style.dart';
import 'mission_panel.dart';
import 'scroll_hint.dart';
import 'mission_lose.dart';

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

  /// So many playable rounds, this one included, and the panel warns of the round limit.
  static const int warnFrom = 5;

  /// The playable rounds left when it is time to warn (1: this is the last one), else null.
  static int? roundsLeft(GameState state, int? limit) {
    if (limit == null) return null;
    final left = limit - state.turn + 1;
    return left >= 1 && left <= warnFrom ? left : null;
  }

  /// The title of a panel keeps to one line, however large the text.
  static TextScaler titleScaler(BuildContext context) => MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);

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
    final left = roundsLeft(battle);
    final quotas = GroupQuota.of(view);
    void open() {
      setState(() => _open = true);
      const GoalsOpened(true).dispatch(context);
    }

    final line = Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                // One line where there is room; with large text it goes on below rather than losing its end.
                Text.rich(
                  TextSpan(children: [
                    // The warning comes first, so that it is in view however the line wraps.
                    if (left != null) ...[
                      const WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Icon(Icons.hourglass_bottom, size: 16, color: HudStyle.bad)),
                      TextSpan(
                          text: ' ${context.t('campaign:roundsLeft', count: left)} · ',
                          style: const TextStyle(color: HudStyle.bad, fontWeight: FontWeight.w700)),
                    ],
                    TextSpan(
                        text: context.t('campaign:actShort', args: {'number': battle.act}),
                        style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w700)),
                    TextSpan(text: ' · ${context.t('campaign:${battle.id}.goal.${goal.id}')}'),
                    if (enemy != null) TextSpan(text: ' · $enemy'),
                  ]),
                  key: const ValueKey('act-line'),
                  style: const TextStyle(color: HudStyle.text, fontSize: 13),
                ),
              ]);
    const padding = EdgeInsets.symmetric(horizontal: 12, vertical: 8);
    const lineHeight = BoxConstraints(minHeight: ActPanel.row - 16);
    final opener = InkWell(
      key: const ValueKey('mission-goals-open'),
      borderRadius: BorderRadius.circular(HudStyle.radius),
      onTap: open,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: ActPanel.row),
        child: ScrollHint(strip: true, padding: padding, child: ConstrainedBox(constraints: lineHeight, child: line)),
      ),
    );
    return Container(
      decoration: HudStyle.box(),
      child: quotas.isEmpty
          ? opener
          // The count stands below the goal. Where the room runs out each scrolls by itself, so that both stay in view
          // and the goal still opens with a tap.
          : LayoutBuilder(
              builder: (context, room) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Flexible(child: opener),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: math.max(ActPanel.row, room.maxHeight - ActPanel.row)),
                      child: ScrollHint(
                        strip: true,
                        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          for (final q in quotas)
                            QuotaLine(mission: battle.id, quota: q, onLookAt: widget.onLookAt, compact: true),
                        ]),
                      ),
                    ),
                  ])),
    );
  }

  int? roundsLeft(BattleView battle) => ActPanel.roundsLeft(battle.state, battle.mission.roundLimit);

  Widget _panel(BuildContext context, BattleView battle) {
    final state = battle.state;
    final view = ObjectiveView(state, battle.progress, state.turn);
    final objectives = battle.mission;
    final holding = objectives.hints.where((h) => h.when.holds(view)).toList();
    final hint = holding.where((h) => h.done == null).firstOrNull;
    const small = TextStyle(color: HudStyle.muted, fontSize: 12);
    return Container(
      key: const ValueKey('mission-goals'),
      width: 300,
      decoration: HudStyle.box(color: HudStyle.panelSolid),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          key: const ValueKey('mission-goals-close'),
          borderRadius: BorderRadius.circular(HudStyle.radius),
          onTap: () {
            setState(() => _open = false);
            const GoalsOpened(false).dispatch(context);
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: ActPanel.row),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: Row(children: [
                Expanded(
                    child: Text(
                        context.t('campaign:actTitle',
                            args: {'number': battle.act, 'name': context.t('campaign:act.${battle.actName}')}),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: ActPanel.titleScaler(context),
                        style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w700, fontSize: 14))),
                Icon(Icons.expand_less, size: 20, color: HudStyle.muted, semanticLabel: context.t('campaign:hideGoals')),
              ]),
            ),
          ),
        ),
        Flexible(
          child: ScrollHint(
            strip: true,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (roundsLeft(battle) case final left?)
                Row(key: const ValueKey('roundsLeft'), children: [
                  const Icon(Icons.hourglass_bottom, size: 16, color: HudStyle.bad),
                  const SizedBox(width: 6),
                  Expanded(
                      child: Text(context.t('campaign:roundsLeft', count: left),
                          style: const TextStyle(color: HudStyle.bad, fontWeight: FontWeight.w700, fontSize: 13))),
                ]),
              for (final g in battle.stage.goals) _goal(context, battle, g, g.when.holds(view)),
              for (final q in GroupQuota.of(view)) QuotaLine(mission: battle.id, quota: q, onLookAt: widget.onLookAt),
              // What is asked for right now stands with the goals: it counts only for a while.
              for (final h in holding.where((h) => h.done != null)) _task(context, battle, h, h.done!.holds(view)),
              if (!state.fogOfWar)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(context.t('campaign:enemyArmy', args: {'left': battle.left, 'total': battle.total}),
                      style: const TextStyle(color: HudStyle.text, fontSize: 12)),
                ),
              if (battle.battle.fleesBelow != null && !battle.broken)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(_fleeRule(context, battle), style: small),
                ),
              Padding(padding: const EdgeInsets.only(top: 8), child: LoseBlock(battle.id)),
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

  /// A hint that asks for something: tapping it shows the place; done, it says so.
  Widget _task(BuildContext context, BattleView battle, Hint h, bool done) {
    final text = context.t('campaign:${battle.id}.${done ? 'hintDone' : 'hint'}.${h.id}');
    final place = done ? null : h.at;
    return Semantics(
      button: place != null,
      label: text,
      onTap: place == null ? null : () => widget.onLookAt?.call(place),
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('act-hint-${h.id}'),
        onTap: place == null ? null : () => widget.onLookAt?.call(place),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(children: [
            Icon(done ? Icons.check_circle : Icons.lightbulb_outline, size: 18, color: done ? HudStyle.good : HudStyle.muted),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: const TextStyle(color: HudStyle.text, fontSize: 12))),
            if (place != null) const Icon(Icons.my_location, size: 16, color: HudStyle.gold),
          ]),
        ),
      ),
    );
  }

  /// When the army flees. While the general's fall does not count yet, it says from which act on it does.
  String _fleeRule(BuildContext context, BattleView battle) {
    final fog = battle.state.fogOfWar;
    final from = battle.mission.stages.indexWhere((s) => s.id == battle.battle.generalFrom) + 1;
    final args = {'count': battle.battle.fleesBelow!, 'act': from};
    if (battle.battle.generalBelow case final shaken?) {
      return context.t(battle.act < from ? 'campaign:fleeRuleShakenLater' : 'campaign:fleeRuleShaken', args: {...args, 'general': shaken});
    }
    // The army does not flee before its reinforcement is there.
    if (battle.battle.waitsFor case final wait? when !fog && !battle.progress.fired.contains(wait)) {
      return context.t(battle.act < from ? 'campaign:fleeRuleReserveLater' : 'campaign:fleeRuleReserve', args: args);
    }
    if (battle.act < from) return context.t(fog ? 'campaign:fleeRuleFogLater' : 'campaign:fleeRuleLater', args: args);
    return context.t(fog ? 'campaign:fleeRuleFog' : 'campaign:fleeRule', args: args);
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
