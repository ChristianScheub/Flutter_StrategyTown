// The map of a scenario: the land of its factions and where their cities stand
// at the start.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../../services/map_assets.dart';
import '../../hud/hud_style.dart';

const _sea = Color(0xFF15324A), _noOne = Color(0xFF56604F);

/// The colour of a faction on the map and in the list: its own, else one by its
/// place in the list (steps round the colour wheel keep neighbours in it apart).
Color factionColour(Faction faction, int index) => faction.colour != null
    ? Color(faction.colour!)
    : HSVColor.fromAHSV(1, (index * 137.5) % 360, 0.5, index.isEven ? 0.74 : 0.6).toColor();

/// With more sides than this only the capitals are marked: all cities would
/// cover the map.
const mapMostSidesWithCities = 16;

/// Loads the map of [start] when needed and draws it; a quiet box until then,
/// and when it cannot be loaded.
class ScenarioMap extends StatefulWidget {
  final SiteStart start;
  final double height;

  const ScenarioMap({super.key, required this.start, required this.height});

  @override
  State<ScenarioMap> createState() => _ScenarioMapState();
}

class _ScenarioMapState extends State<ScenarioMap> {
  late Future<RegionLayer> _layer = _load();

  Future<RegionLayer> _load() async {
    final start = widget.start;
    await Maps.ensureLoaded(start.mapId, layerId: start.regions, loader: loadMapAsset);
    return Maps.layerOf(start.regions);
  }

  @override
  void didUpdateWidget(ScenarioMap old) {
    super.didUpdateWidget(old);
    if (old.start != widget.start) _layer = _load();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
          color: _sea,
          height: widget.height,
          child: FutureBuilder<RegionLayer>(
            future: _layer,
            builder: (context, loaded) {
              final layer = loaded.data;
              if (layer == null) {
                return const Center(child: Icon(Icons.map_outlined, color: HudStyle.muted, size: 40));
              }
              return CustomPaint(
                key: const ValueKey('codex-scenario-map'),
                size: Size.infinite,
                painter: ScenarioMapPainter(widget.start, layer),
              );
            },
          ),
        ),
      );
}

/// The raster of a layer in the factions' colours, cropped to their land, with
/// a dot on each start city (a bigger one on a capital).
class ScenarioMapPainter extends CustomPainter {
  final SiteStart start;
  final RegionLayer layer;

  const ScenarioMapPainter(this.start, this.layer);

  /// The land of a layer as rectangles by colour, worked out once: the raster
  /// has too many tiles to read at every frame.
  static final Expando<Map<Object, _Land>> _lands = Expando();

  @override
  void paint(Canvas canvas, Size size) {
    final land = (_lands[layer] ??= {})[start] ??= _Land.of(start, layer);
    final cell = (size.width / land.width < size.height / land.height
            ? size.width / land.width
            : size.height / land.height) *
        0.96;
    final origin = Offset((size.width - land.width * cell) / 2, (size.height - land.height * cell) / 2);
    Offset at(num x, num y) => origin + Offset((x - land.left) * cell, (y - land.top) * cell);

    final paint = Paint()..isAntiAlias = false;
    for (final run in land.runs) {
      paint.color = run.colour;
      // A little more than a tile, so that no seam shows between the rows.
      canvas.drawRect(at(run.x, run.y) & Size(run.length * cell + 0.6, cell + 0.6), paint);
    }

    final dot = (size.shortestSide / 110).clamp(1.6, 3.2);
    final ring = Paint()..color = const Color(0xFF101826);
    final fill = Paint()..color = const Color(0xFFFFFFFF);
    for (final faction in land.factions) {
      // The capital last, over the others.
      final marked = land.factions.length > mapMostSidesWithCities ? faction.sites.take(1).length : faction.sites.length;
      for (var i = marked - 1; i >= 0; i--) {
        final centre = at(faction.sites[i].x + 0.5, faction.sites[i].y + 0.5);
        final radius = land.factions.length > mapMostSidesWithCities
            ? dot
            : (i == 0 ? dot * 1.5 : dot * 0.75);
        canvas.drawCircle(centre, radius + 1, ring);
        canvas.drawCircle(centre, radius, fill);
      }
    }
  }

  @override
  bool shouldRepaint(ScenarioMapPainter old) => old.start != start || old.layer != layer;
}

/// The drawing of one start on one layer, in tiles.
class _Land {
  final List<({int x, int y, int length, Color colour})> runs;
  final List<FactionStart> factions;
  final int left, top, width, height;

  _Land(this.runs, this.factions, this.left, this.top, this.width, this.height);

  factory _Land.of(SiteStart start, RegionLayer layer) {
    final factions = CodexScenarios.factionsOf(start, layer);
    final territory = FactionTerritory(layer, [for (final f in factions) f.faction]);
    final colours = [for (var i = 0; i < factions.length; i++) factionColour(factions[i].faction, i)];
    final frame = layer.frame;

    // Crop to the land the factions hold, so that the map is not mostly sea.
    var left = frame.maxX, right = frame.minX, top = frame.maxY, bottom = frame.minY;
    for (var y = frame.minY; y <= frame.maxY; y++) {
      for (var x = frame.minX; x <= frame.maxX; x++) {
        if (territory.factionIndexAt(x, y) < 0) continue;
        if (x < left) left = x;
        if (x > right) right = x;
        if (y < top) top = y;
        if (y > bottom) bottom = y;
      }
    }
    if (left > right) {
      left = frame.minX;
      right = frame.maxX;
      top = frame.minY;
      bottom = frame.maxY;
    }

    // Some room beside the crop too: a wide box shows the land next to it.
    final margin = right - left;
    final runs = <({int x, int y, int length, Color colour})>[];
    for (var y = top; y <= bottom; y++) {
      Color? colour;
      var from = 0;
      final end = frame.maxX < right + margin ? frame.maxX : right + margin;
      for (var x = frame.minX > left - margin ? frame.minX : left - margin; x <= end + 1; x++) {
        Color? here;
        if (x <= end && layer.rasterAt(x, y) != RegionLayer.none) {
          final i = territory.factionIndexAt(x, y);
          here = i < 0 ? _noOne : colours[i];
        }
        if (here == colour) continue;
        if (colour != null) runs.add((x: from, y: y, length: x - from, colour: colour));
        colour = here;
        from = x;
      }
    }
    return _Land(runs, factions, left, top, right - left + 1, bottom - top + 1);
  }
}
