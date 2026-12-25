// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_texts.dart';
import 'hud_nav.dart';
import 'hud_style.dart';

/// The frame of the HUD windows (like Diplomacy and Statistics): a dark panel
/// with a gold rim, a title bar with a close button, closed by Escape, over a
/// dimmed game. The content scrolls.
class HudWindow extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final double maxWidth;

  /// Set on a page within a window: a "‹" in the title bar (and Escape) goes one level back; "✕" still closes.
  final VoidCallback? onBack;

  /// The size of "‹" and "✕".
  final double buttonSize;

  /// The window's own focus, for a window that changes its content (Escape must keep working).
  final FocusNode? focusNode;

  const HudWindow(
      {super.key,
      required this.title,
      required this.child,
      this.icon = Icons.auto_mode,
      this.maxWidth = 560,
      this.onBack,
      this.buttonSize = HudStyle.touch,
      this.focusNode});

  /// Shows [window] over the game in the HUD style.
  static Future<void> show(BuildContext context, Widget window, {HudDoor? door}) {
    final theme = HudStyle.theme(Theme.of(context));
    return Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: const Color(0x66000000),
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (_, _, _) => Theme(data: theme, child: HudPageFrame(active: door, child: window)),
      transitionsBuilder: (_, a, _, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(a), child: child),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onBack ?? () => Navigator.of(context).pop()},
      child: Focus(
        focusNode: focusNode,
        autofocus: true,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: Container(
                  margin: const EdgeInsets.all(12),
                  // Fully opaque: a window opened over another one must not show it through.
                  decoration: HudStyle.box(color: const Color(0xFF131A24), radius: 16),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(onBack == null ? 16 : 4, 6, 6, 6),
                      child: Row(children: [
                        if (onBack != null)
                          IconButton(
                            key: const ValueKey('morePageBack'),
                            tooltip: context.t('hudWindow:back'),
                            constraints: BoxConstraints(minWidth: buttonSize, minHeight: buttonSize),
                            icon: const Icon(Icons.chevron_left, color: HudStyle.gold, size: 28),
                            onPressed: onBack,
                          ),
                        Icon(icon, color: HudStyle.gold, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(title,
                              style: const TextStyle(
                                  color: HudStyle.gold, fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: .3)),
                        ),
                        IconButton(
                          key: const ValueKey('hudWindowClose'),
                          tooltip: context.t('hudWindow:close'),
                          constraints: BoxConstraints(minWidth: buttonSize, minHeight: buttonSize),
                          icon: const Icon(Icons.close, color: HudStyle.muted),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ]),
                    ),
                    const Divider(height: 1, color: HudStyle.rim),
                    Expanded(child: child),
                  ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A pill choice with a touch-sized target, gold when selected.
class HudPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const HudPill({super.key, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? const Color(0x33E3C27E) : const Color(0x14FFFFFF),
        shape: StadiumBorder(side: BorderSide(color: selected ? HudStyle.gold : HudStyle.rim)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: HudStyle.touch, minWidth: HudStyle.touch),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                widthFactor: 1,
                child: Text(label,
                    style: TextStyle(
                        fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                        color: selected ? HudStyle.gold : HudStyle.text)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One choice out of a few, as one bar: the segments share the width, the chosen one is gold, a long label wraps.
class HudSegments<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final Key Function(T) keyOf;

  /// Null: the choice cannot be changed now (shown dimmed).
  final ValueChanged<T>? onChanged;

  const HudSegments(
      {super.key, required this.values, required this.selected, required this.label, required this.keyOf, this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onChanged == null ? .5 : 1,
      child: Material(
        color: const Color(0x14FFFFFF),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24), side: const BorderSide(color: HudStyle.rim)),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, v) in values.indexed) ...[
              if (i > 0) const VerticalDivider(width: 1, thickness: 1, color: HudStyle.rim),
              Expanded(
                child: Semantics(
                  button: true,
                  selected: v == selected,
                  inMutuallyExclusiveGroup: true,
                  child: Ink(
                    color: v == selected ? const Color(0x47E3C27E) : Colors.transparent,
                    child: InkWell(
                      key: keyOf(v),
                      onTap: onChanged == null ? null : () => onChanged!(v),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                          child: Center(
                            child: Text(label(v),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontWeight: v == selected ? FontWeight.w800 : FontWeight.w500,
                                    color: v == selected ? HudStyle.gold : HudStyle.text)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

/// A card of a window: a gold bar on the left, the content inside.
class HudCard extends StatelessWidget {
  final Widget child;
  final Color accent;
  final EdgeInsetsGeometry padding;

  const HudCard(
      {super.key, required this.child, this.accent = HudStyle.gold, this.padding = const EdgeInsets.fromLTRB(14, 12, 12, 12)});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: const Color(0x0DFFFFFF),
        borderRadius: BorderRadius.circular(HudStyle.radius),
        border: Border(left: BorderSide(color: accent, width: 3)),
      ),
      padding: padding,
      // Ink widgets (switches, list tiles) paint on their own Material, above the card's colour.
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

/// A help text that stays folded until the player opens it ("How it works").
class HudHelp extends StatelessWidget {
  final String text;
  final String? title;
  const HudHelp({super.key, required this.text, this.title});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: const ValueKey('hudHelp'),
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        maintainState: true,
        iconColor: HudStyle.gold,
        collapsedIconColor: HudStyle.muted,
        title: Text(title ?? context.t('hudWindow:howItWorks'),
            style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [Align(alignment: Alignment.centerLeft, child: Text(text, style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)))],
      ),
    );
  }
}
