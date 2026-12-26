import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:game_core/game_core.dart';

import '../../widgets/explored_area.dart' show ExploredArea;
import '../hud/faction_view.dart';
import 'scene_painter.dart' show OwnerColors;
import 'territory_view.dart';

/// The land laid over the terrain of the [WorldPicture]: whose land each tile is as the player knows it (the live territory, see
/// [TerritoryView]: what the buildings claim, the same land the map shows close up, in every game) and the colour of each owner.
/// In a scenario the colour is the colour of the owner's faction (35 countries need more colours than a game of a few players),
/// else the colour the map gives the player's opponents.
class WorldLand {
  const WorldLand(this.view, this.colorOf, this.colorsKey);

  /// The land of [view] in the colours of the factions of the scenario [factions] (null: none), else in those of [colors].
  factory WorldLand.of(TerritoryView view, {FactionView? factions, required OwnerColors colors}) {
    if (factions == null) {
      // (the colours of the opponents follow the ones the map knows of, also those without land in the view: the key holds the colours
      // themselves, so that a picture is made again when an opponent seen later moves the palette)
      return WorldLand(view, (owner) => colors.of(owner, own: owner == view.me),
          Object.hashAll([for (final o in view.others.toList()..sort()) Object.hash(o, colors.of(o, own: false))]));
    }
    final byPlayer = {for (var i = 0; i < factions.length; i++) if (factions.players[i] != null) factions.players[i]!: i};
    return WorldLand(view, (owner) {
      final i = byPlayer[owner];
      return i == null ? colors.of(owner, own: owner == view.me) : factions.colorOf(i);
    }, identityHashCode(factions.tables));
  }

  final TerritoryView view;

  /// The colour of the land of a player.
  final ui.Color Function(String owner) colorOf;

  /// Equal for lands that are painted in the same colours (the picture is made again only when the land or the colours change).
  final Object colorsKey;
}

/// The shown world (see `ExploredArea.shownTiles`) as one small picture: a pixel for each tile, in
/// the colour of its terrain; laid over with the colour of its owner (the player's own land in
/// gold) and a darker pixel on every border between two owners ([WorldLand]).
///
/// The world overview and the mini map draw this one picture, scaled, instead of
/// hundreds of thousands of tiles. It is made again only when the shown world changes, and can be
/// made in the background (a few milliseconds a frame, see [ensure]): on the web one thread does
/// everything, and a map of Europe is 300,000 tiles. A picture that cannot be made (a backend
/// without images made on the spot, a world wider than [maxSide] tiles) leaves [image] null: those
/// who draw it then leave the land out. Listeners are told when a new image is there.
class WorldPicture extends ChangeNotifier {
  /// The widest or tallest picture, in pixels. A world larger than this is made into a picture of [maxSide] pixels with
  /// several tiles to a pixel (see [tilesPerPixel]), read from the map of the world alone, never tile by tile.
  static const int maxSide = 4096;

  /// The same for a generated world without fog of war, which may be looked at far and wide: its picture is sampled on a
  /// fixed grid, so that what it costs does not grow with what was seen.
  static const int sampledSide = 512;

  /// The time a step of a background job may take.
  static const Duration slice = Duration(milliseconds: 6);

  /// The colours of the terrain.
  static const Map<TileType, ui.Color> colors = {
    TileType.grass: ui.Color(0xFF7FA35A),
    TileType.forest: ui.Color(0xFF3E6B3A),
    TileType.water: ui.Color(0xFF3C6E9E),
    TileType.mountain: ui.Color(0xFF8C877F),
  };

  /// The colour of the water, for what lies round the picture.
  static const ui.Color sea = ui.Color(0xFF3C6E9E);

  ui.Image? image;

  /// The tile that the pixel at the top left of [image] stands for.
  int originX = 0, originY = 0;

  /// How many tiles a pixel of [image] stands for on each side (1 for a world that fits).
  int tilesPerPixel = 1;

  /// What [image] shows: the colour (ARGB) of each of its pixels, row by row, 0 where nothing is drawn.
  Uint32List? _pixels;

  /// How many images were made (for tests).
  int made = 0;

  /// The kind of the tile of each pixel (the index of the [TileType] plus 1; 0: not asked yet), kept from picture to picture
  /// while the frame and the kinds of the map stay: the land changes with the game, the ground does not.
  Uint8List _types = Uint8List(0);
  TileMap? _typesMap;
  (int, int, int, int, int)? _typesFrame;

  Uint8List _typesFor(TileMap map, (int, int, int, int, int) frame, int length) {
    final before = _typesMap;
    if (frame != _typesFrame || before == null || !TileType.values.every((kind) => TileMap.sameBy(before, map, (t) => t.type == kind))) {
      _types = Uint8List(length);
      _typesFrame = frame;
    }
    _typesMap = map;
    return _types;
  }

