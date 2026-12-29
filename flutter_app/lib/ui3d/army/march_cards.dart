// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../utils/unit_names.dart';
import '../hud/hud_style.dart';
import '../hud/game_hud_3d.dart' show ScrollsItself;
import '../hud/model_icon.dart';
import '../hud/scroll_hint.dart';
import '../hud/troop_panel_3d.dart' show CardButtons;

/// Before a march is given: where to, how long, and who goes along.
class MarchCard extends StatelessWidget with ScrollsItself {
  /// "33 Knights + 2 Archers".
  final String name;
  final UnitType type;
  final int units;

  /// Where the march ends, and whether that is next to the tile tapped (an
  /// enemy building there).
  final Position goal;
  final bool staging;

  /// Turns until arrival and the round it arrives in (null: no route known).
  final int? turns;
  final int? arrives;

  /// The others on the tile that can go along (null: none), whether they do,
  /// and the switch for it.
  final String? others;
  final bool together;
  final ValueChanged<bool>? onTogether;

  /// The players at peace whose land the way leads over, by name (null: no border is in the way): the march starts with the question
  /// of a war on them.
  final String? borders;

  final VoidCallback onMarch;
  final VoidCallback onCancel;

  const MarchCard({
    super.key,
    required this.name,
    required this.type,
    required this.units,
    required this.goal,
    required this.staging,
    required this.turns,
    required this.arrives,
    required this.onMarch,
    required this.onCancel,
    this.others,
    this.together = false,
    this.onTogether,
    this.borders,
    this.attackers,
    this.group = false,
    this.notes = const [],
  });

  /// The march of a gathered group: sideways on a low screen its words stand in two columns, and [notes] says what is
  /// particular about it (who gathers, who stays).
  final bool group;
  final List<String> notes;

  /// How many of the units attack the enemy building there (null: an ordinary march): the card says so.
  final int? attackers;

  @override
  Widget build(BuildContext context) {
    final t = turns;
    final attack = attackers;
    final cancel = OutlinedButton(onPressed: onCancel, child: Text(context.t('common:cancel')));
    final label = context.t(attack == null ? 'marchCards:marchUnits' : 'marchCards:attackUnits', args: {'units': attack ?? units});
    final go = FilledButton.icon(
      key: const Key('marchGo'),
      onPressed: onMarch,
      icon: const Icon(Icons.east, size: 18),
      label: Text(label),
    );
    final size = MediaQuery.sizeOf(context);
    final low = group && size.height < 560;
    final columns = low && size.width >= 600 && MediaQuery.textScalerOf(context).scale(10) <= 13.01;
    final head = Row(children: [
      ModelIcon.unit(type, size: 40),
      const SizedBox(width: 10),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.t(attack == null ? 'marchCards:march' : 'marchCards:attack', args: {'name': name}),
              style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 16.5)),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: context.t('marchCards:toTile', args: {'tile': tileText(goal)})),
              if (t == null)
                TextSpan(text: context.t('marchCards:noRoute'))
              else ...[
                TextSpan(
                    text: context.t('marchCards:turns', count: t),
                    style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w600)),
                if (arrives != null) TextSpan(text: context.t('marchCards:arrivesRound', args: {'round': arrives!})),
              ],
            ]),
            style: const TextStyle(color: HudStyle.muted, fontSize: 12.5),
          ),
        ]),
      ),
    ]);
    final about = <Widget>[
      if (attack != null)
        _Line(Icons.flag_outlined, context.t('marchCards:attackThere'))
      else if (staging)
        _Line(Icons.flag_outlined, context.t('marchCards:staging')),
      if (borders != null)
        _Line(Icons.gpp_maybe, context.t('marchCards:borders', args: {'borders': borders!})),
      for (final note in notes) _Line(Icons.groups_outlined, note),
      if (others != null)
        Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.only(left: 10),
          decoration: BoxDecoration(
            color: const Color(0x14FFFFFF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0x26FFFFFF)),
          ),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.t('marchCards:wholeTile'),
                    style: const TextStyle(color: HudStyle.text, fontSize: 13.5, fontWeight: FontWeight.w600)),
                Text(context.t('marchCards:withOthers', args: {'others': others!}),
                    style: const TextStyle(color: HudStyle.muted, fontSize: 11.5)),
              ]),
            ),
            Switch(key: const Key('marchTogether'), value: together, onChanged: onTogether),
          ]),
        ),
    ];
    final onTheWay = _Line(Icons.front_hand_outlined, context.t(attack == null ? 'marchCards:onTheWay' : 'marchCards:everyRound'));
    return HudPanel(
      key: const Key('marchCard'),
      padding: low ? const EdgeInsets.fromLTRB(12, 6, 10, 8) : const EdgeInsets.fromLTRB(12, 10, 10, 10),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // The words scroll where the screen is low; the buttons stay in view.
        Flexible(
          child: ScrollHint(
            child: columns
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [head, ...about])),
                    const SizedBox(width: 16),
                    Expanded(child: onTheWay),
                  ])
                : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [head, ...about, onTheWay]),
          ),
        ),
        SizedBox(height: low ? 6 : 10),
        CardButtons(cancel: cancel, main: go, labels: [context.t('common:cancel'), label]),
      ]),
    );
  }
}

