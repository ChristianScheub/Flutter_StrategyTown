import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart' show Listenable;
import 'package:game_core/game_core.dart';

/// The camera of the realistic map: where it looks, how close, and how to move
/// it. The controls (zoom buttons, mini map) use only this interface.
abstract interface class MapCamera {
  /// The tile in the middle of the view.
  Position get centerTile;

  /// 1 is the default; 2 is twice as close.
  double get zoom;

  /// Fires whenever the centre or the zoom changes.
  Listenable get changes;

  /// Glides the view to [tile].
  void flyTo(Position tile);

  /// Sets the zoom to [zoom] (1 is the default).
  void setZoom(double zoom);

  /// Multiplies the zoom by [factor].
  void zoomBy(double factor);

  /// The tile under [screenPoint], or null where no tile is.
  Position? tileAt(Offset screenPoint);
}
