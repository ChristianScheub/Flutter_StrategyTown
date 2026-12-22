import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show Canvas, Paint, Rect;

import '../camera/iso_camera.dart';
import '../theme/ui3d_theme.dart';
import 'profile.dart';
import 'terrain_chunk.dart';
import 'terrain_field.dart';
import 'terrain_layer_painter.dart' show TerrainStill;

/// The picture of the whole world ([WorldPicture]) as the stand-in of the chunks the terrain has not made yet: coming near from the far
/// view the terrain is made chunk by chunk, and a chunk that is not there shows the land of the picture (blurred, in the colours of its
/// owners) instead of a plain patch, so that the far view turns into the terrain without a dark flash.
class TerrainBackdrop {
  const TerrainBackdrop(this.image, this.tiles, this.tilesPerPixel);

  final ui.Image image;

  /// The tiles the picture covers, and how many tiles a pixel of it stands for on each side.
  final Rect tiles;
  final int tilesPerPixel;
}

/// Numbers of the last terrain frame (for the debug overlay and tests).
class TerrainStats {
  int chunksVisible = 0;
  int chunksBuilt = 0;
  int chunksPending = 0;
  int imagesMade = 0;
  int imageBytes = 0;
  int cachedChunks = 0;
  bool usedImages = false;
}

class _ChunkEntry {
  int signature;
  Object mapVersion;
  int seenVersion;
  ui.Picture picture;
  ui.Image? image;
  double imageScale = 0;
  int lastUsed = 0;

  _ChunkEntry(this.signature, this.mapVersion, this.seenVersion, this.picture);

  int get imageBytes => image == null ? 0 : image!.width * image!.height * 4;

  void disposeImage() {
    image?.dispose();
    image = null;
    imageScale = 0;
  }

  void dispose() {
    disposeImage();
    picture.dispose();
  }
}

/// Draws the terrain of the visible chunks. Chunks are recorded once into a
/// picture and, when zoomed out, rasterised into an image at a resolution
/// that fits the zoom; a frame then only draws one image per chunk.
///
/// The renderer owns its caches; call [dispose] when done.
class TerrainRenderer {
  /// Most time spent building chunks in one frame; the rest follows in the
  /// next frames (missing chunks show a plain placeholder meanwhile).
  final Duration buildBudget;

  /// Images of chunks are dropped (least recently used first) above this.
  final int imageBudgetBytes;

  /// Above this pixel ratio chunks are drawn as pictures (sharp when close,
  /// where only a few chunks are on the screen). Below it every chunk is one
  /// image: a frame costs one textured quad per chunk.
  static const double pictureAbove = 1.0;

  TerrainRenderer({
    this.buildBudget = const Duration(milliseconds: 7),
    this.imageBudgetBytes = 96 * 1024 * 1024,
  });

  final Map<(int, int), _ChunkEntry> _chunks = {};
  int _frame = 0;
  bool _imagesWork = true;
  final TerrainStats stats = TerrainStats();

  /// Whether chunks are still missing or out of date after the last paint.
  bool get hasPending => stats.chunksPending > 0;

  /// The resolution an image needs for [pixelScale] screen pixels per base
  /// pixel: the next step up in steps of the square root of two (at most
  /// [pictureAbove]).
  static double imageScaleFor(double pixelScale) {
    final steps = (math.log(pixelScale) / math.ln2 * 2).ceil();
    return math.pow(2, steps / 2).toDouble().clamp(1 / 16, pictureAbove);
  }

  /// The chunks that may be visible for [camera], back to front.
  static List<(int, int)> visibleChunks(IsoCamera camera) {
    final tiles = camera.visibleTiles(maxZ: TerrainField.maxHeight, above: 30);
    final (c0x, c0y) = TerrainChunk.chunkOf(tiles.minX, tiles.minY);
    final (c1x, c1y) = TerrainChunk.chunkOf(tiles.maxX, tiles.maxY);
    final view = camera.visibleBase;
    final out = <(int, int)>[];
    for (var cy = c0y - 1; cy <= c1y; cy++) {
      for (var cx = c0x - 1; cx <= c1x; cx++) {
        if (TerrainChunk.bounds(cx, cy).overlaps(view)) out.add((cx, cy));
      }
    }
    out.sort((a, b) {
      final d = (a.$1 + a.$2).compareTo(b.$1 + b.$2);
      return d != 0 ? d : a.$1.compareTo(b.$1);
    });
    return out;
  }

