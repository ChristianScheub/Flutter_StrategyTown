// How near the map of the start places is looked at: the zoom and the part shown, the gestures and the three buttons.
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../ui3d/hud/hud_style.dart';
import 'editor_widgets.dart';

/// The zoom and the middle of what is shown, in tiles from the map's upper left corner. Kept by the screen, so that they
/// stay when the screen is laid out anew.
class MapZoom extends ChangeNotifier {
  double _zoom = 1;
  Offset? _centre;

  /// The largest tile the zoom goes to.
  static const double maxTile = 32;

  /// What one press of a button changes the zoom by.
  static const double step = 1.6;

  double get zoom => _zoom;
  bool get zoomed => _zoom > 1;

  /// The most the zoom is for tiles of [fit] at no zoom.
  static double maxFor(double fit) => math.max(1, maxTile / fit);

  /// The size of a tile and where the map's corner is, for [map] in a box of [size]. No empty room is scrolled into: a map
  /// narrower than the box stands in its middle.
  ({double cell, Offset origin}) view(DrawnMap map, Size size) {
    final fit = math.min(size.width / map.width, size.height / map.height);
    final cell = fit * _zoom.clamp(1, maxFor(fit));
    // A box of no size shows nothing; its numbers must still be numbers.
    if (!(cell > 0)) return (cell: 1, origin: Offset.zero);
    final c = _clamped(_centre ?? Offset(map.width / 2, map.height / 2), map, size, cell);
    return (cell: cell, origin: size.center(Offset.zero) - c * cell);
  }

  static Offset _clamped(Offset c, DrawnMap map, Size size, double cell) {
    double axis(double v, int tiles, double room) {
      final half = room / 2 / cell;
      return 2 * half >= tiles ? tiles / 2 : v.clamp(half, tiles - half);
    }

    return Offset(axis(c.dx, map.width, size.width), axis(c.dy, map.height, size.height));
  }

  /// Zooms to [zoom] so that the tile point under [at] (a point of the box) stays where it is.
  void zoomAt(DrawnMap map, Size size, double zoom, {Offset? at, Offset drag = Offset.zero}) {
    // The box may be another one than at the last step (the screen was turned).
    _zoom = _zoom.clamp(1, maxFor(math.min(size.width / map.width, size.height / map.height)));
    final before = view(map, size);
    final fit = math.min(size.width / map.width, size.height / map.height);
    final point = at ?? size.center(Offset.zero);
    final tile = (point - drag - before.origin) / before.cell;
    _zoom = zoom.clamp(1, maxFor(fit));
    // At the ends of the scale the number itself is kept, so that "whole map" and the buttons know where they are.
    if (_zoom < 1.001) _zoom = 1;
    final cell = fit * _zoom;
    _centre = _zoom == 1 ? null : _clamped(tile + (size.center(Offset.zero) - point) / cell, map, size, cell);
    notifyListeners();
  }

  /// Brings the tile ([x], [y]) of the frame's coordinates to the middle (nothing to do when the whole map is shown).
  void show(DrawnMap map, (int, int) tile) {
    if (!zoomed) return;
    final f = map.frame;
    _centre = Offset(tile.$1 - f.originX + .5, tile.$2 - f.originY + .5);
    notifyListeners();
  }

  /// A button: one step in or out, onto [start] when there is a chosen one, else about the middle.
  void press(DrawnMap map, Size size, double factor, (int, int)? start) {
    zoomAt(map, size, _zoom * factor);
    if (start != null) show(map, start);
  }

  void reset() {
    _zoom = 1;
    _centre = null;
    notifyListeners();
  }
}

