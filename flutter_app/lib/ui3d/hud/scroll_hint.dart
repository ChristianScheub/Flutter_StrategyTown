// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'hud_style.dart';

/// Scrolls [child] where the height is too little for it, and says so: while more lies below, its last line fades out
/// under a down chevron, so that nothing is cut off without a sign.
class ScrollHint extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;

  const ScrollHint({super.key, required this.child, this.padding});

  @override
  State<ScrollHint> createState() => _ScrollHintState();
}

class _ScrollHintState extends State<ScrollHint> {
  bool _more = false;

  bool _look(ScrollMetrics m) {
    final more = m.extentAfter > 2;
    if (more != _more) {
      // (metrics arrive during layout: the sign follows in the next frame)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _more = more);
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (n) => _look(n.metrics),
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) => _look(n.metrics),
            child: SingleChildScrollView(padding: widget.padding, child: widget.child),
          ),
        ),
        if (_more)
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 24,
            child: IgnorePointer(
              child: DecoratedBox(
                key: ValueKey('scrollHint'),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00101620), Color(0xFF101620)],
                  ),
                ),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Icon(Icons.expand_more_rounded, size: 18, color: HudStyle.gold),
                ),
              ),
            ),
          ),
      ]);
}
