import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Names a button for [SecondTapGuard], so that it is still the same button when it was built anew.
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
/// finger pauses. The same button (train one more), the button beside it and every other place take their taps at once.
class SecondTapGuard extends StatefulWidget {
  final Widget child;

  const SecondTapGuard({super.key, required this.child});

  /// How long the finger pauses until the spot takes taps again.
  static const Duration pause = Duration(milliseconds: 400);

  /// A spot never rests longer, also when the player taps on.
  static const Duration longest = Duration(milliseconds: 1500);

  /// How long a spot rests after a tap on the map: nobody has read what opened over it by then.
  static const Duration unread = Duration(milliseconds: 350);

  /// How far from the tap a second one still counts as the same spot.
  static const double reach = 40;

  @override
  State<SecondTapGuard> createState() => SecondTapGuardState();
}

class SecondTapGuardState extends State<SecondTapGuard> {
  /// The last tap, as long as it may still be at work: where, and on what.
  Offset? _tapped;
  _Hit? _tappedOn;

  /// The spot that takes no tap now, and what was tapped there.
  Offset? _held;
  _Hit? _heldFor;
  Timer? _forget, _release, _cap;

  /// Whether taps on the held spot make it rest on.
  bool _prolongs = false;

  /// What the latest hit test found under the finger.
  _Hit? _under;

  /// The game has changed: after a tap, its spot takes only what was tapped.
  void gameChanged() {
    if (_tapped == null) return;
    _hold();
    _prolongs = true;
    _cap = Timer(SecondTapGuard.longest, _letGo);
    _rest();
  }

  /// A tap on the map: a panel or card may open under the finger. The spot takes only the map for a moment, and no
  /// longer for being tapped again.
  void mapTapped() {
    if (_tapped == null) return;
    _hold();
    _prolongs = false;
    _release = Timer(SecondTapGuard.unread, _letGo);
  }

  void _hold() {
    _release?.cancel();
    _cap?.cancel();
    _held = _tapped;
    _heldFor = _tappedOn;
  }

  void _rest() {
    if (!_prolongs) return;
    _release?.cancel();
    _release = Timer(SecondTapGuard.pause, _letGo);
  }

  void _letGo() {
    _held = null;
    _release?.cancel();
    _cap?.cancel();
  }

  /// Whether [at] is the held spot: near the tap. While what was tapped is still there, only on it (a tap on the button
  /// beside it was meant).
  bool _isHeld(Offset at) {
    if (_held == null || (at - _held!).distance > SecondTapGuard.reach) return false;
    final tapped = _heldFor;
    return tapped == null || !tapped.isThere || tapped.area.inflate(6).contains(at);
  }

  void _down(Offset at) {
    // A tap somewhere else ends the series.
    if (!_isHeld(at)) _letGo();
    _tapped = at;
    _tappedOn = _under;
    _forget?.cancel();
  }

  /// A command follows its tap at once; one that comes later is not of the tap.
  void _up() {
    _forget?.cancel(); // (two fingers lift one after the other)
    _forget = Timer(SecondTapGuard.pause, () => _tapped = null);
  }

  /// Whether a tap at [at] on [under] does nothing.
  bool _swallows(Offset at, _Hit? under) {
    _under = under;
    return _isHeld(at) && under?.what != _heldFor?.what;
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
  final bool Function(Offset global, _Hit? under) swallows;
  final VoidCallback swallowed;

  const _Guarded({required this.swallows, required this.swallowed, required super.child});

  @override
  _RenderGuarded createRenderObject(BuildContext context) => _RenderGuarded(swallows, swallowed);

  @override
  void updateRenderObject(BuildContext context, _RenderGuarded renderObject) => renderObject
    ..swallows = swallows
    ..swallowed = swallowed;
}

/// What a tap hits: the name of its button, else the innermost thing that listens for taps, and where that lies.
class _Hit {
  final Object what;
  final RenderBox box;
  final Rect area;

  const _Hit(this.what, this.box, this.area);

  /// Whether it is still where it was tapped.
  bool get isThere => box.attached && box.hasSize && (box.localToGlobal(Offset.zero) & box.size) == area;

  static _Hit? of(HitTestResult result) {
    Object? what;
    RenderBox? box;
    for (final entry in result.path) {
      final target = entry.target;
      if (target case RenderMetaData(metaData: final _Name found) when found.name != null) {
        what = found.name;
        box = target as RenderBox;
        break;
      }
      if (box == null && target is RenderPointerListener) box = target;
    }
    if (box == null) return null;
    return _Hit(what ?? box, box, box.localToGlobal(Offset.zero) & box.size);
  }
}

class _Swallowed extends BoxHitTestEntry {
  _Swallowed(super.target, super.localPosition);
}

class _RenderGuarded extends RenderProxyBox {
  _RenderGuarded(this.swallows, this.swallowed);

  bool Function(Offset global, _Hit? under) swallows;
  VoidCallback swallowed;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    final probe = BoxHitTestResult();
    super.hitTest(probe, position: position);
    if (swallows(localToGlobal(position), _Hit.of(probe))) {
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
