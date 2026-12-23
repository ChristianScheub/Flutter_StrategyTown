import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_texts.dart';
import '../render/status_look.dart';
import 'hud_style.dart';

/// Whether the borders of the land are drawn on the map (the switch under the globe button; it only hides the drawing).
final territoryLayerProvider = StateProvider<bool>((ref) => true);

/// Whether the whole land is tinted in its owner's colour (else only its outer tiles).
final landTintProvider = StateProvider<bool>((ref) => true);

/// Whether the pieces of land carry a name sign with what the diplomacy says.
final landNamesProvider = StateProvider<bool>((ref) => true);

/// The switch under the globe button that shows or hides the borders of the land on the map (a drawing only: no rule depends on it).
class TerritoryLayerButton extends StatelessWidget {
  final bool on;
  final VoidCallback onPressed;

  /// Whether the button opens the window of the borders ([BordersPopover]) instead of switching them (the realistic map).
  final bool opensWindow;
  const TerritoryLayerButton({super.key, required this.on, required this.onPressed, this.opensWindow = false});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.65),
      shape: const CircleBorder(),
      child: IconButton(
        key: const ValueKey('territory-layer'),
        tooltip: opensWindow
            ? context.t('territoryLayer:bordersAndLegend')
            : (on ? context.t('territoryLayer:hide') : context.t('territoryLayer:show')),
        icon: Icon(Icons.flag_outlined, color: on ? Colors.white : Colors.white38),
        onPressed: onPressed,
      ),
    );
  }
}

/// The window of the flag button: what is shown on the map, and what the signs on the names mean.
class BordersPopover extends StatelessWidget {
  final bool borders, tint, names;
  final VoidCallback onBorders, onTint, onNames, onClose;
  const BordersPopover({
    super.key,
    required this.borders,
    required this.tint,
    required this.names,
    required this.onBorders,
    required this.onTint,
    required this.onNames,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    Widget toggle(String label, bool on, VoidCallback tap, Key key) => InkWell(
          key: key,
          onTap: tap,
          child: SizedBox(
            height: HudStyle.touch,
            child: Row(children: [
              Expanded(child: Text(label, style: const TextStyle(color: HudStyle.text, fontSize: 14))),
              Container(
                width: 38,
                height: 22,
                decoration: BoxDecoration(color: on ? HudStyle.gold : const Color(0xFF3A4556), borderRadius: BorderRadius.circular(11)),
                alignment: on ? Alignment.centerRight : Alignment.centerLeft,
                padding: const EdgeInsets.all(3),
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(color: on ? const Color(0xFF241A08) : HudStyle.muted, shape: BoxShape.circle),
                ),
              ),
            ]),
          ),
        );
    Widget row(({Color color, IconData icon, String word}) look, String sub) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 38),
          child: Row(children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(color: look.color, shape: BoxShape.circle),
              child: Icon(look.icon, size: 14, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(look.word, style: const TextStyle(color: HudStyle.text, fontSize: 13, fontWeight: FontWeight.w600, height: 1.15)),
                Text(sub, style: const TextStyle(color: HudStyle.muted, fontSize: 12, height: 1.15)),
              ]),
            ),
          ]),
        );
    return SizedBox(
      width: 290,
      child: ConstrainedBox(
        // On a low screen (a phone on its side) the window scrolls instead of running off it.
        constraints: BoxConstraints(maxHeight: math.max(240, MediaQuery.sizeOf(context).height - 150)),
        child: HudPanel(
          padding: const EdgeInsets.fromLTRB(14, 6, 8, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(context.t('territoryLayer:borders'), style: TextStyle(color: HudStyle.gold, fontSize: 15, fontWeight: FontWeight.w700))),
              IconButton(
                key: const ValueKey('borders-close'),
                tooltip: context.t('common:close'),
                icon: const Icon(Icons.close, size: 18, color: HudStyle.muted),
                onPressed: onClose,
              ),
            ]),
            Flexible(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    toggle(context.t('territoryLayer:showBorders'), borders, onBorders, const ValueKey('borders-switch')),
                    toggle(context.t('territoryLayer:tint'), tint, onTint, const ValueKey('borders-tint')),
                    toggle(context.t('territoryLayer:showNames'), names, onNames, const ValueKey('borders-names')),
                    const Divider(height: 14),
                    Text(context.t('territoryLayer:signHeading'), style: TextStyle(color: HudStyle.muted, fontSize: 11.5, letterSpacing: 0.6)),
                    const SizedBox(height: 2),
                    row(StatusLook.own, context.t('territoryLayer:open')),
                    row(StatusLook.peace, context.t('territoryLayer:closed')),
                    row(StatusLook.pact, context.t('territoryLayer:closed')),
                    row(StatusLook.alliance, context.t('territoryLayer:open')),
                    row(StatusLook.war, context.t('territoryLayer:openAttack')),
                    row(StatusLook.passage, context.t('territoryLayer:openUntil')),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