  Object? _key;
  _Job? _job;
  bool _disposed = false;

  /// The tiles the image covers (empty when there is none).
  ui.Rect get tiles => image == null
      ? ui.Rect.zero
      : ui.Rect.fromLTWH(originX.toDouble(), originY.toDouble(), (image!.width * tilesPerPixel).toDouble(), (image!.height * tilesPerPixel).toDouble());

  /// Whether a background job is making the next image.
  bool get busy => _job != null;

  /// Whether a background job is still working through its tiles (not once it only waits for its image).
  bool get working => _job?.timer?.isActive ?? false;

  /// Makes the image of what [explored] shows of [map], unless it is made (or being made)
  /// already. With [land] the land is laid over with the colour of its owner, with a darker pixel on every
  /// border between two owners unless [borders] is false, and the player's own land in gold unless [markOwn] is false (the mini map
  /// shows neither). The land changes with the game (every building that is built or lost), so the picture is made again then, in
  /// the background for a large world. With [background] the work is done in slices, the old image stays until the new one is
  /// there and the listeners are told; else it is done at once. Returns whether there is an image.
  bool ensure(TileMap map, ExploredArea explored,
      {WorldLand? land, bool borders = true, bool markOwn = true, bool background = false}) {
    final own = markOwn ? land?.view.me : null;
    final e = explored;
    if (e.count == 0 && !(e.showAll && e.box != null)) return image != null;
    // The map by identity for a game with fog of war (what is shown grows with what is seen); the
    // whole world is made of the map's seed and the box alone (a building does not change a tile), and of the land.
    final landKey = land == null ? null : Object.hash(identityHashCode(land.view), land.colorsKey);
    final key = e.showAll && e.box != null
        ? Object.hash('all', e.frameMinX, e.frameMaxX, e.frameMinY, e.frameMaxY, map.seed, landKey, own, borders)
        : Object.hash(e.count, e.minX, e.maxX, e.minY, e.maxY, identityHashCode(map), landKey, own, borders);
    if (key == _key && image != null) {
      // (a job for another key that is still running would put its picture over this one)
      if (_job != null && _job!.key != key) _cancel();
      return true;
    }
    if (background && _job?.key == key) return image != null;
    final w = e.frameMaxX - e.frameMinX + 1, h = e.frameMaxY - e.frameMinY + 1;
    if (w <= 0 || h <= 0) return image != null;
    // A world that is wider than the picture is read at a coarser grain, from the map of the world; a generated world has no
    // such map (and no end), so a box that is too wide is left out as before.
    final int n;
    if (map.frame == null && e.showAll && e.box != null) {
      // Powers of two, so that the grid stays where it is while the world grows.
      var step = 1;
      while ((math.max(w, h) + step - 1) ~/ step > sampledSide) {
        step *= 2;
      }
      n = step;
    } else {
      n = (math.max(w, h) + maxSide - 1) ~/ maxSide;
      if (n > 1 && map.mapTypeAt(e.frameMinX, e.frameMinY) == null) return image != null;
    }
    _cancel();
    try {
      final job = _Job(key, map, e, land, own, borders, n);
      job.types = _typesFor(map, (job.x0, job.y0, job.w, job.h, n), job.w * job.h);
      if (background) {
        _job = job;
        _schedule(job);
        return image != null;
      }
      job.step(null);
      _finish(job);
    } catch (_) {
      // No images made on the spot here: the land is left out.
      _job = null;
    }
    return image != null;
  }

  void _schedule(_Job job) {
    job.timer = Timer(Duration.zero, () {
      if (_disposed || _job != job) return;
      try {
        if (job.step(slice)) {
          if (_unchanged(job)) {
            _take(job);
          } else {
            _decode(job);
          }
        } else {
          _schedule(job);
        }
      } catch (_) {
        _job = null;
      }
    });
  }

  /// Takes over what [job] worked out. Returns whether there is another image: none is made when every pixel is as it was (the
  /// land changes with most rounds, but not where the picture shows it, or not at all).
  bool _finish(_Job job) {
    final changed = !_unchanged(job);
    if (changed) {
      final painted = _paint(job.w, job.h, job.pixels);
      image?.dispose();
      image = painted;
      made++;
    }
    _take(job);
    return changed;
  }

  bool _sameFrame(_Job job) =>
      image != null && image!.width == job.w && image!.height == job.h && originX == job.x0 && originY == job.y0 && tilesPerPixel == job.n;

  /// Whether every pixel of [job] is as [image] shows it already.
  bool _unchanged(_Job job) {
    final last = _pixels;
    return _sameFrame(job) && last != null && _equal(last, job.pixels);
  }

