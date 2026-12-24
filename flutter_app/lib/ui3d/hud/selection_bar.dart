// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../l10n/app_texts.dart';
import 'hud_style.dart';

/// The one line a selection stands in at the bottom of the map: who it is, what it can do at once and the close
/// button. Everything else unfolds above it, only when asked for, so that the map stays in view.
class SelectionBar extends StatelessWidget {
  /// The model in front (null: none). It goes when the line is too full for it.
  final Widget? portrait;
  final String name;

  /// Health, actions left and the like, under the name (one line, made smaller if need be).
  final Widget? under;

  /// Sideways on a phone what the selection builds or trains stands in the line itself.
  final Widget? middle;

  /// The buttons, given whether the line is narrow (a phone held upright).
  final List<Widget> Function(bool narrow) buttons;
  final VoidCallback onClose;

  /// About how wide the [buttons] are, given whether the line is narrow.
  final double Function(bool narrow)? buttonsWidth;

  const SelectionBar({
    super.key,
    this.portrait,
    required this.name,
    this.under,
    this.middle,
    required this.buttons,
    required this.onClose,
    this.buttonsWidth,
  });

  Widget _nameText(int lines) => Text(name,
      key: const ValueKey('barName'),
      maxLines: lines,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(color: HudStyle.text, fontSize: 14, fontWeight: FontWeight.w800, height: 1.15));

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final narrow = box.maxWidth < 420;
        final large = MediaQuery.textScalerOf(context).scale(10) > 11.5;
        final title = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          // (one word is made smaller rather than broken in the middle)
          if (name.contains(' '))
            _nameText(2)
          else
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _nameText(1)),
          if (under != null) FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: under),
        ]);
        final close = IconButton(
          key: const ValueKey('barClose'),
          tooltip: HudStyle.withKey(context, context.t('common:close'), 'Esc'),
          onPressed: onClose,
          icon: const Icon(Icons.close),
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
        );
        // What the buttons leave for the name: when it is too little, first the model goes, then the name gets the
        // line above the buttons.
        final room = box.maxWidth - 14 - (buttonsWidth?.call(narrow) ?? 150) - HudStyle.touch - 4;
        final need = large ? 84.0 : 68.0;
        final picture = portrait != null && !(middle != null && box.maxWidth < 640) && room - 46 >= need;
        final stacked = middle == null && !picture && room < need;
        return Container(
          key: const ValueKey('selectionBar'),
          constraints: const BoxConstraints(minHeight: 56),
          decoration: HudStyle.box(color: HudStyle.panelSolid),
          padding: const EdgeInsets.fromLTRB(8, 4, 2, 4),
          child: stacked
              ? Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    if (portrait != null) ...[portrait!, const SizedBox(width: 8)],
                    Expanded(child: title),
                    close,
                  ]),
                  Row(mainAxisAlignment: MainAxisAlignment.end, children: [...buttons(narrow), const SizedBox(width: 6)]),
                ])
              : Row(children: [
                  if (picture) ...[portrait!, const SizedBox(width: 8)],
                  if (middle == null)
                    Expanded(child: title)
                  else ...[
                    ConstrainedBox(constraints: const BoxConstraints(maxWidth: 110), child: title),
                    const SizedBox(width: 8),
                    Expanded(child: middle!),
                  ],
                  const SizedBox(width: 4),
                  ...buttons(narrow),
                  close,
                ]),
        );
      });
}

/// A button of the bar: the sign over its word, at least 48 wide and high.
class BarButton extends StatelessWidget {
  final IconData icon;
  final String label;

  /// The long form for the tooltip and screen readers (null: [label]).
  final String? tooltip;
  final VoidCallback? onTap;

  /// Its panel is open.
  final bool lit;

  const BarButton({super.key, required this.icon, required this.label, this.tooltip, required this.onTap, this.lit = false});

  @override
  Widget build(BuildContext context) {
    final color = lit ? HudStyle.gold : HudStyle.text;
    final button = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 50,
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(color: lit ? const Color(0x33E3C27E) : null, borderRadius: BorderRadius.circular(10)),
        child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 20, color: color),
          FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, maxLines: 1, style: TextStyle(fontSize: 11.5, color: color, fontWeight: FontWeight.w700))),
        ]),
      ),
    );
    return HudStyle.isTouch(context)
        ? Semantics(button: true, label: tooltip ?? label, child: button)
        : Tooltip(message: tooltip ?? label, child: button);
  }
}

/// A chip of the bar that opens what lies behind it (the verdict of an attack, the targets of a troop). It is narrow
/// in a narrow line: the sign over the word.
class BarChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool narrow, open;
  final VoidCallback onTap;

  const BarChip({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.narrow,
    this.open = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sign = Icon(icon, size: narrow ? 19 : 18, color: color);
    final chevron = Icon(open ? Icons.expand_more : Icons.chevron_right, size: 16, color: color);
    final word = Text(label,
        maxLines: 1, style: TextStyle(color: color, fontSize: narrow ? 11.5 : 13.5, fontWeight: FontWeight.w800));
    final radius = BorderRadius.circular(narrow ? 12 : 24);
    return Padding(
      padding: const EdgeInsets.only(right: 2),
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          constraints: BoxConstraints(minHeight: 48, minWidth: 50, maxWidth: narrow ? 62 : 150),
          padding: EdgeInsets.symmetric(horizontal: narrow ? 3 : 8),
          decoration: BoxDecoration(
              color: color.withValues(alpha: open ? 0.3 : 0.14),
              borderRadius: radius,
              border: Border.all(color: color.withValues(alpha: 0.7))),
          child: narrow
              ? Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [sign, chevron]),
                  FittedBox(fit: BoxFit.scaleDown, child: word),
                ])
              : Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                  sign,
                  const SizedBox(width: 4),
                  Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: word)),
                  chevron,
                ]),
        ),
      ),
    );
  }
}

/// A panel with a bar that shows the HUD's verdict chip itself (the others get the chip above them).
mixin TakesVerdict on Widget {
  bool get takesVerdict;
}

/// What the HUD tells the panel of the selected unit about its attack.
class HudVerdict extends InheritedWidget {
  /// The chip for the bar, given whether the line is narrow (null: nothing to attack).
  final Widget Function(bool narrow)? chip;

  /// The card of the verdict is open: the panel shows its bar alone, so that both fit.
  final bool open;
  final VoidCallback close;

  const HudVerdict({super.key, required this.chip, required this.open, required this.close, required super.child});

  static HudVerdict? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<HudVerdict>();

  // (the chip is made anew by every build of the HUD)
  @override
  bool updateShouldNotify(HudVerdict old) => true;
}
