import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import 'edge_fade.dart';
import 'game_hud_3d.dart' show ScrollsItself;
import 'hud_style.dart';
import 'second_tap_guard.dart';
import 'selection_bar.dart';
import 'model_icon.dart';
import '../../l10n/engine_texts.dart';
import '../../utils/unit_names.dart';

/// The chips for my other things on the tile of the selection: my building
/// there, each kind of my units there (the selected kind with "1 / 2 ›" to
/// step to the next one). Empty when the selection is alone on its tile, or
/// not mine. Units on board a ship are left out.
List<TileStripItem> tileStripItems(
  GameState state,
  ResolvedSelection selection, {
  required void Function(String unitId) onUnit,
  required void Function(String buildingId) onBuilding,
  required void Function(Position at, UnitType type) onKind,
  BuildContext? context,
}) {
  final me = state.currentPlayerId;
  final unit = selection.selectedUnit;
  final building = unit == null ? selection.selectedBuilding : null;
  final at = unit?.position ?? building?.position;
  if (at == null || (unit?.ownerID ?? building!.ownerID) != me || !state.isHumanPlayer(me)) return const [];
  if (unit != null && state.isEmbarked(unit.id)) return const [];
  final here = state.getBuildingAt(at);
  final mine = here != null && here.ownerID == me ? here : null;
  final kinds = <UnitType, List<Unit>>{};
  // Aircraft on their base are one entry, the base: its card lists them.
  final based = AirBases.hasBaseAt(state, me, at);
  var aircraft = 0;
  for (final u in state.units) {
    if (u.ownerID != me || u.position != at || state.isEmbarked(u.id)) continue;
    if (based && AirBases.isBased(u)) {
      aircraft++;
    } else {
      (kinds[u.type] ??= []).add(u);
    }
  }
  final ownKind = unit == null ? null : kinds[unit.type];
  final others = kinds.length - (ownKind == null ? 0 : 1);
  final alone = (mine == null || building != null) && others == 0 && (ownKind == null || ownKind.length < 2);
  // (an airfield with aircraft and nothing else needs no strip: its card shows them)
  final selectedAircraft = unit != null && based && AirBases.isBased(unit);
  if (!selectedAircraft && (alone || (building != null && kinds.isEmpty))) return const [];
  final items = <TileStripItem>[];
  if (mine != null) {
    items.add(TileStripItem(
      key: const ValueKey('strip-building'),
      icon: ModelIcon.building(mine.type, size: 30),
      label: mine.type.nameIn(context),
      selected: building != null,
      onTap: building != null ? null : () => onBuilding(mine.id),
    ));
  }
  if (selectedAircraft) {
    final base = mine != null && mine.type == BuildingType.airfield ? null : AirBases.carrierAt(state, me, at);
    items.add(TileStripItem(
      key: const ValueKey('strip-aircraft'),
      icon: ModelIcon.unit(unit.type, size: 30),
      label: context?.t('air:inHangar', args: {'count': aircraft}) ?? tr('air:inHangar', args: {'count': aircraft}),
      onTap: () => base != null ? onUnit(base.id) : (mine == null ? null : onBuilding(mine.id)),
    ));
  }
  final order = kinds.entries.toList()
    ..sort((a, b) {
      if (a.key == unit?.type) return -1;
      if (b.key == unit?.type) return 1;
      return b.value.length.compareTo(a.value.length);
    });
  for (final MapEntry(key: type, value: list) in order) {
    if (type == unit?.type) {
      final ids = [for (final u in list) u.id]..sort();
      final i = ids.indexOf(unit!.id);
      items.add(TileStripItem(
        key: ValueKey('strip-${type.name}'),
        icon: ModelIcon.unit(type, size: 30),
        label: nameOfUnits(context, state, type, [unit]),
        count: ids.length > 1 ? '${i + 1} / ${ids.length}' : null,
        selected: true,
        onTap: ids.length > 1 ? () => onUnit(ids[(i + 1) % ids.length]) : null,
      ));
    } else {
      items.add(TileStripItem(
        key: ValueKey('strip-${type.name}'),
        icon: ModelIcon.unit(type, size: 30),
        label: list.length == 1
            ? nameOfUnits(context, state, type, list)
            : '${list.length} ${nameOfUnits(context, state, type, list, count: list.length)}',
        onTap: () => onKind(at, type),
      ));
    }
  }
  return items;
}

/// Over the panel of my first city, while I have no units at all (the
/// settler became the city): what to do next. Gone with the first unit.
Widget? firstCityHint(GameState state, ResolvedSelection selection) {
  // The words that stand out are a part of the sentence, so a language can put them where it needs them.
  final hint = tr('tileStripText:trainFarmerFood');
  final strong = tr('tileStripText:trainFarmer');
  final at = hint.indexOf(strong);
  final me = state.currentPlayerId;
  final b = selection.selectedBuilding;
  if (b == null || b.ownerID != me || b.type != BuildingType.cityCenter || !state.isHumanPlayer(me)) return null;
  if (state.units.any((u) => u.ownerID == me)) return null;
  if (state.buildings.where((x) => x.ownerID == me && x.type == BuildingType.cityCenter).length != 1) return null;
  return Align(
    alignment: Alignment.centerLeft,
    child: Container(
      key: const ValueKey('firstCityHint'),
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: HudStyle.panelSolid,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: HudStyle.gold),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.lightbulb_outline_rounded, size: 18, color: HudStyle.gold),
        const SizedBox(width: 8),
        Text.rich(
            TextSpan(children: [
              if (at < 0) TextSpan(text: hint) else ...[
                TextSpan(text: hint.substring(0, at)),
                TextSpan(text: strong, style: const TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: hint.substring(at + strong.length)),
              ],
            ]),
            style: const TextStyle(color: HudStyle.text, fontSize: 14)),
      ]),
    ),
  );
}