  /// [image] now shows what [job] worked out.
  void _take(_Job job) {
    final pixels = job.pixels;
    _pixels = pixels;
    originX = job.x0;
    originY = job.y0;
    tilesPerPixel = job.n;
    _key = job.key;
    _job = null;
  }

  /// The image of a job made in the background, straight from its pixels: nothing is painted and nothing read back (a browser
  /// pays dearly for reading a picture back). It comes a moment later, and the listeners are told then.
  void _decode(_Job job) {
    final pixels = job.pixels;
    final bytes = Uint8List(pixels.length * 4);
    for (var i = 0; i < pixels.length; i++) {
      final colour = pixels[i];
      if (colour == 0) continue;
      final at = i * 4;
      bytes[at] = colour >> 16;
      bytes[at + 1] = colour >> 8;
      bytes[at + 2] = colour;
      bytes[at + 3] = colour >>> 24;
    }
    ui.decodeImageFromPixels(bytes, job.w, job.h, ui.PixelFormat.rgba8888, (decoded) {
      // (another job, or none any more: this picture is too late)
      if (_disposed || _job != job) {
        decoded.dispose();
        return;
      }
      image?.dispose();
      image = decoded;
      made++;
      _take(job);
      notifyListeners();
    });
  }

  static bool _equal(Uint32List a, Uint32List b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// The image of [pixels] ([w] wide and [h] high), made on the spot.
  static ui.Image _paint(int w, int h, Uint32List pixels) {
    // One pixel for each tile: a square point on its pixel. The pixels of one colour in one call, a call for every tile would
    // cost more than all the rest. (Counted first, so that the points go straight into their arrays.)
    final counts = <int, int>{};
    for (var i = 0; i < pixels.length; i++) {
      if (pixels[i] != 0) counts[pixels[i]] = (counts[pixels[i]] ?? 0) + 1;
    }
    final points = {for (final e in counts.entries) e.key: Float32List(e.value * 2)};
    final filled = <int, int>{};
    for (var i = 0; i < pixels.length; i++) {
      final colour = pixels[i];
      if (colour == 0) continue;
      final at = filled[colour] ?? 0;
      points[colour]!
        ..[at] = i % w + 0.5
        ..[at + 1] = i ~/ w + 0.5;
      filled[colour] = at + 2;
    }
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final paint = ui.Paint()
      ..strokeWidth = 1
      ..strokeCap = ui.StrokeCap.square;
    for (final entry in points.entries) {
      paint.color = ui.Color(entry.key);
      canvas.drawRawPoints(ui.PointMode.points, entry.value, paint);
    }
    final picture = recorder.endRecording();
    final made = picture.toImageSync(w, h);
    picture.dispose();
    return made;
  }

  void _cancel() {
    _job?.timer?.cancel();
    _job = null;
  }

  @override
  void dispose() {
    _disposed = true;
    _cancel();
    image?.dispose();
    image = null;
    _pixels = null;
    _key = null;
    super.dispose();
  }
}

/// The making of one image, in steps.
class _Job {
  final Object key;
  final TileMap map;
  final WorldLand? land;
  final String? own;
  final bool borders;

  /// The tile at the top left of the picture, how many tiles a pixel stands for on each side and the size of the picture.
  final int x0, y0, n, w, h;

  /// The last tile of the frame (a pixel at the edge samples inside it).
  final int xMax, yMax;
  Timer? timer;

  /// What is made of the tiles: the explored ones of a game with fog of war (a copy, for they
  /// grow meanwhile), else every pixel of the picture, row by row.
  final List<Position>? _list;
  int _next = 0;
  final int _total;

  /// The colour of each pixel, row by row (0: nothing drawn there).
  late final Uint32List pixels = Uint32List(w * h);
  final List<int> _colours = [];

  /// The owner of each pixel, where every owned tile is known at once (a picture of a tile a pixel, nothing hidden): the
  /// land has a third of the tiles of the picture, and asking the territory about every one of them costs more.
  late final List<String?>? _owned = () {
    final view = land?.view;
    if (view == null || view.isMasked || n != 1) return null;
    final out = List<String?>.filled(w * h, null);
    for (final (p, owner) in view.land) {
      final px = p.x - x0, py = p.y - y0;
      if (px >= 0 && py >= 0 && px < w && py < h) out[py * w + px] = owner;
    }
    return out;
  }();

  /// See [WorldPicture._types].
  late final Uint8List types;
  String? _lastOwner;
  int _lastNumber = -1;

  /// The owners met so far, by number (the number is in the colour key).
  final List<String> _owners = [];
  final Map<String, int> _ownerNumber = {};