/// Where the map and the buttons go in a box: beside each other or one under the other, whichever leaves the map larger,
/// so that no tile ever lies under a button.
({Size map, Size buttons, bool beside}) zoomLayout(DrawnMap drawn, Size box) {
  /// The buttons in a column or a row, broken into more when the box is short.
  Size buttons(bool beside) {
    final length = beside ? box.height : box.width;
    final each = math.max(1, math.min(3, length ~/ editorTouch));
    final lines = (3 / each).ceil();
    return beside ? Size(lines * editorTouch, each * editorTouch) : Size(each * editorTouch, lines * editorTouch);
  }

  final side = buttons(true), below = buttons(false);
  final besideMap = Size(math.max(0, box.width - side.width - 4), box.height);
  final belowMap = Size(box.width, math.max(0, box.height - below.height - 4));
  double fit(Size s) => math.min(s.width / drawn.width, s.height / drawn.height);
  final beside = fit(besideMap) >= fit(belowMap);
  return beside ? (map: besideMap, buttons: side, beside: true) : (map: belowMap, buttons: below, beside: false);
}

/// In, out and the whole map; a button that would change nothing is greyed.
class ZoomButtons extends StatelessWidget {
  const ZoomButtons({super.key, required this.zoom, required this.most, required this.beside, required this.onPress});

  final MapZoom zoom;
  final double most;
  final bool beside;
  final void Function(double factor) onPress;

  @override
  Widget build(BuildContext context) {
    Widget button(String key, IconData icon, String text, VoidCallback? onTap) => IconButton.filledTonal(
        key: ValueKey(key),
        tooltip: context.t(text),
        style: IconButton.styleFrom(
            fixedSize: const Size.square(editorTouch - 4),
            minimumSize: const Size.square(editorTouch - 4),
            tapTargetSize: MaterialTapTargetSize.padded,
            backgroundColor: HudStyle.panelSolid,
            disabledBackgroundColor: HudStyle.panelSolid,
            foregroundColor: HudStyle.gold),
        onPressed: onTap,
        icon: Icon(icon));
    return Wrap(
      direction: beside ? Axis.vertical : Axis.horizontal,
      children: [
        for (final b in [
          button('zoom-in', Icons.add, 'editor:zoomIn', zoom.zoom < most - .001 ? () => onPress(MapZoom.step) : null),
          button('zoom-out', Icons.remove, 'editor:zoomOut', zoom.zoomed ? () => onPress(1 / MapZoom.step) : null),
          button('zoom-all', Icons.fit_screen, 'editor:zoomAll', zoom.zoomed ? zoom.reset : null),
        ])
          SizedBox.square(dimension: editorTouch, child: Center(child: b)),
      ],
    );
  }
}

/// Two fingers zoom and move at once; one finger moves only a map that is zoomed, so that at no zoom the page it may
/// stand in still scrolls. Takes the gesture early enough that a scroll view around it does not.
class MapPanRecognizer extends ScaleGestureRecognizer {
  MapPanRecognizer({required this.zoomed, super.debugOwner});

  bool Function() zoomed;

  /// How far a finger goes before it moves the map and is no tap; less than a scroll view waits for.
  static const double slop = 12;

  final Map<int, Offset> _down = {};

  /// The scale of the gesture already applied. Held here: the map is built anew while the fingers move.
  double applied = 1;

  /// Where the middle of the fingers was at the last update. Measured here: when a finger is added, the recogniser's own
  /// step is the jump of the middle, though no finger moved.
  Offset last = Offset.zero;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _down[event.pointer] = event.position;
    // A second finger is never a tap.
    if (_down.length > 1) resolve(GestureDisposition.accepted);
  }

  @override
  void handleEvent(PointerEvent event) {
    final from = _down[event.pointer];
    if (event is PointerMoveEvent && from != null && zoomed() && (event.position - from).distance > slop) {
      resolve(GestureDisposition.accepted);
    }
    if (event is PointerUpEvent || event is PointerCancelEvent) _down.remove(event.pointer);
    super.handleEvent(event);
  }

  @override
  void rejectGesture(int pointer) {
    _down.remove(pointer);
    super.rejectGesture(pointer);
  }
}
