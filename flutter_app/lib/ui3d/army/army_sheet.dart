// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../utils/unit_names.dart';
import '../hud/hud_style.dart';
import '../hud/rank_widgets.dart';
import 'army_overview.dart';

/// A march as the overview lists it.
class MarchRow {
  final String group;

  /// "33 Knights + 2 Archers".
  final String name;
  final Position goal;

  /// Turns until arrival (null: unknown).
  final int? turnsLeft;

  /// Why it waits for the player (null: it walks on).
  final String? stopped;

  const MarchRow(this.group, this.name, this.goal, {this.turnsLeft, this.stopped});
}

/// A wall plan as the overview lists it.
class WallRow {
  final String unitId;
  final int built;
  final int total;
  final Position at;
  final bool dam;
  const WallRow(this.unitId, this.built, this.total, this.at, {this.dam = false});
}

/// The army overview: what needs the player and what is fine, with the
/// standing orders and the reminder switches. Nothing in it asks to confirm
/// single units.
/// The strength on both sides of a front: the same measure as the military
/// statistics, for the units there and the enemies that can hit them. Facts,
/// no advice.
class StrengthBar extends StatelessWidget {
  final (int, int, int) strength;

  const StrengthBar({super.key, required this.strength});

  @override
  Widget build(BuildContext context) {
    final (mine, theirs, towers) = strength;
    final total = mine + theirs;
    final share = total == 0 ? 0.5 : mine / total;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, key: const ValueKey('strengthBar'), children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: SizedBox(
          height: 6,
          child: Row(children: [
            Expanded(flex: (share * 1000).round().clamp(1, 999), child: const ColoredBox(color: HudStyle.own)),
            Expanded(flex: ((1 - share) * 1000).round().clamp(1, 999), child: const ColoredBox(color: HudStyle.bad)),
          ]),
        ),
      ),
      const SizedBox(height: 2),
      Text('Strength: yours $mine · theirs nearby $theirs${towers > 0 ? ' + $towers ${towers == 1 ? 'tower' : 'towers'}' : ''}',
          style: const TextStyle(color: HudStyle.text, fontSize: 11.5)),
    ]);
  }
}

class ArmyOverviewSheet extends StatefulWidget {
  final ArmyOverview overview;
  final int round;

  final List<MarchRow> marches;

  /// Units harvesting automatically, by resource.
  final Map<ResourceType, int> harvest;
  final List<WallRow> walls;

  /// Units on their way to build something ("Send to…" and build).
  final int sentToBuild;

  final ArmyReminders reminders;
  final ValueChanged<ArmyReminders> onReminders;

  /// Look at a need (index into [ArmyOverview.needs]).
  final ValueChanged<int> onNeed;

  /// Look at a place, or choose where its units march.
  final ValueChanged<ArmyPlace> onPlace;
  final ValueChanged<ArmyPlace> onSendPlace;

  /// Look at a march, end it, or end all.
  final ValueChanged<MarchRow> onMarch;
  final ValueChanged<String> onCancelMarch;
  final VoidCallback onCancelAllMarches;

  final ValueChanged<ResourceType> onStopHarvest;
  final ValueChanged<String> onStopWall;

  /// Send the nearest free fighter to an empty city (null: not offered).
  final ValueChanged<ArmyNeed>? onGuard;

  /// Look at the garrison (the first city).
  final VoidCallback? onGarrison;
  final VoidCallback onClose;

  /// The army by rank (null: not shown) and the way to the mastery panel.
  final ArmyRanks? ranks;
  final VoidCallback? onMastery;

  const ArmyOverviewSheet({
    super.key,
    required this.overview,
    required this.round,
    required this.marches,
    required this.harvest,
    required this.walls,
    required this.sentToBuild,
    required this.reminders,
    required this.onReminders,
    required this.onNeed,
    required this.onPlace,
    required this.onSendPlace,
    required this.onMarch,
    required this.onCancelMarch,
    required this.onCancelAllMarches,
    required this.onStopHarvest,
    required this.onStopWall,
    required this.onClose,
    this.onGarrison,
    this.onGuard,
    this.ranks,
    this.onMastery,
  });