  _Job(this.key, this.map, ExploredArea e, this.land, this.own, this.borders, this.n)
      // A sampled picture starts on its grid.
      : x0 = map.frame == null && n > 1 ? (e.frameMinX / n).floor() * n : e.frameMinX,
        y0 = map.frame == null && n > 1 ? (e.frameMinY / n).floor() * n : e.frameMinY,
        xMax = e.frameMaxX,
        yMax = e.frameMaxY,
        w = (e.frameMaxX - (map.frame == null && n > 1 ? (e.frameMinX / n).floor() * n : e.frameMinX) + n) ~/ n,
        h = (e.frameMaxY - (map.frame == null && n > 1 ? (e.frameMinY / n).floor() * n : e.frameMinY) + n) ~/ n,
        _list = e.showAll && e.box != null ? null : e.tiles.toList(),
        _total = e.showAll && e.box != null
            ? ((e.frameMaxX - (map.frame == null && n > 1 ? (e.frameMinX / n).floor() * n : e.frameMinX) + n) ~/ n) *
                ((e.frameMaxY - (map.frame == null && n > 1 ? (e.frameMinY / n).floor() * n : e.frameMinY) + n) ~/ n)
            : e.count;

  int _colourOf(int k) {
    while (k >= _colours.length) {
      _colours.add(0);
    }
    var colour = _colours[k];
    if (colour == 0) colour = _colours[k] = _colourFor(k);
    return colour;
  }

  int _colourFor(int k) {
        final base = WorldPicture.colors[TileType.values[(k >> 1) & 3]]!;
        final i = (k >> 3) - 1;
        final land = this.land;
        if (land == null || i < 0) return base.toARGB32();
        final owner = _owners[i];
        final mine = owner == own;
        final tinted = FactionView.tint(base, land.colorOf(owner), own: mine);
        return (k & 1 == 1 ? FactionView.border(tinted, own: mine) : tinted).toARGB32();
  }

  /// The pixel ([px], [py]) stands for the tile in the middle of its block of [n] x [n] tiles.
  void _addPixel(int px, int py) {
    if (px < 0 || py < 0 || px >= w || py >= h) return;
    final x = math.min(x0 + px * n + n ~/ 2, xMax), y = math.min(y0 + py * n + n ~/ 2, yMax);
    // A world that fits is read tile by tile as ever (its forests and the changes of the game); a larger one from its map.
    final at = py * w + px;
    var type = types[at];
    if (type == 0) {
      // A generated world is looked at without keeping its tiles.
      type = types[at] = 1 + (map.frame == null ? map.terrainAt(x, y) : n == 1 ? map.getTileAt(x, y).type : map.mapTypeAt(x, y) ?? TileType.water).index;
    }
    var k = (type - 1) << 1;
    final land = this.land;
    if (land != null) {
      final view = land.view;
      final owned = _owned;
      // (the pixel stands for its tile; at the edge of the frame it may stand for one inside it)
      final owner = owned != null && x == x0 + px && y == y0 + py ? owned[at] : view.ownerAt(x, y);
      var i = -1;
      var border = false;
      if (owner != null) {
        // (a tile's neighbour in the row has mostly the same owner)
        if (!identical(owner, _lastOwner)) {
          _lastOwner = owner;
          _lastNumber = _ownerNumber[owner] ??= (_owners..add(owner)).length - 1;
        }
        i = _lastNumber;
        if (borders) {
          for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
            final other = view.ownerAt(x + dx * n, y + dy * n);
            if (other != null && other != owner) {
              border = true;
              break;
            }
          }
        }
      }
      k = ((i + 1) << 3) | k | (border ? 1 : 0);
    }
    pixels[at] = _colourOf(k);
  }

  /// Does tiles for [budget] (all of them when null). Returns whether it is done.
  bool step(Duration? budget) {
    final watch = Stopwatch()..start();
    final list = _list;
    while (_next < _total) {
      // (the place of the pixel is counted on: a division for each of some hundred thousand pixels shows in a browser)
      var px = _next % w, py = _next ~/ w;
      // (a sampled pixel may cost a new piece of the world: the clock is asked more often then)
      final batch = map.frame == null && n > 1 ? 32 : 512;
      for (var c = 0; c < batch && _next < _total; c++, _next++) {
        if (list != null) {
          final p = list[_next];
          // Of the explored tiles only those a pixel stands for are drawn (all of them when a pixel is a tile).
          final dx = p.x - x0, dy = p.y - y0;
          if (n == 1) {
            _addPixel(dx, dy);
          } else if (dx % n == n ~/ 2 && dy % n == n ~/ 2) {
            _addPixel(dx ~/ n, dy ~/ n);
          }
        } else {
          _addPixel(px, py);
          if (++px == w) {
            px = 0;
            py++;
          }
        }
      }
      if (budget != null && watch.elapsed >= budget) break;
    }
    return _next >= _total;
  }
}
