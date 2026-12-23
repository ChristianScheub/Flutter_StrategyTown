import 'dart:collection';
import 'dart:typed_data';

import 'package:game_core/game_core.dart';

/// One piece of the border of a land: the side ([dx], [dy]) of tile ([x], [y]), which belongs to [owner]. [other] is the owner of
/// the tile on the other side when it is another player (a border between two players is told once, from the side of the
/// smaller id, and drawn in both colours); null when the other side is free land.
final class TerritoryEdge {
  const TerritoryEdge(this.x, this.y, this.dx, this.dy, this.owner, this.other);

  final int x, y, dx, dy;
  final String owner;
  final String? other;
}

/// One connected piece of land of one owner that is big enough to name: where its name sign hangs and how big it is. Geometry only; what
/// the diplomacy says about it comes with `LandSigns.of`, which follows the diplomacy without making the view again.
final class LandPiece {
  const LandPiece(this.at, this.owner, this.tiles);

  /// A tile of the piece (not water) near its middle.
  final Position at;
  final String owner;
  final int tiles;
}

/// The borders of the land as the player knows it (concept ConceptBorder.md, 6.4): a line along the edge of every land, a band of
/// tint on its outermost tiles, no line along a coast. Pure data made from the [Territory] of a state; both map renderers draw it.
/// It only shows, no rule reads it.
final class TerritoryView {
  const TerritoryView._(this.me, this.edges, this.band, this.others, this.land, this.pieces, this._territory, this._seen);

  final Territory _territory;

  /// Which tiles the player knows (null: all of them).
  final bool Function(int x, int y)? _seen;

  /// The player whose land the tile ([x], [y]) is as the player knows it, or null (free land, the sea, a tile not known). One question,
  /// no list: what the picture of the whole world asks for every pixel.
  String? ownerAt(int x, int y) => _seen == null || _seen(x, y) ? _territory.ownerIdAt(x, y) : null;

  /// Whether part of the land is hidden from the player. If not, [land] holds every tile for which [ownerAt] names somebody.
  bool get isMasked => _seen != null;

  /// The player the view is for (its land is drawn in its own colour).
  final String me;
  final List<TerritoryEdge> edges;

  /// The outermost tiles of every land, with their owner: where the tint lies.
  final List<(Position, String)> band;

  /// The other players whose land is in the view (for their colours).
  final Set<String> others;

  /// Every claimed tile of the known land with its owner (for the tint of the whole land).
  final List<(Position, String)> land;

  /// Every piece of land of some size (for the name signs).
  final List<LandPiece> pieces;

  bool get isEmpty => edges.isEmpty;

  /// The view of the land in [state] for [me]; [seen] says which tiles the player has explored (null: all, and then [seenStamp]
  /// is not looked at), [seenStamp] changes whenever the answer of [seen] does. Null when there is no border to draw. A single-slot
  /// memo of the display: the borders of the same territory, map and player are worked out once (the whole-map pass), and the
  /// explored area only filters them; when it hides or shows nothing new, the very same view comes back.
  static TerritoryView? of(GameState state, String me, {bool Function(int x, int y)? seen, Object? seenStamp}) {
    assert(seen == null || seenStamp != null, 'a mask needs a stamp that changes with it');
    final land = Territory.of(state);
    var made = _last;
    if (made == null || !identical(made.land, land) || !made.sameWater(state.map) || made.me != me) {
      made = _last = _Made(land, state.map, me, _borders(state, land, me));
    }
    if (seen == null) return made.unmasked;
    if (made.masked != null && made.maskStamp == seenStamp) return made.masked;
    final all = made.all;
    final edges = [
      for (final e in all.edges)
        if (seen(e.x, e.y) || seen(e.x + e.dx, e.y + e.dy)) e,
    ];
    final band = [
      for (final b in all.band)
        if (seen(b.$1.x, b.$1.y)) b,
    ];
    final tiles = List<(Position, String)>.unmodifiable([
      for (final t in made.all.land)
        if (seen(t.$1.x, t.$1.y)) t,
    ]);
    final pieces = List<LandPiece>.unmodifiable([
      for (final g in made.all.pieces)
        if (seen(g.at.x, g.at.y)) g,
    ]);
    final previous = made.masked;
    // Exploring only adds: the same number of edges and tiles is the same view (and the mesh of the realistic map is not rebuilt).
    final view = previous != null && previous.edges.length == edges.length && previous.band.length == band.length && previous.land.length == tiles.length
        ? previous
        : edges.isEmpty
            ? null
            : TerritoryView._(me, List.unmodifiable(edges), List.unmodifiable(band), _othersOf(me, edges), tiles, pieces, land, seen);
    made
      ..masked = view
      ..maskStamp = seenStamp;
    return view;
  }

  /// The smallest piece of land that gets a name sign (tiles).
  static const minPiece = 14;

  static _Made? _last;

  static Set<String> _othersOf(String me, List<TerritoryEdge> edges) {
    final others = <String>{};
    for (final e in edges) {
      if (e.owner != me) others.add(e.owner);
      final other = e.other;
      if (other != null && other != me) others.add(other);
    }
    return others;
  }