  @override
  State<ArmyOverviewSheet> createState() => _ArmyOverviewSheetState();
}

enum _Open { none, busy, ready }

class _ArmyOverviewSheetState extends State<ArmyOverviewSheet> {
  _Open _open = _Open.none;

  void _toggle(_Open which) => setState(() => _open = _open == which ? _Open.none : which);

  @override
  Widget build(BuildContext context) {
    final o = widget.overview;
    final needs = o.needs;
    final fine = o.garrison.length + o.busy + (o.readyIsNeed ? 0 : o.readyCount);
    final ready = _readyRow(o);
    return Container(
      key: const Key('armyOverview'),
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8, maxWidth: 620),
      decoration: HudStyle.box(radius: 18, color: HudStyle.panelSolid),
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 10),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: const Color(0x55FFFFFF), borderRadius: BorderRadius.circular(2))),
        ),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Army overview',
                  style: TextStyle(color: HudStyle.text, fontSize: 18, fontWeight: FontWeight.w700)),
              Text(
                  'Round ${widget.round} · ${o.total} ${o.total == 1 ? 'unit' : 'units'}'
                  '${o.atWar ? '' : ' · peace'}',
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
            ]),
          ),
          IconButton(tooltip: 'Close', onPressed: widget.onClose, icon: const Icon(Icons.close, color: HudStyle.muted)),
        ]),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(right: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _section('Needs you · ${needs.length}'),
              if (needs.isEmpty)
                _box(
                  border: HudStyle.good.withValues(alpha: 0.5),
                  child: const Text('Nothing needs you. End the turn whenever you like.',
                      key: Key('nothingNeedsYou'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: HudStyle.good, fontSize: 13.5)),
                ),
              for (final (i, n) in needs.indexed)
                if (n.kind == ArmyNeedKind.readyField)
                  ready
                else
                  _row(
                    key: ValueKey('need-$i'),
                    icon: _needIcon(n.kind),
                    tone: n.kind == ArmyNeedKind.front || n.kind == ArmyNeedKind.march || n.kind == ArmyNeedKind.cityEmpty
                        ? _Tone.bad
                        : _Tone.attention,
                    title: n.title,
                    detail: n.detail,
                    below: n.strength == null ? null : StrengthBar(strength: n.strength!),
                    action: n.kind == ArmyNeedKind.cityEmpty && n.guardId != null && widget.onGuard != null
                        ? Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilledButton.icon(
                            key: ValueKey('guard-$i'),
                            onPressed: () => widget.onGuard!(n),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, HudStyle.touch),
                              backgroundColor: HudStyle.gold,
                              foregroundColor: const Color(0xFF1B1408),
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                            ),
                            icon: const Icon(Icons.shield, size: 18),
                            label: const Text('Send guard', style: TextStyle(fontWeight: FontWeight.w700))))
                        : null,
                    onTap: () => widget.onNeed(i),
                  ),
              _section('All fine · $fine', trailing: 'no action needed'),
              // No "Garrison 0" under All fine: an empty city is a need above.
              if (o.garrison.isNotEmpty)
              _row(
                key: const ValueKey('garrison'),
                icon: Icons.shield_outlined,
                title: 'Garrison',
                detail: [
                  'In or within ${ArmyOverview.garrisonRange} tiles of your cities',
                  if (o.garrisonNew > 0) '${o.garrisonNew} new this round',
                  if (o.garrisonShips > 0) '${o.garrisonShips} ${o.garrisonShips == 1 ? 'ship' : 'ships'} in port',
                ].join(' · '),
                count: o.garrison.length,
                onTap: widget.onGarrison,
              ),
              _row(
                key: const ValueKey('busy'),
                icon: Icons.settings_outlined,
                title: 'Busy',
                detail: o.busy == 0
                    ? 'No standing orders'
                    : '${o.harvesting} harvesting · ${o.building} building · ${o.marching} marching',
                count: o.busy,
                // Marches are listed inside even when no unit counts as busy.
                inert: o.busy == 0 && widget.marches.isEmpty,
                open: _open == _Open.busy,
                onTap: () => _toggle(_Open.busy),
              ),
              if (_open == _Open.busy) _busyDetail(),
              if (!o.readyIsNeed) ready,
              if (widget.ranks case final ranks? when ranks.total.total > 0) ...[
                _section('Ranks'),
                RankSummary(title: 'Your army', counts: ranks.total),
                for (final g in ArmyGroup.values)
                  if ((ranks.byGroup[g]?.total ?? 0) > 0)
                    Padding(
                      key: ValueKey('rank-group-${g.name}'),
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(children: [
                        SizedBox(width: 92, child: Text(g.label, style: const TextStyle(color: HudStyle.text, fontSize: 13.5))),
                        Expanded(child: _RankBar(ranks.byGroup[g]!)),
                        const SizedBox(width: 8),
                        Text('${ranks.byGroup[g]!.total}', style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
                      ]),
                    ),
                if (widget.onMastery != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: OutlinedButton.icon(
                      key: const ValueKey('armyMastery'),
                      onPressed: widget.onMastery,
                      icon: const Icon(Icons.shield, size: 18, color: HudStyle.gold),
                      label: const Text('Military mastery'),
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
                    ),
                  ),
              ],
              _section('Remind me about'),
              _reminders(),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Row(children: [
            Expanded(child: OutlinedButton(onPressed: widget.onClose, child: const Text('Close'))),
            if (needs.isNotEmpty) ...[
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  key: const Key('goToFirstNeed'),
                  onPressed: () => widget.onNeed(0),
                  child: Text('Go to first (1 of ${needs.length})'),
                ),
              ),
            ],
          ]),
        ),
      ]),
    );
  }

  Widget _readyRow(ArmyOverview o) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _row(
          key: const ValueKey('ready'),
          icon: Icons.pause_circle_outline,
          tone: o.readyIsNeed ? _Tone.attention : _Tone.plain,
          title: 'Ready, no task',
          detail: o.readyCount == 0 ? 'None in the field' : 'In the field, no enemy near',
          count: o.readyCount,
          open: _open == _Open.ready,
          onTap: o.ready.isEmpty ? null : () => _toggle(_Open.ready),
        ),
        if (_open == _Open.ready)
          _indent([
            for (final p in o.ready)
              _row(
                key: ValueKey('place-${p.center}'),
                title: p.label,
                detail: armyName(p.units),
                count: p.units.length,
                onTap: () => widget.onPlace(p),
                action: TextButton(
                  key: ValueKey('send-${p.center}'),
                  onPressed: p.units.any((u) => !u.isAir) ? () => widget.onSendPlace(p) : null,
                  child: const Text('Send to…'),
                ),
              ),
          ]),
      ]);

  Widget _busyDetail() {
    final marches = widget.marches;
    final walls = widget.walls;
    final harvest = widget.harvest.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value - a.value);
    return _indent([
      _section('Marching · ${marches.length} ${marches.length == 1 ? 'order' : 'orders'}',
          action: marches.isEmpty
              ? null
              : TextButton(
                  key: const Key('stopAllMarches'),
                  onPressed: _confirmStopAll,
                  style: TextButton.styleFrom(foregroundColor: HudStyle.bad),
                  child: const Text('Stop all marches…', maxLines: 1, overflow: TextOverflow.ellipsis),
                )),
      if (marches.isEmpty) _hint('No marches. Select a troop and tap a tile beyond its reach.'),
      for (final m in marches)
        _row(
          key: ValueKey('march-${m.group}'),
          icon: m.stopped != null ? Icons.sports_martial_arts : Icons.east,
          tone: m.stopped != null ? _Tone.bad : _Tone.plain,
          title: m.name,
          detail: m.stopped != null
              ? 'Stopped: ${m.stopped} · waits for you'
              : 'To ${tileText(m.goal)}${m.turnsLeft == null ? '' : ' · ${_turns(m.turnsLeft!)} left'}',
          onTap: () => widget.onMarch(m),
          action: _cancel('Stop this march', () => widget.onCancelMarch(m.group), ValueKey('cancel-${m.group}')),
        ),
      if (harvest.isNotEmpty) _section('Harvesting · ${harvest.fold<int>(0, (n, e) => n + e.value)}'),
      for (final e in harvest)
        _row(
          key: ValueKey('harvest-${e.key.name}'),
          icon: Icons.agriculture_outlined,
          title: 'Auto harvest ${e.key.name}',
          detail: '${e.value} ${e.value == 1 ? 'unit' : 'units'}',
          action: _cancel('Stop harvesting ${e.key.name}', () => widget.onStopHarvest(e.key),
              ValueKey('stopHarvest-${e.key.name}')),
        ),
      if (walls.isNotEmpty || widget.sentToBuild > 0) _section('Building · ${walls.length + widget.sentToBuild}'),
      for (final w in walls)
        _row(
          key: ValueKey('wall-${w.unitId}'),
          icon: Icons.fort_outlined,
          title: '${w.dam ? 'Dam' : 'Wall'} plan near ${tileText(w.at)}',
          detail: '${w.built} of ${w.total} ${w.dam ? 'stretches' : 'walls'} built',
          action: _cancel('Stop this ${w.dam ? 'dam' : 'wall'} plan', () => widget.onStopWall(w.unitId), ValueKey('stopWall-${w.unitId}')),
        ),
      if (widget.sentToBuild > 0)
        _row(
          icon: Icons.construction_outlined,
          title: 'On the way to build',
          detail: '${widget.sentToBuild} ${widget.sentToBuild == 1 ? 'unit' : 'units'} · change them in their panel',
        ),
    ]);
  }

  Future<void> _confirmStopAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Stop all marches?'),
        content: Text('${widget.marches.length} ${widget.marches.length == 1 ? 'march stops' : 'marches stop'}. '
            'The units stay where they are.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep marching')),
          TextButton(
            key: const Key('confirmStopAll'),
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: HudStyle.bad),
            child: const Text('Stop all'),
          ),
        ],
      ),
    );
    if (ok ?? false) widget.onCancelAllMarches();
  }

  Widget _reminders() {
    final r = widget.reminders;
    Widget sw(String label, bool value, ValueChanged<bool>? onChanged, Key key) => _box(
          padding: const EdgeInsets.only(left: 10),
          child: Row(children: [
            Expanded(
                child: Text(label,
                    style: TextStyle(color: onChanged == null ? HudStyle.muted : HudStyle.text, fontSize: 12.5))),
            Switch(key: key, value: value, onChanged: onChanged),
          ]),
        );
    final items = [
      sw('Idle workers', r.idleWorkers, (v) => widget.onReminders(r.copyWith(idleWorkers: v)),
          const Key('remindIdleWorkers')),
      sw('New troops', r.newTroops, (v) => widget.onReminders(r.copyWith(newTroops: v)), const Key('remindNewTroops')),
      sw('Ready units in the field', r.readyField, (v) => widget.onReminders(r.copyWith(readyField: v)),
          const Key('remindReadyField')),
      sw('Upgradeable units', r.upgradeable, (v) => widget.onReminders(r.copyWith(upgradeable: v)),
          const Key('remindUpgradeable')),
      // Always on: a march never waits unseen.
      Tooltip(
          message: 'Always on: a stopped march waits for you',
          child: sw('Stopped marches', true, null, const Key('remindStoppedMarches'))),
    ];
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 300) return Column(children: items);
      return Column(children: [
        Row(children: [Expanded(child: items[0]), const SizedBox(width: 6), Expanded(child: items[1])]),
        Row(children: [Expanded(child: items[2]), const SizedBox(width: 6), Expanded(child: items[3])]),
        Row(children: [Expanded(child: items[4]), const SizedBox(width: 6), const Expanded(child: SizedBox())]),
      ]);
    });
  }

  // Pieces --------------------------------------------------------------------

  static String _turns(int n) => '$n ${n == 1 ? 'turn' : 'turns'}';

  static IconData _needIcon(ArmyNeedKind kind) => switch (kind) {
        ArmyNeedKind.cityEmpty => Icons.location_city,
        ArmyNeedKind.front => Icons.sports_martial_arts,
        ArmyNeedKind.march => Icons.front_hand_outlined,
        ArmyNeedKind.idleWorkers => Icons.handyman_outlined,
        ArmyNeedKind.newTroops => Icons.flag_outlined,
        ArmyNeedKind.readyField => Icons.pause_circle_outline,
        ArmyNeedKind.upgradeable => Icons.upgrade,
      };

  Widget _section(String text, {String? trailing, Widget? action}) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 2),
        child: Row(children: [
          Expanded(
              child: Text(text.toUpperCase(),
                  style: const TextStyle(color: HudStyle.muted, fontSize: 11.5, letterSpacing: 0.9))),
          if (trailing != null) Text(trailing, style: const TextStyle(color: HudStyle.muted, fontSize: 11.5)),
          if (action != null) Flexible(child: action),
        ]),
      );

  Widget _hint(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(text, style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
      );

  Widget _indent(List<Widget> children) => Container(
        margin: const EdgeInsets.only(left: 14, top: 2),
        padding: const EdgeInsets.only(left: 10),
        decoration: const BoxDecoration(border: Border(left: BorderSide(color: Color(0x40FFFFFF), width: 2))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );

  Widget _cancel(String tooltip, VoidCallback onPressed, Key key) => IconButton(
        key: key,
        tooltip: tooltip,
        onPressed: onPressed,
        icon: const Icon(Icons.close, size: 20, color: HudStyle.muted),
      );

  Widget _box({required Widget child, Color? border, EdgeInsetsGeometry? padding}) => Container(
        margin: const EdgeInsets.only(top: 6),
        constraints: const BoxConstraints(minHeight: HudStyle.touch),
        padding: padding ?? const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border ?? const Color(0x26FFFFFF)),
        ),
        child: child,
      );

  Widget _row({
    Key? key,
    IconData? icon,
    _Tone tone = _Tone.plain,
    required String title,
    required String detail,
    int? count,
    bool? open,
    VoidCallback? onTap,
    Widget? action,
    Widget? below,
    bool? inert,
  }) {
    // An empty group has nothing to open or go to: no arrow, no tap, a muted
    // 0 ([inert] says so where the count alone does not tell).
    final empty = inert ?? count == 0;
    if (empty) onTap = null;
    final (fill, rim) = switch (tone) {
      _Tone.bad => (const Color(0x332A0F14), HudStyle.bad.withValues(alpha: 0.6)),
      _Tone.attention => (const Color(0x332A220F), HudStyle.gold.withValues(alpha: 0.6)),
      _Tone.plain => (const Color(0x14FFFFFF), const Color(0x26FFFFFF)),
    };
    return Padding(
      key: key,
      padding: const EdgeInsets.only(top: 6),
      child: Material(
        color: fill,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: rim)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: HudStyle.touch + 4),
            child: Padding(
              padding: EdgeInsets.fromLTRB(10, 6, action == null ? 8 : 0, 6),
              child: Row(children: [
                if (icon != null) ...[
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(color: const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(8)),
                    child: Icon(icon,
                        size: 17,
                        color: switch (tone) {
                          _Tone.bad => HudStyle.bad,
                          _Tone.attention => HudStyle.gold,
                          _Tone.plain => HudStyle.text,
                        }),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title,
                        style: const TextStyle(color: HudStyle.text, fontSize: 14, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 1),
                    Text(detail, style: const TextStyle(color: HudStyle.muted, fontSize: 11.5)),
                    if (below != null) ...[const SizedBox(height: 4), below],
                  ]),
                ),
                if (count != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text('$count',
                        style: TextStyle(
                            color: empty ? HudStyle.muted : HudStyle.text,
                            fontSize: 15,
                            fontWeight: empty ? FontWeight.w400 : FontWeight.w700)),
                  ),
                if (empty)
                  const SizedBox(width: 24)
                else if (open != null)
                  Icon(open ? Icons.expand_less : Icons.expand_more, color: HudStyle.muted)
                else if (onTap != null && action == null)
                  const Icon(Icons.chevron_right, color: HudStyle.muted),
                if (action != null) action,
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

enum _Tone { plain, attention, bad }

/// A thin bar of one group's ranks.
class _RankBar extends StatelessWidget {
  final RankCounts counts;
  const _RankBar(this.counts);

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: SizedBox(
          height: 8,
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final r in UnitRank.values)
              if (counts.of(r) > 0) Expanded(flex: counts.of(r), child: ColoredBox(color: rankColor(r))),
          ]),
        ),
      );
}
