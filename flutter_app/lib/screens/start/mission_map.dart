// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../ui3d/hud/hud_style.dart';
import '../../ui3d/widgets/mini_map_3d.dart' show MiniMapFit;

/// Whose a place on the map is; each has its own shape and colour.
enum MapSide {
  own(Color(0xFF5B9BE6)),
  ally(Color(0xFF8FD48A)),
  enemy(Color(0xFFE5574B));

  const MapSide(this.color);
  final Color color;
}

/// The units and buildings the map of [mission] shows: all that is placed at the start, without the enemy's where
/// the mission has fog of war. A side that is neither at war nor allied counts as [MapSide.ally].
List<({MapSide side, Piece piece})> missionMapPlaces(Scenario mission) {
  final start = mission.start as PlacedStart;
  final own = start.sides.firstWhere((s) => !s.seat.isAi).seat.id;
  MapSide sideOf(Side s) => s.seat.id == own
      ? MapSide.own
      : mission.wars.any((w) => w.members.contains(own) && w.members.contains(s.seat.id))
          ? MapSide.enemy
          : MapSide.ally;
  return [
    for (final side in start.sides)
      if (!(start.fogOfWar && sideOf(side) == MapSide.enemy))
        for (final piece in side.pieces) (side: sideOf(side), piece: piece),
  ];
}

/// A still picture of the map of [mission], turned like the maps of the game. Own places are circles, the enemy's
/// diamonds, others squares.
class MissionMap extends StatelessWidget {
  final Scenario mission;

  const MissionMap({super.key, required this.mission});

  @override
  Widget build(BuildContext context) {
    final start = mission.start as PlacedStart;
    return Semantics(
      label: context.t('campaignScreens:map'),
      image: true,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: AspectRatio(
            // (a turned map is twice as wide as high)
            aspectRatio: 2,
            child: Container(
              key: const ValueKey('mission-map'),
              clipBehavior: Clip.antiAlias,
              decoration: HudStyle.box(),
              child: CustomPaint(painter: _MissionMapPainter(start.rows, missionMapPlaces(mission))),
            ),
          ),
        ),
      ),
    );
  }
}

class _MissionMapPainter extends CustomPainter {
  final List<String> rows;
  final List<({MapSide side, Piece piece})> places;

  _MissionMapPainter(this.rows, this.places);

  /// The characters of `SketchWorld`.
  static const Map<String, Color> _ground = {
    '.': Color(0xFF5D8A4C),
    '~': Color(0xFF2C5F85),
    '^': Color(0xFF8A8580),
    'I': Color(0xFF8D6E63),
    'f': Color(0xFF2F5D3D),
    's': Color(0xFFA7A9AC),
    'w': Color(0xFFB9A456),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final width = rows.first.length, height = rows.length;
    final fit = MiniMapFit.of(0, 0, width.toDouble(), height.toDouble(), size, margin: 4);
    canvas.save();
    canvas.transform(fit.matrix);
    final ground = Paint()..isAntiAlias = false;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        // (a little over one tile, so that no seam shows)
        canvas.drawRect(Rect.fromLTWH(x.toDouble(), y.toDouble(), 1.04, 1.04), ground..color = _ground[rows[y][x]] ?? _ground['.']!);
      }
    }
    canvas.restore();
    for (final (:side, :piece) in places) {
      final at = fit.toBox(piece.x + .5, piece.y + .5);
      final city = piece.building == BuildingType.cityCenter;
      final r = city ? 6.0 : (piece.unit != null ? 3.5 : 2.5);
      final shape = switch (side) {
        MapSide.own => (Path()..addOval(Rect.fromCircle(center: at, radius: r))),
        MapSide.ally => (Path()..addRect(Rect.fromCircle(center: at, radius: r * .85))),
        MapSide.enemy => (Path()
          ..addPolygon([at.translate(0, -r * 1.3), at.translate(r * 1.3, 0), at.translate(0, r * 1.3), at.translate(-r * 1.3, 0)], true)),
      };
      canvas.drawPath(shape, Paint()..color = side.color);
      canvas.drawPath(
          shape,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = city ? 2 : 1
            ..color = city ? HudStyle.text : const Color(0xCC000000));
    }
  }

  @override
  bool shouldRepaint(_MissionMapPainter old) => old.rows != rows;
}