  /// Draws the terrain. The canvas must already be in base pixels (the
  /// camera's transform applied). [mapVersion] must change whenever the map
  /// may have changed (the map object itself), [seenVersion] whenever what
  /// the player has seen changed.
  void paint(
    Canvas canvas,
    IsoCamera camera, {
    required double devicePixelRatio,
    required TileLookup tileAt,
    SeenLookup? seen,
    required Object mapVersion,
    int seenVersion = 0,
    TerrainBackdrop? backdrop,
  }) {
    _frame++;
    final watch = Stopwatch()..start();
    final chunks = visibleChunks(camera);
    final pixelScale = camera.zoom * devicePixelRatio;
    final useImages = _imagesWork && pixelScale <= pictureAbove;
    final wantScale = imageScaleFor(pixelScale);
    final paint = Paint()..filterQuality = ui.FilterQuality.low;
    stats
      ..chunksVisible = chunks.length
      ..chunksBuilt = 0
      ..chunksPending = 0
      ..imagesMade = 0
      ..usedImages = useImages;

    for (final key in chunks) {
      final (cx, cy) = key;
      final bounds = TerrainChunk.bounds(cx, cy);
      var entry = _chunks[key];
      final mayBuild = stats.chunksBuilt == 0 || watch.elapsed < buildBudget;

      if (entry != null && (entry.mapVersion != mapVersion || entry.seenVersion != seenVersion)) {
        // The map or the seen area changed: is this chunk affected?
        if (!mayBuild) {
          stats.chunksPending++;
        } else {
          final sig = TerrainChunk.signature(cx, cy, tileAt, seen);
          if (sig == entry.signature) {
            entry
              ..mapVersion = mapVersion
              ..seenVersion = seenVersion;
          } else {
            entry.dispose();
            _chunks.remove(key);
            entry = null;
          }
        }
      }
      if (entry == null) {
        if (mayBuild) {
          final t0 = watch.elapsedMicroseconds;
          final sig = TerrainChunk.signature(cx, cy, tileAt, seen);
          final t1 = watch.elapsedMicroseconds;
          entry = _ChunkEntry(sig, mapVersion, seenVersion, TerrainChunk.record(cx, cy, tileAt, seen));
          Ui3dProfile.signatureUs += t1 - t0;
          Ui3dProfile.recordUs += watch.elapsedMicroseconds - t1;
          Ui3dProfile.records++;
          _chunks[key] = entry;
          stats.chunksBuilt++;
        } else {
          stats.chunksPending++;
          _placeholder(canvas, cx, cy, backdrop);
          continue;
        }
      }
      entry.lastUsed = _frame;

      if (useImages) {
        // An image one step (square root of two) sharper than needed is
        // kept and drawn smaller, so zooming out makes fewer new images; a
        // blurrier one, or a sharper one (memory), is made again.
        final fits = entry.image != null && entry.imageScale >= wantScale && entry.imageScale <= wantScale * 1.42;
        if (!fits && (watch.elapsed < buildBudget || entry.image == null)) {
          _makeImage(entry, bounds, wantScale);
        } else if (!fits) {
          stats.chunksPending++;
        }
      }
      final image = useImages ? entry.image : null;
      if (image != null) {
        canvas.drawImageRect(
          image,
          Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
          Rect.fromLTWH(bounds.left, bounds.top, image.width / entry.imageScale, image.height / entry.imageScale),
          paint,
        );
      } else {
        canvas.save();
        canvas.translate(bounds.left, bounds.top);
        canvas.drawPicture(entry.picture);
        canvas.restore();
      }
    }
    _evict();
    Ui3dProfile.terrainUs += watch.elapsedMicroseconds;
    Ui3dProfile.paints++;
  }

