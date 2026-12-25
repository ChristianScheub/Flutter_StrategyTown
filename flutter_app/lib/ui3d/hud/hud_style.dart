import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/gestures.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../l10n/app_texts.dart';

/// Colours and shapes of the game interface around the 3D map: dark, slightly
/// see-through panels with a thin warm rim, so the map stays visible.
abstract final class HudStyle {
  static const Color panel = Color(0xD9131A24);
  static const Color panelSolid = Color(0xF2131A24);
  static const Color rim = Color(0x59E3C27E);
  static const Color gold = Color(0xFFE3C27E);
  static const Color text = Color(0xFFEFE8DA);
  static const Color muted = Color(0xFFB8BFC9);
  static const Color good = Color(0xFF8FD48A);
  static const Color bad = Color(0xFFFF8A7A);
  static const Color own = Color(0xFF5B9BE6);
  static const double radius = 12;

  /// The smallest size of anything one taps (touch friendly).
  static const double touch = 44;

  /// Whether the screen is driven by fingers (phones and tablets), where
  /// everything is made larger and keyboard shortcuts are not shown.
  static bool isTouch(BuildContext context) {
    final platform = defaultTargetPlatform;
    return platform == TargetPlatform.iOS ||
        platform == TargetPlatform.android ||
        MediaQuery.sizeOf(context).shortestSide < 600;
  }

  /// A hover tooltip's text, or null on a touch screen: there a tap would
  /// pop it up over the neighbours, and the control already says what it is.
  static String? hoverTip(BuildContext context, String text) => isTouch(context) ? null : text;

  /// [label] with its keyboard shortcut ("Close (Esc)"), the shortcut left
  /// out on a touch screen, which has no keyboard.
  static String withKey(BuildContext context, String label, String key) =>
      isTouch(context) ? label : '$label ($key)';

  static BoxDecoration box({double radius = HudStyle.radius, Color color = panel}) => BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: rim),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 12, offset: Offset(0, 3))],
      );

  /// Where every short notice (snack bar) of the 3D map appears: centred under
  /// the top bar, at most [noticeWidth] wide, its lower edge at [noticeBottom].
  /// So it never covers the END TURN button, the panel at the bottom or the
  /// tile one is about to tap. A longer notice grows upwards.
  static const double noticeWidth = 480;
  static const double noticeBottom = 120;

  static SnackBarThemeData notices(Size screen) {
    final bottom = (screen.height - noticeBottom).clamp(0.0, double.infinity);
    final wide = screen.width >= noticeWidth + 24;
    return SnackBarThemeData(
      backgroundColor: panelSolid,
      contentTextStyle: const TextStyle(color: text, fontSize: 14),
      actionTextColor: gold,
      behavior: SnackBarBehavior.floating,
      width: wide ? noticeWidth : null,
      insetPadding: EdgeInsets.fromLTRB(12, 0, 12, bottom),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: const BorderSide(color: rim)),
    );
  }

  /// [child] in the HUD theme (dialogs opened from anywhere look the same:
  /// gold primary buttons, 44 px buttons).
  static Widget themed(BuildContext context, Widget child) => Theme(data: theme(Theme.of(context)), child: child);

  /// The theme for everything shown on top of the 3D map (panels, menus,
  /// dialogs opened from there). With [screen] the notices appear at the top
  /// (see [notices]).
  ///
  /// The one made last is kept: the game screen asks with every change of the game, and a theme that is made anew, though it
  /// says the same, has everything below it built again.
  static ThemeData theme(ThemeData base, {Size? screen}) {
    final last = _last;
    if (last != null && identical(last.base, base) && last.screen == screen) return last.theme;
    final theme = _theme(base, screen);
    _last = (base: base, screen: screen, theme: theme);
    return theme;
  }

  static ({ThemeData base, Size? screen, ThemeData theme})? _last;

  /// (worked out from the seed colour once: it is the same for every screen)
  static final ColorScheme _scheme = ColorScheme.fromSeed(
    seedColor: gold,
    brightness: Brightness.dark,
  ).copyWith(
    primary: gold,
    onPrimary: const Color(0xFF241A08),
    secondary: own,
    surface: panel,
    onSurface: text,
    surfaceContainerHighest: const Color(0xFF263040),
  );

  static ThemeData _theme(ThemeData base, Size? screen) {
    final scheme = _scheme;
    return ThemeData(
      colorScheme: scheme,
      brightness: Brightness.dark,
      useMaterial3: base.useMaterial3,
      // Standard, never compact: every button keeps its 44 px (a compact density takes pixels off).
      visualDensity: VisualDensity.standard,
      textTheme: base.textTheme.apply(bodyColor: text, displayColor: text),
      iconTheme: const IconThemeData(color: text),
      cardTheme: const CardThemeData(color: Color(0x33FFFFFF), elevation: 0),
      dividerColor: rim,
      tooltipTheme: TooltipThemeData(
        decoration: box(radius: 6, color: panelSolid),
        textStyle: const TextStyle(color: text, fontSize: 12),
        waitDuration: const Duration(milliseconds: 400),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: panelSolid,
        textStyle: const TextStyle(color: text),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: const BorderSide(color: rim)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: panelSolid,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: const BorderSide(color: rim)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF2A3546),
          foregroundColor: text,
          disabledBackgroundColor: const Color(0x22FFFFFF),
          side: const BorderSide(color: rim),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          minimumSize: const Size(64, touch),
        ),
      ),
      // Every button of a dialog is at least a finger high.
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
            minimumSize: const Size(64, touch), padding: const EdgeInsets.symmetric(horizontal: 16)),
      ),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(64, touch))),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(64, touch))),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(minimumSize: const Size(touch, touch))),
      snackBarTheme: screen != null
          ? notices(screen)
          : SnackBarThemeData(
              backgroundColor: panelSolid,
              contentTextStyle: const TextStyle(color: text),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(radius), side: const BorderSide(color: rim)),
            ),
    );
  }
}

