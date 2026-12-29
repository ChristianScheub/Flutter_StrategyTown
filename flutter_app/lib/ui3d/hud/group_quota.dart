// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/engine_texts.dart';
import '../../l10n/app_texts.dart';
import 'hud_style.dart';

/// "At least [min] of the group [tag]": a defeat condition of the mission about units it names (see
/// [Objectives.named]), counted for the player. All numbers come from the conditions of the mission.
class GroupQuota {
  final String tag;
  final int min;

  /// The living units of the group, and how many there were.
  final List<Unit> units;
  final int total;

  /// How many an open goal of this part wants in an area, and how many are there (null: no goal asks).
  final int? need, there;

  const GroupQuota({required this.tag, required this.min, required this.units, required this.total, this.need, this.there});

  int get left => units.length;

  /// One more loss loses the mission.
  bool get lastOne => left <= min;

  /// The quotas that count right now.
  static List<GroupQuota> of(ObjectiveView view) {
    final id = view.state.scenario!.id;
    final objectives = ObjectiveLibrary.of(id);
    final out = <GroupQuota>[];
    for (final condition in objectives.defeat) {
      final (tag, min) = _floorOf(condition, view) ?? (null, 0);
      // (a floor of one is no count: the unit is simply needed)
      if (tag == null || min < 2 || !objectives.named.contains(tag)) continue;
      final ids = view.progress.tags[tag]?.toSet() ?? const <String>{};
      if (ids.isEmpty) continue;
      final units = [for (final u in view.state.units) if (ids.contains(u.id)) u];
      final wanted = [
        for (final g in objectives.stages.firstWhere((s) => s.id == view.progress.stage).goals)
          if (!g.when.holds(view)) ?_areaOf(g.when, tag),
      ].firstOrNull;
      out.add(GroupQuota(
        tag: tag,
        min: min,
        units: units,
        total: ids.length,
        need: wanted?.min,
        there: wanted == null ? null : units.where((u) => wanted.area.contains(u.position)).length,
      ));
    }
    return out;
  }

  /// The group and the number below which [condition] loses; with further terms, only while they hold.
  static (String, int)? _floorOf(Condition condition, ObjectiveView view) => switch (condition) {
        Not(of: GroupLeft(:final groups, :final min)) when groups.length == 1 => (groups.first, min),
        GroupBroken(:final groups, :final fewerThan) when groups.length == 1 => (groups.first, fewerThan),
        AllOf(:final of) => () {
            final floors = [for (final c in of) ?_floorOf(c, view)];
            final others = of.where((c) => _floorOf(c, view) == null);
            return floors.length == 1 && others.every((c) => c.holds(view)) ? floors.first : null;
          }(),
        _ => null,
      };

  static GroupIn? _areaOf(Condition condition, String tag) => switch (condition) {
        final GroupIn c when c.groups.contains(tag) => c,
        AllOf(:final of) || AnyOf(:final of) => of.map((c) => _areaOf(c, tag)).nonNulls.firstOrNull,
        _ => null,
      };

  /// The name of the group, as the mission calls it.
  String nameIn(BuildContext? context, String mission) => namedText(
      context, 'campaign:$mission.unit.$tag', units.firstOrNull?.type.nameIn(context, count: 2) ?? '',
      count: 2);
}

const _cardPrefix = 'quota-';

/// The group a card of [missionNotices] is about, or null for a card of the mission's own.
String? quotaOfNotice(Notice notice) => notice.id.startsWith(_cardPrefix) ? notice.id.substring(_cardPrefix.length) : null;

/// The cards of the mission [id]: its own, and one for each named group of which no further unit may be lost. A great
/// battle has none of these: the count stands in its folded panel.
List<Notice> missionNotices(String id) {
  final objectives = ObjectiveLibrary.of(id);
  return [
    ...objectives.notices,
    if (objectives.battle == null)
      for (final tag in objectives.named) Notice('$_cardPrefix$tag', _NoneToSpare(tag)),
  ];
}

/// A unit of the group [tag] has been lost and not one more may follow.
final class _NoneToSpare implements Condition {
  const _NoneToSpare(this.tag);
  final String tag;

  @override
  bool holds(ObjectiveView view) => GroupQuota.of(view).any((q) => q.tag == tag && q.left == q.min && q.left < q.total);
}

/// The count of one [GroupQuota] in a goals panel. A tap shows the next unit of the group.
class QuotaLine extends StatefulWidget {
  final String mission;
  final GroupQuota quota;
  final void Function(Position)? onLookAt;

  /// Both numbers in one line (the folded panel of a great battle).
  final bool compact;

  const QuotaLine({super.key, required this.mission, required this.quota, this.onLookAt, this.compact = false});

  @override
  State<QuotaLine> createState() => _QuotaLineState();
}

class _QuotaLineState extends State<QuotaLine> {
  int _next = 0;

  @override
  Widget build(BuildContext context) {
    final q = widget.quota;
    final left = context.t('campaign:quotaLeft', args: {'name': q.nameIn(context, widget.mission), 'left': q.left, 'min': q.min});
    final there = q.need == null ? null : context.t('campaign:quotaAt', args: {'have': q.there!, 'need': q.need!});
    final text = [left, ?there].join(widget.compact ? ' · ' : '\n');
    final look = widget.onLookAt == null || q.units.isEmpty
        ? null
        : () => widget.onLookAt!(q.units[_next++ % q.units.length].position);
    final color = q.lastOne ? HudStyle.bad : HudStyle.text;
    return Semantics(
      button: look != null,
      label: text,
      onTap: look,
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('quota-${q.tag}'),
        onTap: look,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: widget.compact ? 12 : 0, vertical: 4),
            child: Row(children: [
              Icon(q.lastOne ? Icons.warning_amber : Icons.groups_outlined, size: 18, color: q.lastOne ? HudStyle.bad : HudStyle.muted),
              const SizedBox(width: 8),
              Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 13))),
              if (look != null) const Icon(Icons.my_location, size: 16, color: HudStyle.gold),
            ]),
          ),
        ),
      ),
    );
  }
}