/// One of my things on the selected tile, as a chip over the panel.
class TileStripItem {
  final Key key;
  final Widget icon;
  final String label;

  /// "1 / 2" for the selected kind when there are several of it.
  final String? count;
  final bool selected;

  /// Selects it (or, for the selected kind, steps to the next one).
  final VoidCallback? onTap;

  const TileStripItem({
    required this.key,
    required this.icon,
    required this.label,
    this.count,
    this.selected = false,
    this.onTap,
  });
}

/// What else of mine stands on the selected tile (the city, the other kinds
/// of units, the others of the selected kind), in a row over the panel: one
/// tap selects it, no question first.
class TileStrip3D extends StatelessWidget {
  final List<TileStripItem> items;

  const TileStrip3D({super.key, required this.items});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: HudStyle.touch,
        // More chips than fit: the edge fades out with a chevron.
        child: EdgeFadeRow(
          builder: (controller) => SingleChildScrollView(
            key: const ValueKey('tileStrip'),
            controller: controller,
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                _Chip(item: items[i]),
              ],
              const SizedBox(width: 24),
            ]),
          ),
        ),
      );
}

class _Chip extends StatelessWidget {
  final TileStripItem item;

  const _Chip({required this.item});

  @override
  Widget build(BuildContext context) {
    final sel = item.selected;
    return TapTarget(name: item.key, child: Material(
      color: Colors.transparent,
      child: InkWell(
        key: item.key,
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          height: HudStyle.touch,
          padding: EdgeInsets.only(left: 6, right: item.count != null ? 4 : 14),
          decoration: BoxDecoration(
            color: sel ? const Color(0xFF4A3F26) : HudStyle.panelSolid,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
                color: sel ? HudStyle.gold : HudStyle.gold.withValues(alpha: 0.45), width: sel ? 2 : 1),
            boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 2))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox.square(dimension: 32, child: item.icon),
            const SizedBox(width: 4),
            Text(item.label,
                style: const TextStyle(color: HudStyle.text, fontSize: 14, fontWeight: FontWeight.w600)),
            if (item.count != null) ...[
              const SizedBox(width: 8),
              Text(item.count!,
                  style: const TextStyle(color: HudStyle.gold, fontSize: 13, fontWeight: FontWeight.w700)),
              const Icon(Icons.chevron_right_rounded, color: HudStyle.gold, size: 22),
            ],
          ]),
        ),
      ),
    ));
  }
}

/// A screen this low (dp) has no height for the chips and the open tiles of a panel at once.
const double veryFlatHeight = 360;

/// A panel that places the chips of its tile itself on a very flat screen: there its tiles start folded and take the
/// chips' place when asked for.
mixin PlacesStrip on Widget {}

/// The chips of the tile, handed to the panel under it to place (see [PlacesStrip]); or the hint that stands there
/// instead. Both null when there is nothing to show.
class PanelStrip extends InheritedWidget {
  final Widget? chips;
  final Widget? hint;

  const PanelStrip({super.key, this.chips, this.hint, required super.child});

  static PanelStrip? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PanelStrip>();

  @override
  bool updateShouldNotify(PanelStrip old) => true;
}

/// The panel with the strip over it; only the panel scrolls.
class PanelWithStrip extends StatelessWidget with ScrollsItself, TakesVerdict {
  /// The chips of the tile or a hint; null when there is nothing over the panel.
  final Widget? strip;
  final Widget panel;

  const PanelWithStrip({super.key, required this.strip, required this.panel});

  @override
  bool get takesVerdict => switch (panel) { final TakesVerdict p => p.takesVerdict, _ => false };

  @override
  Widget build(BuildContext context) {
    // On a very flat screen the panel places it, with or without one: so it keeps what it has open when chips
    // appear (a unit trained in the city).
    if (MediaQuery.sizeOf(context).height <= veryFlatHeight && panel is PlacesStrip) {
      final chips = strip is TileStrip3D;
      return PanelStrip(chips: chips ? strip : null, hint: chips ? null : strip, child: panel);
    }
    // The same tree with and without a strip: chips that appear while units are trained one after the other must not
    // build the panel anew, which would scroll its tiles back to the start, under the finger.
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // (with the card of an attack open there is no height for the chips)
        if (strip != null && !(HudVerdict.of(context)?.open ?? false)) ...[strip!, const SizedBox(height: 4)],
        Flexible(
            key: const ValueKey('underStrip'),
            child: panel is ScrollsItself ? panel : SingleChildScrollView(child: panel)),
      ],
    );
  }
}
