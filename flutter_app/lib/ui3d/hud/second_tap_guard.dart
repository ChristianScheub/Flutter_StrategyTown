import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// A quick second tap on the same spot was meant for what stood there before. When a tap has made the game choose
/// something else ([SecondTapGuardState.selectionTaken]: a city founded, a unit used up), further taps on that spot do
/// nothing until the finger pauses. A tap anywhere else is never held back.
class SecondTapGuard extends StatefulWidget {
  final Widget child;

  const SecondTapGuard({super.key, required this.child});

  /// How long the finger pauses until the spot takes taps again.
  static const Duration pause = Duration(milliseconds: 400);

  /// How far from the tap a second one still counts as the same spot.
  static const double reach = 40;

  @override
  State<SecondTapGuard> createState() => SecondTapGuardState();
}

class SecondTapGuardState extends State<SecondTapGuard> {
  /// Where the finger last touched, as long as that tap may still be at work.
  Offset? _tapped;

  /// The spot that takes no tap now.
  Offset? _held;
  Timer? _forget, _release;

  /// The game has just chosen something else: after a tap, its spot rests.
  void selectionTaken() {
    if (_tapped == null) return;
    _held = _tapped;
    _rest();
  }

  void _rest() {
    _release?.cancel();
    _release = Timer(SecondTapGuard.pause, () => _held = null);
  }

  void _down(Offset at) {
    _tapped = at;
    _forget?.cancel();
    _forget = null;
  }

  /// A command follows its tap at once; one that comes later is not of the tap.
  void _up() => _forget = Timer(SecondTapGuard.pause, () => _tapped = null);

  /// Whether [at] rests; a tap that hits it makes it rest on.
  bool _swallows(Offset at) {
    final held = _held;
    if (held == null || (at - held).distance > SecondTapGuard.reach) return false;
    _rest();
    return true;
  }

  @override
  void dispose() {
    _forget?.cancel();
    _release?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Guarded(
        swallows: _swallows,
        child: Listener(
          onPointerDown: (e) => _down(e.position),
          onPointerUp: (_) => _up(),
          onPointerCancel: (_) => _up(),
          child: widget.child,
        ),
      );
}

/// Takes the hit itself where [swallows] says so, so that nothing under it gets the tap.
class _Guarded extends SingleChildRenderObjectWidget {
  final bool Function(Offset global) swallows;

  const _Guarded({required this.swallows, required super.child});

  @override
  _RenderGuarded createRenderObject(BuildContext context) => _RenderGuarded(swallows);

  @override
  void updateRenderObject(BuildContext context, _RenderGuarded renderObject) => renderObject.swallows = swallows;
}

class _RenderGuarded extends RenderProxyBox {
  _RenderGuarded(this.swallows);

  bool Function(Offset global) swallows;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (size.contains(position) && swallows(localToGlobal(position))) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return super.hitTest(result, position: position);
  }
}
