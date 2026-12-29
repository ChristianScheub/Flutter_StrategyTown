import 'dart:ui' show Offset;

import 'package:game_core/game_core.dart';

/// Lets the screen move the map that is on the screen.
class GameMapController extends MapJumpTarget {
  void Function(Position)? jumpToPosition;

  /// Brings the tile of what is being selected into free view, once its panels are there: the map does not move when it
  /// stands free already (null: the map cannot, use [jumpToPosition]).
  void Function(Position)? reveal;

  /// Flies there and zooms (zoom as for [setZoom]), with the tile [lift] screen pixels above the middle; without a
  /// [duration] the view is there at once. Only the 3D map has this.
  void Function(Position, {required double zoom, double lift, Duration? duration})? flyToView;

  /// Sets the zoom (1 = default, smaller = further away).
  void Function(double)? setZoom;

  /// Where a tile is on the screen (its middle, on the ground), or null when the map cannot say.
  Offset? Function(Position)? screenOf;

  /// The same for what only paints over the map (flights of aircraft): both maps have it, nothing anchors to it.
  Offset? Function(Position)? pointOf;

  /// Moves the view so that the selected unit and [Position] do not lie under a panel (null: the map cannot).
  void Function(Position target)? keepClear;

  /// Moves the view by a screen distance, as a drag by that distance would.
  void Function(Offset)? panBy;

  /// Multiplies the zoom by a factor, about the middle of the screen.
  void Function(double)? zoomBy;

  /// Closes what the map itself has open over it; false when nothing is.
  bool Function()? closeOverlay;

  /// Where a map that left the screen looked (tile in the middle and zoom as
  /// for [setZoom]), for the map that takes its place only later; that one
  /// starts there and clears it.
  ({Position tile, double zoom})? leftView;
}
