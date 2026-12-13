// ignore: deprecated_member_use
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Light feedback for the moments of the game (an era, a promotion, a bought
/// level): a short vibration on a phone, nothing elsewhere. No sound.
abstract final class Feel {
  static bool get _phone =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  /// Set by tests: records instead of vibrating.
  static void Function(String)? probe;

  static void light() {
    probe?.call('light');
    if (_phone) HapticFeedback.lightImpact();
  }

  static void medium() {
    probe?.call('medium');
    if (_phone) HapticFeedback.mediumImpact();
  }

  static void heavy() {
    probe?.call('heavy');
    if (_phone) HapticFeedback.heavyImpact();
  }
}

/// [child] pops in: it grows from small to a little too big and settles, with
/// a ring of light that fades. With reduced motion it simply is there.
class PopIn extends StatefulWidget {
  final Widget child;
  final Color ring;
  final Duration duration;

  const PopIn({super.key, required this.child, this.ring = const Color(0xFFE3C27E), this.duration = const Duration(milliseconds: 600)});

  @override
  State<PopIn> createState() => _PopInState();
}

class _PopInState extends State<PopIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final t = _c.value;
          final scale = 0.4 + 0.6 * Curves.elasticOut.transform(t.clamp(0.0, 1.0));
          return Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
            if (t < 1)
              Positioned.fill(
                child: IgnorePointer(
                  child: Transform.scale(
                    scale: 1 + 0.9 * t,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: widget.ring.withValues(alpha: (1 - t) * 0.8), width: 3),
                      ),
                    ),
                  ),
                ),
              ),
            Transform.scale(scale: scale, child: child),
          ]);
        },
      );
}
