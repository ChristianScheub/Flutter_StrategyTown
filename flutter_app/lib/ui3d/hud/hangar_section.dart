// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import 'edge_fade.dart';
import 'hud_style.dart';
import 'model_icon.dart';

/// "Base: airfield · radius 12" for an aircraft, or what it lacks.
String airBaseLine(BuildContext context, GameState state, Unit unit) {
  if (AirBases.airfieldAt(state, unit.ownerID, unit.position) != null) {
    return context.t('air:base',
        args: {'base': BuildingType.airfield.nameIn(context), 'range': AirFlight.radiusOf(state, unit)});
  }
  final carrier = AirBases.carrierAt(state, unit.ownerID, unit.position);
  return carrier == null
      ? context.t('air:noBaseBuild')
      : context.t('air:base', args: {'base': carrier.type.nameIn(context), 'range': AirFlight.radiusOf(state, unit)});
}

/// The aircraft of one base in its card (concept air force 6.4): the types that stand there, how many of each take the
/// order, and the orders they can be given.
class HangarSection extends StatefulWidget {
  final GameState state;

  /// The tile of the own airfield or carrier.
  final Position base;

  /// The type chosen first (the player came to it by one of its aircraft).
  final UnitType? initialType;

  /// The aircraft that explore by themselves.
  final Set<String> exploring;

  /// An order for the aircraft [ids]: the screen asks for the target.
  final void Function(AirOrder order, List<String> ids) onOrder;

  /// The card of one aircraft (its values, to upgrade or disband it).
  final void Function(String unitId) onUnit;

  /// Sends the carrier under the hangar to another tile (null: the base is no carrier of one's own that can move).
  final VoidCallback? onMove;

  const HangarSection(
      {super.key, required this.state, required this.base, this.initialType, this.exploring = const {}, required this.onOrder, required this.onUnit, this.onBuild, this.onMove});

  /// The orders the screens offer so far.
  /// Shows what the base can train (none: it cannot, or has no free seat).
  final VoidCallback? onBuild;

  static const offered = [
    AirOrder.attack,
    AirOrder.jump,
    AirOrder.airlift,
    AirOrder.scout,
    AirOrder.patrol,
    AirOrder.relocate,
  ];

  @override
  State<HangarSection> createState() => _HangarSectionState();
}

class _HangarSectionState extends State<HangarSection> {
  UnitType? _type;

