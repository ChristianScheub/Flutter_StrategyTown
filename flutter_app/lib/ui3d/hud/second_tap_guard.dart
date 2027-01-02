import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Names a button for [SecondTapGuard]: after the game has changed, a second tap still counts where the same name lies.
class TapTarget extends StatelessWidget {
  final Object? name;
  final Widget child;

  const TapTarget({super.key, required this.name, required this.child});

  @override
  Widget build(BuildContext context) => MetaData(metaData: _Name(name), child: child);
}

class _Name {
  final Object? name;

  const _Name(this.name);
}

/// A quick second tap was meant for what it saw the first time. When a tap has changed the game or what the panel is
/// about ([SecondTapGuardState.gameChanged]) and something else lies under the finger now, that spot takes no tap until the
/// finger pauses. The same button (train one more) and every other place take their taps at once.
class SecondTapGuard extends StatefulWidget {
  final Widget child;

  const SecondTapGuard({super.key, required this.child});

  /// How long the finger pauses until the spot takes taps again.
  static const Duration pause = Duration(milliseconds: 400);

  /// A spot never rests longer, also when the player taps on.
  static const Duration longest = Duration(milliseconds: 1500);

  /// How far from the tap a second one still counts as the same spot.
  static const double reach = 40;

  @override
  State<SecondTapGuard> createState() => SecondTapGuardState();
}

class SecondTapGuardState extends State<SecondTapGuard> {
  /// The last tap, as long as it may still be at work: where, and on what.
  Offset? _tapped;
  Object? _tappedOn;

  /// The spot that takes no tap now, and the only name it still takes.
  Offset? _held;
  Object? _heldFor;
  Timer? _forget, _release, _cap;

  /// What the latest hit test found under the finger.
  Object? _under;

  /// The game has changed: after a tap, its spot takes only what was tapped.
  void gameChanged() {
    if (_tapped == null) return;
    _held = _tapped;
    _heldFor = _tappedOn;
    _cap?.cancel();
    _cap = Timer(SecondTapGuard.longest, _letGo);
    _rest();
  }

  void _rest() {
    _release?.cancel();
    _release = Timer(SecondTapGuard.pause, _letGo);
  }

  void _letGo() {
    _held = null;
    _release?.cancel();
    _cap?.cancel();
  }

  bool _near(Offset at, Offset? spot) => spot != null && (at - spot).distance <= SecondTapGuard.reach;

  void _down(Offset at) {
    // A tap somewhere else ends the series.
    if (!_near(at, _held)) _letGo();
    _tapped = at;
    _tappedOn = _under;
    _forget?.cancel();
  }

  /// A command follows its tap at once; one that comes later is not of the tap.
  void _up() {
    _forget?.cancel(); // (two fingers lift one after the other)
    _forget = Timer(SecondTapGuard.pause, () => _tapped = null);
  }

  /// Whether a tap at [at] on [name] does nothing.
  bool _swallows(Offset at, Object? name) {
    _under = name;
    return _near(at, _held) && name != _heldFor;
  }

  @override
  void dispose() {
    _forget?.cancel();
    _release?.cancel();
    _cap?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Guarded(
        swallows: _swallows,
        swallowed: _rest,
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
  final bool Function(Offset global, Object? name) swallows;
  final VoidCallback swallowed;

  const _Guarded({required this.swallows, required this.swallowed, required super.child});

  @override
  _RenderGuarded createRenderObject(BuildContext context) => _RenderGuarded(swallows, swallowed);

  @override
  void updateRenderObject(BuildContext context, _RenderGuarded renderObject) => renderObject
    ..swallows = swallows
    ..swallowed = swallowed;
}

class _Swallowed extends BoxHitTestEntry {
  _Swallowed(super.target, super.localPosition);
}

class _RenderGuarded extends RenderProxyBox {
  _RenderGuarded(this.swallows, this.swallowed);

  bool Function(Offset global, Object? name) swallows;
  VoidCallback swallowed;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    final probe = BoxHitTestResult();
    super.hitTest(probe, position: position);
    Object? name;
    for (final entry in probe.path) {
      if (entry.target case RenderMetaData(metaData: final _Name found)) {
        name = found.name;
        break;
      }
    }
    if (swallows(localToGlobal(position), name)) {
      result.add(_Swallowed(this, position));
      return true;
    }
    return super.hitTest(result, position: position);
  }

  @override
  void handleEvent(PointerEvent event, covariant BoxHitTestEntry entry) {
    if (entry is _Swallowed && event is PointerDownEvent) swallowed();
  }
}
