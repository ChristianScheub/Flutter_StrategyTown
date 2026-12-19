import 'package:flutter/foundation.dart' show listEquals, mapEquals, setEquals;
import 'package:game_core/game_core.dart';

import '../../ui3d/render/city_zones.dart' show CityZoneView;
import '../../ui3d/render/scene_painter.dart' show OwnerColors;
import '../../widgets/founding_view.dart' show FoundingCity, FoundingView;
import 'ground_shapes.dart';
import 'overlay_plan.dart';
import 'overlay_style.dart';

/// The zones round cities and the founding view, lying on the ground: own city
/// tiles (gold fill, solid edge), their countryside (dashed edge), other
/// players' city tiles (their colour, dashed edge), free building spots (a ring)
/// and, while a settler is selected, the free founding sites and the red zone
/// round each known city.
class ZonesPlan extends OverlayPlan {
  final Set<Position> own;
  final Set<Position> countryside;

  /// Tile of another player's city -> its colour (0xAARRGGBB).
  final Map<Position, int> foreign;
  final List<Position> spots;

  final Set<Position> sites;
  final List<Position> cityCentres;
  final int gap;

  const ZonesPlan({
    this.own = const {},
    this.countryside = const {},
    this.foreign = const {},
    this.spots = const [],
    this.sites = const {},
    this.cityCentres = const [],
    this.gap = 0,
  });

  bool get isEmpty =>
      own.isEmpty && countryside.isEmpty && foreign.isEmpty && spots.isEmpty && sites.isEmpty && cityCentres.isEmpty;

  /// Null when there is nothing to draw.
  static ZonesPlan? of(CityZoneView? zones, FoundingView? founding) {
    final colors = OwnerColors.of(zones?.foreign.values.toSet() ?? const {});
    final plan = ZonesPlan(
      own: zones?.own ?? const {},
      countryside: zones?.countryside ?? const {},
      foreign: {
        for (final e in zones?.foreign.entries ?? const <MapEntry<Position, String>>[])
          e.key: colors.of(e.value, own: false).toARGB32(),
      },
      spots: zones?.spots ?? const [],
      sites: founding?.sites ?? const {},
      cityCentres: [for (final c in founding?.cities ?? const <FoundingCity>[]) c.position],
      gap: founding?.gap ?? 0,
    );
    return plan.isEmpty ? null : plan;
  }

  @override
  bool operator ==(Object other) =>
      other is ZonesPlan &&
      other.gap == gap &&
      setEquals(other.own, own) &&
      setEquals(other.countryside, countryside) &&
      mapEquals(other.foreign, foreign) &&
      listEquals(other.spots, spots) &&
      setEquals(other.sites, sites) &&
      listEquals(other.cityCentres, cityCentres);

  @override
  int get hashCode => Object.hash(own.length, countryside.length, foreign.length, spots.length, sites.length, gap);

  @override
  Iterable<void> build(ShapeBuffer out, HeightFn h) sync* {
    final shadow = OverlayStyle.c(OverlayStyle.shadow, 0.4);
    final gold = OverlayStyle.c(OverlayStyle.zoneGold, 0.9);
    // Countryside: a dashed edge round city and countryside together.
    if (countryside.isNotEmpty) {
      final rim = rimSegments({...countryside, ...own});
      GroundShapes.edges(out, h, rim, 0.13, shadow, dashed: true, lift: 0.025);
      GroundShapes.edges(out, h, rim, 0.07, gold, dashed: true, lift: 0.035);
      yield null;
    }
    // Own city tiles: a light gold fill and a solid edge.
    var n = 0;
    for (final p in capTiles(own)) {
      GroundShapes.tile(out, h, p.x, p.y, OverlayStyle.c(OverlayStyle.zoneGold, 0.16), lift: 0.02);
      if (++n % 40 == 0) yield null;
    }
    if (own.isNotEmpty) {
      final rim = rimSegments(own);
      GroundShapes.edges(out, h, rim, 0.17, OverlayStyle.c(OverlayStyle.shadow, 0.5), lift: 0.03);
      GroundShapes.edges(out, h, rim, 0.09, OverlayStyle.c(OverlayStyle.zoneGold, 1), lift: 0.04);
      yield null;
    }
    // Other players' cities: their colour, a dashed edge.
    final byColor = <int, Set<Position>>{};
    foreign.forEach((p, c) => (byColor[c] ??= {}).add(p));
    for (final e in byColor.entries) {
      for (final p in capTiles(e.value)) {
        GroundShapes.tile(out, h, p.x, p.y, OverlayStyle.c(e.key, 0.18), lift: 0.02);
      }
      final rim = rimSegments(e.value);
      GroundShapes.edges(out, h, rim, 0.14, shadow, dashed: true, lift: 0.03);
      GroundShapes.edges(out, h, rim, 0.08, OverlayStyle.c(e.key, 1), dashed: true, lift: 0.04);
      yield null;
    }
    // Free tiles to build on: a gold ring on a dark disc.
    for (final p in spots) {
      final x = p.x.toDouble(), z = p.y.toDouble();
      GroundShapes.disc(out, h, x, z, 0.3, OverlayStyle.c(0xFF131A24, 0.9), lift: 0.05);
      GroundShapes.circle(out, h, x, z, 0.3, 0.06, gold, lift: 0.06);
      GroundShapes.box(out, h, x, z, 0.06, 0.16, 0.06, gold, up: 0.0);
      yield null;
    }
    // Founding view: the free sites, and the zone round each known city.
    for (final p in capTiles(sites)) {
      GroundShapes.tile(out, h, p.x, p.y, OverlayStyle.c(OverlayStyle.foundingFree, 0.26), inset: 0.14, lift: 0.045);
    }
    if (sites.isNotEmpty) yield null;
    for (final c in cityCentres) {
      final zone = <Position>{
        for (var dx = -(gap - 1); dx <= gap - 1; dx++)
          for (var dy = -(gap - 1 - dx.abs()); dy <= gap - 1 - dx.abs(); dy++) Position(x: c.x + dx, y: c.y + dy),
      };
      for (final p in capTiles(zone)) {
        GroundShapes.tile(out, h, p.x, p.y, OverlayStyle.c(OverlayStyle.foundingBlock, 0.14), lift: 0.015);
      }
      yield null;
      final r = gap - 0.5;
      final x = c.x.toDouble(), z = c.y.toDouble();
      final diamond = [(x + r, z), (x, z + r), (x - r, z), (x, z - r), (x + r, z)];
      GroundShapes.dashed(out, h, diamond, 0.16, shadow, dash: 0.5, gap: 0.35, lift: 0.03);
      GroundShapes.dashed(out, h, diamond, 0.09, OverlayStyle.c(OverlayStyle.foundingBlock, 1),
          dash: 0.5, gap: 0.35, lift: 0.04);
      yield null;
    }
  }
}
