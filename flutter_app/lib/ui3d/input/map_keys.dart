import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Keyboard control of the map (laptop, PC): the arrow keys move it for as
/// long as they are held (faster with Shift), + and - zoom.
///
/// Sits above the widget that has the focus and takes the keys that bubble up
/// to it, so it is silent while a dialog or a window is over the map. Keys
/// with Ctrl, Alt or Meta stay with the browser and the system.
class MapKeys extends StatefulWidget {
  /// Moves the map by a screen distance, as a drag by that distance would.
  final void Function(Offset delta)? onPan;

  /// Multiplies the zoom by a factor.
  final void Function(double factor)? onZoom;

  final Widget child;

  /// Screen pixels per second while an arrow key is held.
  static const double speed = 700;
  static const double fastSpeed = 1800;

  /// How far the map moves at once when an arrow key goes down, so that a
  /// short press is seen too.
  static const double firstStep = 32;

  static const double zoomFactor = 1.25;

  const MapKeys({super.key, this.onPan, this.onZoom, required this.child});

  @override
  State<MapKeys> createState() => _MapKeysState();
}

class _MapKeysState extends State<MapKeys> with SingleTickerProviderStateMixin {
  /// Where the view goes for each arrow key.
  static final Map<LogicalKeyboardKey, Offset> _arrows = {
    LogicalKeyboardKey.arrowLeft: const Offset(-1, 0),
    LogicalKeyboardKey.arrowRight: const Offset(1, 0),
    LogicalKeyboardKey.arrowUp: const Offset(0, -1),
    LogicalKeyboardKey.arrowDown: const Offset(0, 1),
  };

  final Set<LogicalKeyboardKey> _held = {};
  late final Ticker _ticker = createTicker(_onTick);
  Duration _last = Duration.zero;

  void _stop() {
    _held.clear();
    if (_ticker.isActive) _ticker.stop();
  }

  /// Moves the view (the map's content moves the other way).
  void _move(Offset direction, double distance) => widget.onPan?.call(-direction * distance);

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    // A key released while something else had the focus sends no event here.
    final keyboard = HardwareKeyboard.instance;
    _held.removeWhere((k) => !keyboard.logicalKeysPressed.contains(k));
    if (_held.isEmpty || !(ModalRoute.of(context)?.isCurrent ?? true)) return _stop();
    var direction = Offset.zero;
    for (final k in _held) {
      direction += _arrows[k]!;
    }
    if (direction == Offset.zero) return;
    final speed = keyboard.isShiftPressed ? MapKeys.fastSpeed : MapKeys.speed;
    _move(direction / direction.distance, speed * dt);
  }

  double? _zoomFor(KeyEvent event) {
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.add ||
        key == LogicalKeyboardKey.numpadAdd ||
        key == LogicalKeyboardKey.equal ||
        event.character == '+') {
      return MapKeys.zoomFactor;
    }
    if (key == LogicalKeyboardKey.minus || key == LogicalKeyboardKey.numpadSubtract || event.character == '-') {
      return 1 / MapKeys.zoomFactor;
    }
    return null;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final arrow = _arrows[event.logicalKey];
    if (event is KeyUpEvent) {
      if (arrow == null || !_held.remove(event.logicalKey)) return KeyEventResult.ignored;
      if (_held.isEmpty) _stop();
      return KeyEventResult.handled;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isAltPressed || keyboard.isMetaPressed) return KeyEventResult.ignored;
    // A text field keeps its keys.
    if (FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<EditableText>() != null) {
      return KeyEventResult.ignored;
    }
    if (arrow != null && widget.onPan != null) {
      if (event is KeyDownEvent) {
        _held.add(event.logicalKey);
        _move(arrow, MapKeys.firstStep);
        if (!_ticker.isActive) {
          _last = Duration.zero;
          _ticker.start();
        }
      }
      return KeyEventResult.handled;
    }
    final factor = _zoomFor(event);
    if (factor != null && widget.onZoom != null) {
      widget.onZoom!(factor);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Focus(canRequestFocus: false, skipTraversal: true, onKeyEvent: _onKey, child: widget.child);
}
