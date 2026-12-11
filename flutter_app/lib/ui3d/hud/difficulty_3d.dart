// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart';

import 'hud_style.dart';

/// Choosing how strong the computer players are, in the style of the 3D
/// interface: one big row per level with a strength gauge and a one-line
/// summary that opens to the full description. Tapping a level picks it.
class Difficulty3D extends StatefulWidget {
  /// The name of the level in use now.
  final String current;
  final ValueChanged<AiDifficulty> onPick;

  const Difficulty3D({super.key, required this.current, required this.onPick});

  static Future<void> show(BuildContext context,
      {required String current, required ValueChanged<AiDifficulty> onPick}) {
    final theme = HudStyle.theme(Theme.of(context));
    return Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: const Color(0x99000000),
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (_, __, ___) => Theme(data: theme, child: Difficulty3D(current: current, onPick: onPick)),
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(a), child: child),
      ),
    ));
  }

  @override
  State<Difficulty3D> createState() => _Difficulty3DState();
}

class _Difficulty3DState extends State<Difficulty3D> {
  final _open = <AiDifficulty>{};

  void _pick(AiDifficulty level) {
    HapticFeedback.selectionClick();
    Navigator.of(context).pop();
    widget.onPick(level);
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
                constraints: const BoxConstraints(maxWidth: 520),
                child: Container(
                  margin: const EdgeInsets.all(12),
                  decoration: HudStyle.box(color: HudStyle.panelSolid, radius: 16),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                      child: Row(children: [
                        const Icon(Icons.smart_toy_outlined, color: HudStyle.gold),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('AI difficulty',
                                style: TextStyle(
                                    color: HudStyle.gold,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5)),
                            Text('For all computer players', style: TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                          ]),
                        ),
                        IconButton(
                          tooltip: HudStyle.withKey(context, 'Close', 'Esc'),
                          icon: const Icon(Icons.close),
                          style: IconButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ]),
                    ),
                    const Divider(height: 1, color: HudStyle.rim),
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        padding: const EdgeInsets.all(10),
                        children: [
                          for (final (i, level) in AiDifficulty.values.indexed) _row(level, i),
                        ],
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(AiDifficulty level, int index) {
    final chosen = level.name == widget.current;
    final open = _open.contains(level);
    final ok = level.available;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Opacity(
        opacity: ok ? 1 : 0.5,
        child: Material(
          key: ValueKey('difficulty:${level.name}'),
          color: chosen ? HudStyle.gold.withValues(alpha: 0.14) : const Color(0x14FFFFFF),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: chosen ? HudStyle.gold : HudStyle.rim),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: ok ? () => _pick(level) : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 60),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
                child: Row(children: [
                  _Gauge(filled: index + 1, of: AiDifficulty.values.length, lit: chosen),
                  const SizedBox(width: 14),
                  Expanded(
                    child:
                        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Row(children: [
                        Flexible(
                          child: Text(level.label,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 16)),
                        ),
                        if (chosen) ...[
                          const SizedBox(width: 8),
                          const Icon(Icons.check_circle, color: HudStyle.gold, size: 18),
                        ],
                        if (!ok) ...[
                          const SizedBox(width: 8),
                          const Text('not ready yet', style: TextStyle(color: HudStyle.muted, fontSize: 12)),
                        ],
                      ]),
                      const SizedBox(height: 2),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 160),
                        alignment: Alignment.topLeft,
                        child: Text(
                          level.description,
                          maxLines: open ? null : 1,
                          overflow: open ? TextOverflow.visible : TextOverflow.ellipsis,
                          style: const TextStyle(color: HudStyle.muted, fontSize: 12.5, height: 1.3),
                        ),
                      ),
                    ]),
                  ),
                  IconButton(
                    key: ValueKey('more:${level.name}'),
                    tooltip: open ? 'Less' : 'More',
                    icon: AnimatedRotation(
                      turns: open ? 0.5 : 0,
                      duration: const Duration(milliseconds: 160),
                      child: const Icon(Icons.expand_more, color: HudStyle.muted),
                    ),
                    style: IconButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
                    onPressed: () => setState(() => open ? _open.remove(level) : _open.add(level)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A row of rising bars: how strong a level is among all of them.
class _Gauge extends StatelessWidget {
  final int filled, of;
  final bool lit;

  const _Gauge({required this.filled, required this.of, required this.lit});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 26,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < of; i++) ...[
          if (i > 0) const SizedBox(width: 2.5),
          Container(
            width: 5,
            height: 8 + 18 * i / (of - 1).clamp(1, of),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(1.5),
              color:
                  i < filled ? (lit ? HudStyle.gold : HudStyle.text.withValues(alpha: 0.75)) : const Color(0x22FFFFFF),
            ),
          ),
        ],
      ]),
    );
  }
}
