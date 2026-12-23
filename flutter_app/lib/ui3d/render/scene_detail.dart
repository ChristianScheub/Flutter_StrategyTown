import 'package:game_core/game_core.dart';

import 'scene.dart';

/// What of the things standing on the map is shown at a zoom: the further the camera is out the less, one after the other and in the order of
/// their weight, so that the same map is seen with less on it (and the camera has less to draw where there is most to see). Outposts go first
/// (farms, mines, camps), then the walls and the rest of the buildings, then the units, and the city centres last, when they are only a few
/// pixels wide. Each thing has a threshold of its own, spread over the range of its group by its tile, so that a field thins out bit by bit
/// instead of going at one zoom; nothing comes back and goes again as the zoom moves one way.
abstract final class SceneDetail {
  /// Outposts and the deposit marks: all of them from [outpostsAll] on, none below [outpostsNone].
  static const double outpostsAll = 0.55, outpostsNone = 0.3;

  /// Walls and the other buildings: all of them from [buildingsAll] on, none below [buildingsNone].
  static const double buildingsAll = 0.36, buildingsNone = 0.24;

  /// Units: all of them from [unitsAll] on, none below [unitsNone].
  static const double unitsAll = 0.12, unitsNone = 0.08;

  /// City centres: all of them from [citiesAll] on, none below [citiesNone] (a city is about 60 base pixels wide: 4 on the screen there).
  static const double citiesAll = 0.09, citiesNone = 0.06;

  /// From this zoom on land units are drawn with all their details; further out only with what can still be seen there (see
  /// [ModelPainter]).
  static const double unitDetailsFrom = 0.8;

  /// Whether [o] is shown at [zoom].
  static bool shows(SceneObject o, double zoom) {
    switch (o.kind) {
      case SceneKind.unit:
        return zoom >= _threshold(o.position, unitsNone, unitsAll);
      case SceneKind.mine:
        return zoom >= _threshold(o.position, outpostsNone, outpostsAll);
      case SceneKind.building:
        final type = o.building!.type;
        if (type == BuildingType.cityCenter) return zoom >= _threshold(o.position, citiesNone, citiesAll);
        final outpost = type == BuildingType.farm || type == BuildingType.lumberCamp || type == BuildingType.mine;
        return outpost
            ? zoom >= _threshold(o.position, outpostsNone, outpostsAll)
            : zoom >= _threshold(o.position, buildingsNone, buildingsAll);
    }
  }

  /// The zoom from which the thing on [p] is shown: between [low] and [high], a fixed place in the range for each tile.
  static double _threshold(Position p, double low, double high) {
    final h = (p.x * 73856093) ^ (p.y * 19349663);
    return low + (high - low) * ((h & 1023) / 1024);
  }
}
