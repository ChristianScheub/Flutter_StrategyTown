// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import 'act_panel.dart';
import 'group_quota.dart';
import 'hud_style.dart';
import 'part_news.dart';
import 'mission_lose.dart';
import 'scroll_hint.dart';

/// Told up the tree when the goals are opened or closed: the HUD gives the open ones more room.
class GoalsOpened extends Notification {
  final bool open;
  const GoalsOpened(this.open);
}

/// The goals of the mission on the map: what is to do now, the two bonus goals, the round limit and one hint. It
/// folds into a single button; on a small screen it starts folded. A great battle has its [ActPanel] instead. The
/// HUD says how high it may be; what does not fit scrolls.
class MissionPanel extends StatefulWidget {
  final GameState state;

  /// [state] as the player knows it: a goal shows no unit they cannot see. Null: all of it.
  final GameState? known;

  /// Which game is played: another one, or one loaded, starts without a dot.
  final int game;

  /// Moves the map to a place (used by the act panel).
  final void Function(Position)? onLookAt;

  const MissionPanel({super.key, required this.state, this.known, this.game = 0, this.onLookAt});

  @override
  State<MissionPanel> createState() => _MissionPanelState();
}

class _MissionPanelState extends State<MissionPanel> {
  bool? _open;

  /// The part whose goals were seen last: a new one puts a dot on the folded button until it is opened.
  late String _seen = widget.state.scenario!.objectives!.stage;

  @override
  void didUpdateWidget(MissionPanel old) {
    super.didUpdateWidget(old);
    if (old.game != widget.game || old.state.scenario!.id != widget.state.scenario!.id) {
      _seen = widget.state.scenario!.objectives!.stage;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final id = state.scenario!.id;
    final progress = state.scenario!.objectives!;
    final objectives = ObjectiveLibrary.of(id);
    if (objectives.battle != null) return ActPanel(state: state, onLookAt: widget.onLookAt);
    final open = _open ?? MediaQuery.sizeOf(context).shortestSide >= 600;
    if (open) _seen = progress.stage;
    if (!open) {
      return Container(
        decoration: HudStyle.box(),
        child: IconButton(
          key: const ValueKey('mission-goals-open'),
          tooltip: HudStyle.hoverTip(context, context.t('campaign:goals')),
          icon: Badge(
            key: const ValueKey('mission-goals-new'),
            isLabelVisible: _seen != progress.stage,
            smallSize: 10,
            child: const Icon(Icons.flag_outlined, color: HudStyle.gold),
          ),
          onPressed: () {
            setState(() => _open = true);
            const GoalsOpened(true).dispatch(context);
          },
        ),
      );
    }
    final view = ObjectiveView(state, progress, state.turn);
    final stage = objectives.stages.firstWhere((s) => s.id == progress.stage);
    final hint = objectives.hints.where((h) => h.when.holds(view)).firstOrNull;
    Widget goal(Goal g, {required bool bonus}) {
      final holds = g.when.holds(view);
      // A bonus goal is only counted at the end: it shows no tick before.
      final icon = bonus ? Icons.star_border : (holds ? Icons.check_circle : Icons.radio_button_unchecked);
      // (a goal that names no place of its own shows the one its condition is about; a bonus goal shows none)
      final place = widget.onLookAt == null ? null : g.at ?? (bonus ? null : PartNews.placeOf(g.when, view, widget.known ?? state));
      final row = Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 16, color: !bonus && holds ? HudStyle.good : HudStyle.muted),
          const SizedBox(width: 6),
          Expanded(
              child: Text(context.t('campaign:$id.goal.${g.id}'),
                  style: TextStyle(color: bonus ? HudStyle.muted : HudStyle.text, fontSize: 13))),
          if (g.when case final Lasting lasting)
            Text(' ${lasting.count(view).clamp(0, lasting.rounds)}/${lasting.rounds}',
                key: ValueKey('mission-streak-${lasting.id}'), style: const TextStyle(color: HudStyle.gold, fontSize: 13)),
          if (place != null) const Icon(Icons.my_location, size: 16, color: HudStyle.gold),
        ]),
      );
      if (place == null) return row;
      // A goal about a place shows it, as in a great battle.
      final name = context.t('campaign:$id.goal.${g.id}');
      return Semantics(
        button: true,
        label: context.t(holds ? 'campaign:goalDone' : 'campaign:goalOpen', args: {'goal': name}),
        onTap: () => widget.onLookAt!(place),
        excludeSemantics: true,
        child: InkWell(
          key: ValueKey('mission-goal-${g.id}'),
          onTap: () => widget.onLookAt!(place),
          child: ConstrainedBox(constraints: const BoxConstraints(minHeight: ActPanel.row), child: Center(child: row)),
        ),
      );
    }

    return Container(
      key: const ValueKey('mission-goals'),
      width: 250,
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 10),
      decoration: HudStyle.box(),
      child: ScrollHint(
          strip: true,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
              child: Text(context.t('campaign:$id.title'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: ActPanel.titleScaler(context),
                  style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w600, fontSize: 14))),
          IconButton(
            key: const ValueKey('mission-goals-close'),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.expand_less, size: 18, color: HudStyle.muted),
            onPressed: () {
              setState(() => _open = false);
              const GoalsOpened(false).dispatch(context);
            },
          ),
        ]),
        if (objectives.stages.length > 1)
          Text(
              context.t('campaign:part',
                  args: {'number': objectives.stages.indexOf(stage) + 1, 'total': objectives.stages.length}),
              key: const ValueKey('mission-part'),
              style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
        for (final g in stage.goals) goal(g, bonus: false),
        for (final q in GroupQuota.of(view)) QuotaLine(mission: id, quota: q, onLookAt: widget.onLookAt),
        for (final g in objectives.stars) goal(g, bonus: true),
        Padding(padding: const EdgeInsets.only(top: 8), child: LoseBlock(id)),
        if (objectives.roundLimit != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(context.t('campaign:roundLimit', args: {'round': state.turn, 'limit': objectives.roundLimit!}),
                style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(context.t('campaign:$id.hint.${hint.id}'),
                style: const TextStyle(color: HudStyle.text, fontSize: 12, fontStyle: FontStyle.italic)),
          ),
      ])),
    );
  }
}
