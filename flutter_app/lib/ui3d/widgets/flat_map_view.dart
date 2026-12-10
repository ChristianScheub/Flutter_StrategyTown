import 'package:flutter/widgets.dart';
import 'package:game_core/game_core.dart';

import '../../widgets/game_map.dart' show GameMap;
import '../../widgets/mini_map.dart';

/// Where the 2D map looks: the tile in its middle and its zoom.
class FlatMapView {
  final Position center;
  final double zoom;

  const FlatMapView(this.center, this.zoom);

  /// Size of a tile of the 2D map at zoom 1 (`GameMap.tileSize`).
  static const double flatTileSize = 60;

  /// Reads the view of the 2D map below [context] without touching it: the
  /// 2D map keeps its camera to itself, but hands it to its mini map. Null
  /// if there is no 2D map with a mini map. Call it outside of build (for
  /// example from a menu callback).
  static FlatMapView? read(BuildContext context) {
    MiniMap? mini;
    void visit(Element e) {
      if (mini != null) return;
      final w = e.widget;
      if (w is MiniMap && e.findAncestorWidgetOfExactType<GameMap>() != null) {
        mini = w;
        return;
      }
      e.visitChildElements(visit);
    }

    context.visitChildElements(visit);
    final m = mini;
    if (m == null || m.viewTilesX <= 0) return null;
    // The 2D map sets viewTilesX = screen width / (tileSize * zoom).
    final width = MediaQuery.maybeSizeOf(context)?.width ?? 0;
    final zoom = width > 0 ? width / (m.viewTilesX * flatTileSize) : 1.0;
    return FlatMapView(m.camera, zoom);
  }
}