  /// Every border of the territory (no mask). The tiles are kept in typed arrays over the box round the claims (with a ring of one
  /// tile, so that every neighbour has a cell): a big map has some hundred thousand claimed tiles, too many for hashed maps.
  static ({List<TerritoryEdge> edges, List<(Position, String)> band, List<(Position, String)> land, List<LandPiece> pieces}) _borders(GameState state, Territory land, String me) {
    final tiles = <(Position, String)>[];
    var x0 = 0, y0 = 0, x1 = 0, y1 = 0;
    land.forEachClaimed((x, y, owner) {
      if (tiles.isEmpty) {
        x0 = x1 = x;
        y0 = y1 = y;
      } else {
        if (x < x0) x0 = x;
        if (x > x1) x1 = x;
        if (y < y0) y0 = y;
        if (y > y1) y1 = y;
      }
      tiles.add((Position(x: x, y: y), owner));
    });
    if (tiles.isEmpty) return (edges: <TerritoryEdge>[], band: <(Position, String)>[], land: tiles, pieces: <LandPiece>[]);
    x0--;
    y0--;
    final w = x1 - x0 + 2, h = y1 - y0 + 2;
    // The owner of each cell, as a number from 1 (0: nobody's).
    final grid = Int32List(w * h);
    final names = <String>[''];
    final numbers = <String, int>{};
    for (final (p, owner) in tiles) {
      grid[(p.y - y0) * w + (p.x - x0)] = numbers[owner] ??= (names..add(owner)).length - 1;
    }

    final edges = <TerritoryEdge>[];
    final onBand = Uint8List(w * h);
    final band = <(Position, String)>[];
    bool water(int x, int y) => state.map.getTileAt(x, y).type == TileType.water;
    for (final (p, owner) in tiles) {
      final x = p.x, y = p.y;
      final at = (y - y0) * w + (x - x0);
      final own = grid[at];
      for (var d = 0; d < 4; d++) {
        final dx = _dx[d], dy = _dy[d];
        final nat = at + dy * w + dx;
        final other = grid[nat];
        if (other == own) continue;
        final nx = x + dx, ny = y + dy;
        final next = other == 0 ? null : names[other];
        if (next == null) {
          // Free land is bordered, the sea is not: no line along a coast, or along the edge of land that reaches into the sea.
          if (water(nx, ny) || water(x, y)) continue;
        } else {
          if (owner.compareTo(next) > 0) continue; // the other side tells it
          // Two players across a coast: no line along the shore either (open water between them keeps its line).
          if (water(x, y) != water(nx, ny)) continue;
        }
        edges.add(TerritoryEdge(x, y, dx, dy, owner, next));
        if (onBand[at] == 0) {
          onBand[at] = 1;
          band.add((p, owner));
        }
        if (next != null && onBand[nat] == 0) {
          onBand[nat] = 1;
          band.add((Position(x: nx, y: ny), next));
        }
      }
    }
    return (edges: edges, band: band, land: tiles, pieces: _pieces(state, tiles, grid, x0, y0, w));
  }

  /// The four neighbours of a tile, in the order the borders and the pieces are walked in.
  static const _dx = [0, 1, 0, -1], _dy = [-1, 0, 1, 0];

  /// The pieces of land (tiles of one owner that touch), each big enough to name, with the tile nearest to its middle that is no water.
  /// [grid] holds the owner of each cell of the box that starts at ([x0], [y0]) and is [w] cells wide, with a free ring round it.
  static List<LandPiece> _pieces(GameState state, List<(Position, String)> tiles, Int32List grid, int x0, int y0, int w) {
    final seen = Uint8List(grid.length);
    // The cells of the piece at hand, in the order they were reached.
    final piece = Int32List(tiles.length);
    final steps = [-w, 1, w, -1];
    final out = <LandPiece>[];
    for (final (start, owner) in tiles) {
      final first = (start.y - y0) * w + (start.x - x0);
      if (seen[first] != 0) continue;
      seen[first] = 1;
      piece[0] = first;
      final own = grid[first];
      var length = 1;
      for (var i = 0; i < length; i++) {
        final at = piece[i];
        for (var d = 0; d < 4; d++) {
          final next = at + steps[d];
          if (grid[next] == own && seen[next] == 0) {
            seen[next] = 1;
            piece[length++] = next;
          }
        }
      }
      if (length < minPiece) continue;
      var cx = 0.0, cy = 0.0;
      for (var i = 0; i < length; i++) {
        cx += piece[i] % w + x0;
        cy += piece[i] ~/ w + y0;
      }
      cx /= length;
      cy /= length;
      var best = -1;
      var bestD = double.infinity;
      for (var i = 0; i < length; i++) {
        final x = piece[i] % w + x0, y = piece[i] ~/ w + y0;
        final d = (x - cx) * (x - cx) + (y - cy) * (y - cy);
        // (the distance first: the map is asked only about a tile that would win)
        if (d < bestD && state.map.getTileAt(x, y).type != TileType.water) {
          bestD = d;
          best = piece[i];
        }
      }
      if (best >= 0) out.add(LandPiece(Position(x: best % w + x0, y: best ~/ w + y0), owner, length));
    }
    return out;
  }
}

final class _Made {
  _Made(this.land, this.map, this.me, this.all)
      : unmasked = all.edges.isEmpty
            ? null
            : TerritoryView._(me, UnmodifiableListView(all.edges), UnmodifiableListView(all.band), TerritoryView._othersOf(me, all.edges),
                UnmodifiableListView(all.land), UnmodifiableListView(all.pieces), land, null);

  final Territory land;

  /// The latest map known to have the water of the one the borders were worked out with.
  TileMap map;
  final String me;
  final ({List<TerritoryEdge> edges, List<(Position, String)> band, List<(Position, String)> land, List<LandPiece> pieces}) all;

  /// The view without a mask (null: no border at all).
  final TerritoryView? unmasked;

  TerritoryView? masked;
  Object? maskStamp;

  /// Whether [now] has water where [map] has: of the map the borders ask nothing else (a harvest or a building leaves them as
  /// they are).
  bool sameWater(TileMap now) {
    if (!TileMap.sameBy(map, now, _isWater)) return false;
    map = now;
    return true;
  }

  static bool _isWater(Tile t) => t.type == TileType.water;
}