  /// How many of the chosen type take the order (null: all that can fly).
  int? _count;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state, me = state.currentPlayerId;
    final all = AirBases.aircraftAt(state, me, widget.base);
    final seats = AirBases.seatsAt(state, me, widget.base);
    final kinds = <UnitType, List<Unit>>{};
    for (final u in all) {
      (kinds[u.type] ??= []).add(u);
    }
    final type = kinds.containsKey(_type) ? _type : (kinds.length == 1 ? kinds.keys.first : null);
    final ready = type == null
        ? const <Unit>[]
        : [for (final u in kinds[type]!) if (_ready(state, u)) u];
    final count = (_count ?? ready.length).clamp(ready.isEmpty ? 0 : 1, ready.length);
    final title = Text(context.t('air:hangar', args: {'used': all.length, 'seats': seats}),
        style: const TextStyle(color: HudStyle.text, fontSize: 13, fontWeight: FontWeight.w700));
    final low = MediaQuery.sizeOf(context).height < 500;
    // Low and with very large text the chosen type and the orders must still be read: fewer words, no title.
    final short = low && MediaQuery.textScalerOf(context).scale(10) > 15;
    // On a small phone upright every row counts: "Build" stands beside the order, as its icon.
    final tight = !low && MediaQuery.sizeOf(context).height < 700 && all.isNotEmpty;
    final terse = short || tight;
    // (very low and large: the chosen one comes first, so that it is whole)
    final List<MapEntry<UnitType, List<Unit>>> entries = [
      ...kinds.entries.where((e) => !short || e.key == type),
      if (short) ...kinds.entries.where((e) => e.key != type),
    ];
    final chips = [
      for (final MapEntry(key: kind, value: list) in entries)
        Padding(
          padding: const EdgeInsets.only(right: 6),
          // A second tap on the chosen type opens the card of one of them.
          child: _chip(context, kind, list.where((u) => _ready(state, u)).length, list.length, kind == type,
              exploring: list.where((u) => widget.exploring.contains(u.id)).length,
              onDetails: () => widget.onUnit((list.where((u) => _ready(state, u)).firstOrNull ?? list.first).id)),
        ),
    ];
    final build = widget.onBuild == null
        ? null
        : terse
            ? IconButton(
                key: const ValueKey('air-build'),
                tooltip: context.t('air:build'),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: widget.onBuild,
                icon: const Icon(Icons.add_circle_outline_rounded, color: HudStyle.gold))
            : OutlinedButton.icon(
                key: const ValueKey('air-build'),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(64, 48),
                    foregroundColor: HudStyle.gold,
                    side: const BorderSide(color: HudStyle.rim)),
                onPressed: widget.onBuild,
                icon: const Icon(Icons.add_rounded),
                label: Text(context.t('air:build')));
    final squad = <Widget>[
      if (type != null && ready.length > 1)
        Row(mainAxisSize: MainAxisSize.min, children: [
          _step(context, Icons.remove, count > 1 ? () => setState(() => _count = count - 1) : null, 'air:fewer'),
          Text(terse ? '$count' : context.t('air:squad', args: {'count': count}),
              key: const ValueKey('squad'), style: const TextStyle(color: HudStyle.text, fontSize: 13)),
          _step(context, Icons.add, count < ready.length ? () => setState(() => _count = count + 1) : null, 'air:more'),
        ]),
    ];
    final orders = <Widget>[
      if (type != null && ready.isEmpty)
        Text(context.t('air:flown'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5))
      else if (type != null)
        for (final order in HangarSection.offered)
          if (kinds[type]!.first.spec.airOrders.contains(order) &&
              (order != AirOrder.jump || _aboard(state, ready.take(count))))
            FilledButton(
              key: ValueKey('air-${order.name}'),
              style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
              // (a jump is flown by a plane that has paratroopers aboard)
              onPressed: () => widget.onOrder(order, [
                for (final u in ready.take(count))
                  if (order != AirOrder.jump || _aboard(state, [u])) u.id,
              ]),
              child: Text(context.t('air:order.${order.name}')),
            ),
    ];
    final move = widget.onMove == null
        ? null
        : FilledButton(
            key: const ValueKey('air-move'),
            style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
            onPressed: widget.onMove,
            child: Text(context.t('air:move')));
    final actions = [...squad, ...orders, ?move, ?build];
    final empty = Text(context.t('air:empty'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5));
    Widget sideways(List<Widget> children) => EdgeFadeRow(
        builder: (controller) => SingleChildScrollView(
            controller: controller, scrollDirection: Axis.horizontal, child: Row(children: children)));
    // Sideways on a phone: the types with how many fly, and the orders under them, over the whole width. With very
    // large text there is height for one row only.
    if (low) {
      final types = sideways([
        if (!short) Padding(padding: const EdgeInsets.only(right: 8), child: title),
        if (all.isEmpty) empty else ...chips,
      ]);
      final commands = _spaced([...orders, ?move, ?build]);
      // (how many fly is never scrolled away: else all of them are sent unnoticed)
      if (short) {
        return Row(key: const ValueKey('hangar'), children: [
          Expanded(child: types),
          ...squad,
          if (commands.isNotEmpty) ...[const SizedBox(width: 6), Flexible(child: sideways(commands))],
        ]);
      }
      return Column(key: const ValueKey('hangar'), mainAxisSize: MainAxisSize.min, children: [
        Row(children: [Expanded(child: types), ...squad]),
        if (commands.isNotEmpty) ...[const SizedBox(height: 4), Align(alignment: Alignment.centerRight, child: sideways(commands))],
      ]);
    }
    return Column(
      key: const ValueKey('hangar'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title,
        const SizedBox(height: 4),
        if (all.isEmpty) empty else sideways(chips),
        if (actions.isNotEmpty) ...[
          const SizedBox(height: 4),
          if (tight)
            sideways(_spaced(actions))
          else ...[
            ...squad,
            Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [...orders, ?move, ?build]),
          ],
        ],
      ],
    );
  }

  static List<Widget> _spaced(List<Widget> widgets) =>
      [for (final (i, w) in widgets.indexed) Padding(padding: EdgeInsets.only(left: i == 0 ? 0 : 6), child: w)];

  /// Whether one of [planes] has paratroopers aboard.
  static bool _aboard(GameState state, Iterable<Unit> planes) => planes.any((p) =>
      (state.cargo[p.id] ?? const <String>[])
          .any((id) => (GameState.unitById(state.units, id)?.spec.dropRange ?? 0) > 1));

  static bool _ready(GameState state, Unit u) => u.actionsLeft > 0 && !state.patrols.any((p) => p.unitId == u.id);

  Widget _step(BuildContext context, IconData icon, VoidCallback? onTap, String label) => IconButton(
      tooltip: context.t(label),
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: onTap,
      icon: Icon(icon, color: onTap == null ? HudStyle.muted : HudStyle.gold));

  Widget _chip(BuildContext context, UnitType kind, int ready, int total, bool chosen,
          {required VoidCallback onDetails, int exploring = 0}) =>
      Semantics(
        button: true,
        selected: chosen,
        child: InkWell(
          key: ValueKey('air-type-${kind.name}'),
          borderRadius: BorderRadius.circular(10),
          onTap: chosen
              ? onDetails
              : () => setState(() {
                    _type = kind;
                    _count = null;
                  }),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: chosen ? const Color(0xFF34425A) : const Color(0xFF263040),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: chosen ? HudStyle.gold : HudStyle.rim, width: chosen ? 2 : 1),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              ModelIcon.unit(kind, size: 32),
              const SizedBox(width: 6),
              Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(kind.nameIn(context), style: const TextStyle(color: HudStyle.text, fontSize: 13)),
                Text(context.t('air:ready', args: {'ready': ready, 'total': total}),
                    style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
                if (exploring > 0)
                  Text(context.t('air:exploring', args: {'count': exploring}),
                      style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
              ]),
              if (chosen && !(MediaQuery.sizeOf(context).height < 500 && MediaQuery.textScalerOf(context).scale(10) > 15)) ...[
                const SizedBox(width: 6),
                Icon(Icons.info_outline_rounded, size: 18, color: HudStyle.gold, semanticLabel: context.t('air:details')),
              ],
            ]),
          ),
        ),
      );
}
