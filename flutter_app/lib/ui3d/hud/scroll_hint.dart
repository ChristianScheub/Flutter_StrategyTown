// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'hud_style.dart';

/// Scrolls [child] where the height is too little for it, and says so: while more lies below, its last line fades out
/// under a down chevron, so that nothing is cut off without a sign.
class ScrollHint extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;

  /// The sign stands in a strip of its own below the text, not over its last line (for small panels).
  final bool strip;

  /// [child] is at least as tall as the room shown, so that it can lay out what is left over.
  final bool fill;

  const ScrollHint({super.key, required this.child, this.padding, this.strip = false, this.fill = false});

  @override
  State<ScrollHint> createState() => _ScrollHintState();
}

class _ScrollHintState extends State<ScrollHint> {
  bool _more = false, _scrolls = false;

  bool _look(ScrollMetrics m) {
    final more = m.extentAfter > 2, scrolls = m.maxScrollExtent > 0;
    if (more != _more || scrolls != _scrolls) {
      // (metrics arrive during layout: the sign follows in the next frame)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _more = more;
            // The strip comes with the first need of it and stays while there is something to scroll.
            _scrolls = scrolls && (_scrolls || more);
          });
        }
      });
    }
    return false;
  }

  static const Widget _sign = DecoratedBox(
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
  );

  @override
  Widget build(BuildContext context) {
    final scroll = NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _look(n.metrics),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => _look(n.metrics),
        child: widget.fill
            ? LayoutBuilder(builder: (context, box) {
                final padding = widget.padding?.resolve(Directionality.of(context)).vertical ?? 0;
                return SingleChildScrollView(
                  padding: widget.padding,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: (box.maxHeight - padding).clamp(0, double.infinity)),
                    child: widget.child,
                  ),
                );
              })
            : SingleChildScrollView(padding: widget.padding, child: widget.child),
      ),
    );
    if (widget.strip) {
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Flexible(child: scroll),
        if (_scrolls)
          SizedBox(height: 18, child: _more ? const IgnorePointer(child: _sign) : null),
      ]);
    }
    return Stack(children: [
      scroll,
      if (_more) const Positioned(left: 0, right: 0, bottom: 0, height: 24, child: IgnorePointer(child: _sign)),
    ]);
  }
}