  void _makeImage(_ChunkEntry entry, Rect bounds, double scale) {
    final watch = Stopwatch()..start();
    try {
      final w = (bounds.width * scale).ceil(), h = (bounds.height * scale).ceil();
      final recorder = ui.PictureRecorder();
      final c = Canvas(recorder);
      c.scale(scale);
      c.drawPicture(entry.picture);
      final pic = recorder.endRecording();
      final img = pic.toImageSync(w, h);
      pic.dispose();
      entry.disposeImage();
      entry
        ..image = img
        ..imageScale = scale;
      stats.imagesMade++;
      Ui3dProfile.imageUs += watch.elapsedMicroseconds;
      Ui3dProfile.images++;
    } catch (_) {
      // Some backends cannot make images synchronously: draw pictures.
      _imagesWork = false;
    }
  }

  void _placeholder(Canvas canvas, int cx, int cy, TerrainBackdrop? backdrop) {
    const s = TerrainChunk.size;
    final x0 = cx * s, y0 = cy * s;
    if (backdrop != null && _drawBackdrop(canvas, x0, y0, backdrop)) return;
    final path = ui.Path()
      ..addPolygon([
        IsoProjection.toBase(x0.toDouble(), y0.toDouble()),
        IsoProjection.toBase((x0 + s).toDouble(), y0.toDouble()),
        IsoProjection.toBase((x0 + s).toDouble(), (y0 + s).toDouble()),
        IsoProjection.toBase(x0.toDouble(), (y0 + s).toDouble()),
      ], true);
    canvas.drawPath(path, Paint()..color = Ui3dTheme.grass.withValues(alpha: 0.35));
  }

  /// Draws the part of the picture of the world that lies under the chunk (the square of [TerrainChunk.size] tiles from [x0], [y0]) in
  /// the projection of the map. False when there is none (the chunk is outside the picture) or it cannot be drawn.
  bool _drawBackdrop(Canvas canvas, int x0, int y0, TerrainBackdrop b) {
    const s = TerrainChunk.size;
    final tiles = Rect.fromLTWH(x0.toDouble(), y0.toDouble(), s.toDouble(), s.toDouble()).intersect(b.tiles);
    if (tiles.width <= 0 || tiles.height <= 0) return false;
    final n = b.tilesPerPixel.toDouble();
    final src = Rect.fromLTRB((tiles.left - b.tiles.left) / n, (tiles.top - b.tiles.top) / n, (tiles.right - b.tiles.left) / n,
        (tiles.bottom - b.tiles.top) / n);
    canvas.save();
    try {
      // Tiles to base pixels: the projection of the map (x to the right and down, y to the left and down).
      canvas.transform(Float64List.fromList([
        IsoProjection.halfW, IsoProjection.halfH, 0, 0,
        -IsoProjection.halfW, IsoProjection.halfH, 0, 0,
        0, 0, 1, 0,
        0, 0, 0, 1,
      ]));
      canvas.drawImageRect(b.image, src, tiles, Paint()..filterQuality = ui.FilterQuality.low);
      return true;
    } catch (_) {
      // (a picture that is gone: the plain patch)
      return false;
    } finally {
      canvas.restore();
    }
  }

  void _evict() {
    var bytes = 0;
    for (final e in _chunks.values) {
      bytes += e.imageBytes;
    }
    if (bytes > imageBudgetBytes) {
      final old = _chunks.values.where((e) => e.image != null && e.lastUsed != _frame).toList()
        ..sort((a, b) => a.lastUsed.compareTo(b.lastUsed));
      for (final e in old) {
        if (bytes <= imageBudgetBytes) break;
        bytes -= e.imageBytes;
        e.disposeImage();
      }
    }
    // Pictures are small, but not free: forget chunks not seen for long.
    if (_chunks.length > 600) {
      final keys = _chunks.keys.toList()..sort((a, b) => _chunks[a]!.lastUsed.compareTo(_chunks[b]!.lastUsed));
      for (final k in keys.take(_chunks.length - 450)) {
        if (_chunks[k]!.lastUsed == _frame) break;
        _chunks.remove(k)!.dispose();
      }
    }
    stats
      ..imageBytes = bytes
      ..cachedChunks = _chunks.length;
  }

  /// The terrain of a camera that stands still, as one image.
  final TerrainStill still = TerrainStill();

  /// Drops every cached chunk (for example when another game starts).
  void clear() {
    still.drop();
    for (final e in _chunks.values) {
      e.dispose();
    }
    _chunks.clear();
  }

  void dispose() {
    clear();
    still.dispose();
  }
}