/// A selected troop that is on a march: where to and how long, or why it
/// stopped and what to do now.
class MarchPanel extends StatelessWidget {
  final String name;
  final UnitType type;
  final Position goal;
  final int? turnsLeft;

  /// The unit kind that sets the pace and its steps a turn (null: one kind).
  final String? pace;

  /// Why the march waits (null: it walks on).
  final String? stopped;

  final VoidCallback onStop;
  final VoidCallback onNewTarget;

  /// While stopped: attack (the troop's normal panel), walk on past these
  /// enemies, or stay here (ends the march).
  final VoidCallback onPlanAttack;
  final VoidCallback onGoOn;
  final VoidCallback onClose;

  const MarchPanel({
    super.key,
    required this.name,
    required this.type,
    required this.goal,
    required this.turnsLeft,
    required this.stopped,
    required this.onStop,
    required this.onNewTarget,
    required this.onPlanAttack,
    required this.onGoOn,
    required this.onClose,
    this.pace,
  });

  @override
  Widget build(BuildContext context) {
    final why = stopped;
    final left = turnsLeft;
    return HudPanel(
      key: const Key('marchPanel'),
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          ModelIcon.unit(type, size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(why == null ? name : context.t('marchCards:marchStopped', args: {'name': name}),
                  style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 16.5)),
              const SizedBox(height: 2),
              Text.rich(
                TextSpan(children: [
                  if (why != null)
                    TextSpan(text: why, style: const TextStyle(color: HudStyle.bad))
                  else ...[
                    TextSpan(
                        text: context.t('marchCards:marching'),
                        style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w600)),
                    TextSpan(
                        text: left == null
                            ? context.t('marchCards:marchingTo', args: {'tile': tileText(goal)})
                            : context.t('marchCards:marchingToLeft', count: left, args: {'tile': tileText(goal)})),
                  ],
                ]),
                style: const TextStyle(color: HudStyle.muted, fontSize: 12.5),
              ),
            ]),
          ),
          IconButton(
            tooltip: context.t('common:close'),
            onPressed: onClose,
            icon: const Icon(Icons.close, color: HudStyle.muted),
          ),
        ]),
        if (why == null && pace != null) _Line(Icons.speed, pace!),
        if (why != null) _Line(Icons.info_outline, context.t('marchCards:goOnHint')),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(right: 4),
          child: why == null
              ? Row(children: [
                  Expanded(
                      child: OutlinedButton(
                          key: const Key('marchStop'), onPressed: onStop, child: Text(context.t('marchCards:stopMarch')))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: OutlinedButton(
                          key: const Key('marchNewTarget'),
                          onPressed: onNewTarget,
                          child: Text(context.t('marchCards:newTarget')))),
                ])
              : Row(children: [
                  Expanded(
                    flex: 4,
                    child: FilledButton(
                      key: const Key('marchPlanAttack'),
                      style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFB23A46), foregroundColor: Colors.white),
                      onPressed: onPlanAttack,
                      child: Text(context.t('marchCards:planAttack')),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                      flex: 3,
                      child: OutlinedButton(
                          key: const Key('marchGoOn'), onPressed: onGoOn, child: Text(context.t('marchCards:goOn')))),
                  const SizedBox(width: 6),
                  Expanded(
                      flex: 3,
                      child: OutlinedButton(
                          key: const Key('marchStay'), onPressed: onStop, child: Text(context.t('marchCards:stay')))),
                ]),
        ),
      ]),
    );
  }
}

class _Line extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Line(this.icon, this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 16, color: HudStyle.muted),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: const TextStyle(color: HudStyle.muted, fontSize: 12))),
        ]),
      );
}

/// The thing that needs the player, shown over the map after "Go to first":
/// what it is, which of how many, and a button to the next one.
class NeedStrip extends StatelessWidget {
  final String title;
  final String detail;
  final bool danger;
  final int index;
  final int count;
  final VoidCallback onNext;
  final VoidCallback onClose;

  const NeedStrip({
    super.key,
    required this.title,
    required this.detail,
    required this.danger,
    required this.index,
    required this.count,
    required this.onNext,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('needStrip'),
        constraints: const BoxConstraints(maxWidth: 520, minHeight: HudStyle.touch),
        padding: const EdgeInsets.only(left: 10),
        decoration: HudStyle.box(color: HudStyle.panelSolid).copyWith(
          border: Border.all(color: (danger ? HudStyle.bad : HudStyle.gold).withValues(alpha: 0.7)),
        ),
        child: Row(children: [
          Icon(danger ? Icons.sports_martial_arts : Icons.flag_outlined,
              size: 18, color: danger ? HudStyle.bad : HudStyle.gold),
          const SizedBox(width: 8),
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: HudStyle.text, fontSize: 13.5, fontWeight: FontWeight.w600)),
              Text(detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: HudStyle.muted, fontSize: 11.5)),
            ]),
          ),
          Text(context.t('marchCards:indexOfCount', args: {'index': index + 1, 'count': count}),
              style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          IconButton(
            key: const Key('needNext'),
            tooltip: HudStyle.withKey(context, context.t('marchCards:next'), 'N'),
            onPressed: count > 1 ? onNext : null,
            icon: const Icon(Icons.chevron_right),
          ),
          IconButton(
            tooltip: context.t('common:close'),
            onPressed: onClose,
            icon: const Icon(Icons.close, size: 18, color: HudStyle.muted),
          ),
        ]),
      );
}
