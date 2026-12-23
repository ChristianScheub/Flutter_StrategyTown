import 'dart:ui' show Offset;

import 'package:game_core/game_core.dart';

/// Lets the screen move the map that is on the screen.
class GameMapController {
  void Function(Position)? jumpToPosition;

  /// Sets the zoom (1 = default, smaller = further away).
  void Function(double)? setZoom;

  /// Where a tile is on the screen (its middle, on the ground), or null when the map cannot say.
  Offset? Function(Position)? screenOf;
}