/// A dark, see-through panel of the HUD.
class HudPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// The fill (null: the usual panel colour).
  final Color? color;

  const HudPanel(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(10),
      this.radius = HudStyle.radius,
      this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: HudStyle.box(radius: radius, color: color ?? HudStyle.panel),
        child: child,
      );
}

/// A [Tooltip] that a click puts away for as long as the mouse rests: the click often brings a window that draws the
/// same button again under the pointer (the bar over a window), whose tooltip would else come up over that window.
/// Fingers are left alone: they get a tooltip by holding only.
class HudTooltip extends StatefulWidget {
  final String message;
  final Widget child;

  const HudTooltip({super.key, required this.message, required this.child});

  /// Where the mouse was last pressed on one, until it moves away from there.
  static final ValueNotifier<Offset?> _pressedAt = ValueNotifier(null);

  /// How far the mouse may tremble and still count as resting.
  static const double _rest = 4;

  static void _press(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.mouse) return;
    if (_pressedAt.value == null) GestureBinding.instance.pointerRouter.addGlobalRoute(_watch);
    _pressedAt.value = event.position;
  }

  static void _watch(PointerEvent event) {
    final at = _pressedAt.value;
    if (at == null || event is! PointerHoverEvent || (event.position - at).distance <= _rest) return;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_watch);
    _pressedAt.value = null;
  }

  @override
  State<HudTooltip> createState() => _HudTooltipState();
}

class _HudTooltipState extends State<HudTooltip> {
  /// Keeps the child's state: a hidden tooltip leaves a widget out above it.
  final GlobalKey _child = GlobalKey();

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: HudTooltip._press,
        child: ValueListenableBuilder<Offset?>(
          valueListenable: HudTooltip._pressedAt,
          child: KeyedSubtree(key: _child, child: widget.child),
          builder: (context, pressedAt, child) => TooltipVisibility(
            visible: pressedAt == null,
            child: Tooltip(message: widget.message, child: child),
          ),
        ),
      );
}

/// A round button of the HUD with a tooltip (mouse) and a large enough area
/// to hit with a finger.
class HudButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;
  final Color? color;

  const HudButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = HudStyle.touch,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Tooltip(
      message: tooltip,
      // The shadow is outside the Material: as ink it was cut off square.
      child: DecoratedBox(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: Color(0x55000000), blurRadius: 8, offset: Offset(0, 2))],
        ),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: Ink(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: HudStyle.panel,
                border: Border.all(color: enabled ? HudStyle.rim : const Color(0x22FFFFFF)),
              ),
              child: Icon(icon, size: size * 0.48, color: enabled ? (color ?? HudStyle.text) : HudStyle.muted),
            ),
          ),
        ),
      ),
    );
  }
}

/// The sentence for what a mission closes, where it stands as a line of its own: with a capital first letter.
String notInMissionLine(BuildContext context) {
  final words = context.t('researchPhone:notInMission');
  return words.isEmpty ? words : words[0].toUpperCase() + words.substring(1);
}
