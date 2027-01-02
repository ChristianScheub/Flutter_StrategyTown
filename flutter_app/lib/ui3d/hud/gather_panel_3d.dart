// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../l10n/app_texts.dart';
import 'game_hud_3d.dart' show ScrollsItself;
import 'hud_style.dart';
import 'second_tap_guard.dart';
import 'scroll_hint.dart';

/// "Add all (+7)": everyone who stands together joins the selection.
class AddAllButton extends StatelessWidget {
  final int count;
  final VoidCallback onTap;

  const AddAllButton({super.key, required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) => TapTarget(name: 'addAll', child: OutlinedButton.icon(
        key: const ValueKey('addAll'),
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: HudStyle.gold,
          backgroundColor: const Color(0x26E3C27E),
          side: BorderSide(color: HudStyle.gold.withValues(alpha: 0.7)),
          minimumSize: const Size(HudStyle.touch, HudStyle.touch),
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
        icon: const Icon(Icons.group_add_rounded, size: 18),
        label: Text(context.t('gather:addAll', args: {'count': count}), style: const TextStyle(fontWeight: FontWeight.w700)),
      ));
}

/// One unit is selected and others stand with it: says how to take them along.
/// Only where the screen is upright with text of an ordinary size; elsewhere
/// "Add all" stands in the unit's own bar (one bar).
class GatherHintRow extends StatelessWidget {
  final int count;
  final VoidCallback onAddAll;

  const GatherHintRow({super.key, required this.count, required this.onAddAll});

  /// Whether there is room for the row on this screen.
  static bool fits(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.height > size.width && MediaQuery.textScalerOf(context).scale(10) <= 13.01;
  }

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('gatherHint'),
        decoration: HudStyle.box(color: HudStyle.panelSolid),
        padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
        margin: const EdgeInsets.only(bottom: 4),
        child: Row(children: [
          Expanded(
            child: Text(context.t('gather:hint'), style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ),
          const SizedBox(width: 8),
          Flexible(child: AddAllButton(count: count, onTap: onAddAll)),
        ]),
      );
}

/// The bar of a group gathered over several tiles or kinds: how many, of
/// which kinds, "Move to the …" and "Add all".
class GatherBar extends StatelessWidget with ScrollsItself {
  final int count;

  /// The kinds and their numbers, "3 Archers · 2 Knights"; null when all are of one kind.
  final String? kinds;

  /// The kind of the units tapped last, for "Move to the …" (null: no such button).
  final String? moveTo;
  final VoidCallback? onMoveTo;

  /// How many more "Add all" would take (0: no button).
  final int addAll;
  final VoidCallback onAddAll;
  final VoidCallback onClose;

  const GatherBar({
    super.key,
    required this.count,
    required this.kinds,
    this.moveTo,
    this.onMoveTo,
    required this.addAll,
    required this.onAddAll,
    required this.onClose,
  });

  /// The German dative plural of a unit's name, as "Zu den … ziehen" says it: an adjective before the noun ends in -en
  /// ("Schweren Panzern"), and the noun takes an n unless it ends in n or s already.
  static String germanDative(String plural) {
    final words = plural.split(' ');
    for (var i = 0; i < words.length; i++) {
      final word = words[i];
      final adds = i < words.length - 1 ? word.endsWith('e') : !word.endsWith('n') && !word.endsWith('s');
      if (adds) words[i] = '${word}n';
    }
    return words.join(' ');
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 560;
        // (with large text a button in one line with the words would break them in the middle)
        final line = wide && MediaQuery.textScalerOf(context).scale(10) <= 13.01;
        final words = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.t('gather:picked', count: count),
                key: const ValueKey('gatherTitle'),
                style: const TextStyle(color: HudStyle.text, fontSize: 15, fontWeight: FontWeight.w800)),
            Text(kinds ?? context.t('gather:tapTarget'),
                style: TextStyle(color: kinds == null ? HudStyle.gold : HudStyle.muted, fontSize: 12.5)),
          ],
        );
        final move = moveTo == null
            ? null
            : OutlinedButton(
                key: const ValueKey('gatherMove'),
                onPressed: onMoveTo,
                style: OutlinedButton.styleFrom(
                  foregroundColor: HudStyle.gold,
                  side: BorderSide(color: HudStyle.gold.withValues(alpha: 0.6)),
                  minimumSize: const Size(HudStyle.touch, HudStyle.touch),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                child: Text(context.t('gather:moveTo', args: {'name': moveTo!}),
                    textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
              );
        final add = addAll == 0 ? null : AddAllButton(count: addAll, onTap: onAddAll);
        final close = IconButton(
          key: const ValueKey('barClose'),
          tooltip: HudStyle.withKey(context, context.t('common:close'), 'Esc'),
          onPressed: onClose,
          icon: const Icon(Icons.close),
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
        );
        return Container(
          key: const ValueKey('gatherBar'),
          decoration: HudStyle.box(color: HudStyle.panelSolid),
          padding: const EdgeInsets.fromLTRB(12, 6, 4, 8),
          child: line
              // Sideways: all in one line, for the height.
              ? Row(children: [
                  Expanded(child: ScrollHint(child: words)),
                  if (move != null) ...[const SizedBox(width: 8), Flexible(child: move)],
                  if (add != null) ...[const SizedBox(width: 8), Flexible(child: add)],
                  close,
                ])
              : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Flexible(
                    child: ScrollHint(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: Padding(padding: const EdgeInsets.only(top: 6), child: words)),
                        close,
                      ]),
                    ),
                  ),
                  if (move != null || add != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, right: 8),
                      child: wide
                          // (sideways the two share a line: there is no height for one below the other)
                          ? Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                              if (move != null) Flexible(flex: 3, child: move),
                              if (move != null && add != null) const SizedBox(width: 8),
                              if (add != null) Flexible(flex: 2, child: add),
                            ])
                          : Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 8,
                              runSpacing: 4,
                              children: [?move, ?add],
                            ),
                    ),
                ]),
        );
      });
}
