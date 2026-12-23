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

  const HudWindow({super.key, required this.title, required this.child, this.icon = Icons.auto_mode, this.maxWidth = 560});

  /// Shows [window] over the game in the HUD style.
  static Future<void> show(BuildContext context, Widget window, {HudDoor? door}) {
    final theme = HudStyle.theme(Theme.of(context));
    return Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: const Color(0x66000000),
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (_, __, ___) => Theme(data: theme, child: HudPageFrame(active: door, child: window)),
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(a), child: child),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop()},
      child: Focus(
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
                      padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                      child: Row(children: [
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
                          constraints: const BoxConstraints(minWidth: HudStyle.touch, minHeight: HudStyle.touch),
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

/// A card of a window: a gold bar on the left, the content inside.
class HudCard extends StatelessWidget {
  final Widget child;
  final Color accent;

  const HudCard({super.key, required this.child, this.accent = HudStyle.gold});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: const Color(0x0DFFFFFF),
        borderRadius: BorderRadius.circular(HudStyle.radius),
        border: Border(left: BorderSide(color: accent, width: 3)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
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
