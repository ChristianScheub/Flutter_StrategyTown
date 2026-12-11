import 'package:flutter/material.dart';

import 'hud_style.dart';

/// A horizontal list that shows when there is more of it to the right: the
/// last 32 pixels fade out and a gold chevron sits at the edge (a tap on it
/// scrolls on). Nothing is shown once the end is in view.
class EdgeFadeRow extends StatefulWidget {
  /// Builds the list with the given controller (scrolling horizontally).
  final Widget Function(ScrollController controller) builder;

  const EdgeFadeRow({super.key, required this.builder});

  @override
  State<EdgeFadeRow> createState() => _EdgeFadeRowState();
}

class _EdgeFadeRowState extends State<EdgeFadeRow> {
  final ScrollController _controller = ScrollController();
  bool _more = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _check() {
    if (!mounted || !_controller.hasClients) return;
    final more = _controller.position.extentAfter > 1;
    if (more != _more) setState(() => _more = more);
  }

  void _scrollOn() {
    final p = _controller.position;
    _controller.animateTo((p.pixels + p.viewportDimension * 0.75).clamp(0.0, p.maxScrollExtent),
        duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final list = NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _check());
        return false;
      },
      child: widget.builder(_controller),
    );
    // The same tree whether or not there is more: a list moved in or out of
    // the mask would be built anew and jump back to its start.
    final more = _more;
    return Stack(children: [
      ShaderMask(
        shaderCallback: (r) => LinearGradient(
          colors: [const Color(0xFFFFFFFF), const Color(0xFFFFFFFF), Color(more ? 0x00FFFFFF : 0xFFFFFFFF)],
          stops: [0, r.width <= 0 ? 0.9 : ((r.width - 32) / r.width).clamp(0.0, 1.0), 1],
        ).createShader(r),
        blendMode: BlendMode.dstIn,
        child: list,
      ),
      if (more)
        Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          child: Center(
            child: GestureDetector(
              key: const ValueKey('edgeFadeMore'),
              behavior: HitTestBehavior.opaque,
              onTap: _scrollOn,
              child: const SizedBox(
                width: 36,
                height: HudStyle.touch,
                child: Icon(Icons.chevron_right_rounded, color: HudStyle.gold, size: 28),
              ),
            ),
          ),
        ),
    ]);
  }
}
