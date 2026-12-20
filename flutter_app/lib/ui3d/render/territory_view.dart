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

/// The name sign of one connected piece of land: where it hangs, whose land it is and what the diplomacy says about it (design A).
final class LandSign {
  const LandSign({
    required this.at,
    required this.owner,
    required this.name,
    required this.status,
    required this.open,
    required this.passage,
    required this.tiles,
  });

  /// A tile of the land near its middle.
  final Position at;
  final String owner;
  final String name;

  /// The status towards the player the view is for (null: the player's own land).
  final DiplomaticStatus? status;

  /// Whether the player's troops may enter (own land, war, alliance, a right of passage).
  final bool open;
  final bool passage;
  final int tiles;
}

/// The borders of the land as the player knows it (concept ConceptBorder.md, 6.4): a line along the edge of every land, a band of
/// tint on its outermost tiles, no line along a coast. Pure data made from the [Territory] of a state; both map renderers draw it.
/// It only shows, no rule reads it.
final class TerritoryView {
  const TerritoryView._(this.me, this.edges, this.band, this.others, this.land, this.signs);

  /// The player the view is for (its land is drawn in its own colour).
  final String me;
  final List<TerritoryEdge> edges;

  /// The outermost tiles of every land, with their owner: where the tint lies.
  final List<(Position, String)> band;

  /// The other players whose land is in the view (for their colours).
  final Set<String> others;

  /// Every claimed tile of the known land with its owner (for the tint of the whole land).
  final List<(Position, String)> land;

  /// One sign for every piece of land of some size.
  final List<LandSign> signs;

  bool get isEmpty => edges.isEmpty;

  /// The view of the land in [state] for [me]; [seen] says which tiles the player has explored (null: all, and then [seenStamp]
  /// is not looked at), [seenStamp] changes whenever the answer of [seen] does. Null when there is no border to draw. A single-slot
  /// memo of the display: the borders of the same territory, map and player are worked out once (the whole-map pass), and the
  /// explored area only filters them; when it hides or shows nothing new, the very same view comes back.
  static TerritoryView? of(GameState state, String me, {bool Function(int x, int y)? seen, Object? seenStamp}) {
    assert(seen == null || seenStamp != null, 'a mask needs a stamp that changes with it');
    final land = Territory.of(state);
    var made = _last;
    if (made == null || !identical(made.land, land) || !identical(made.map, state.map) || made.me != me) {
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
    final tiles = [
      for (final t in made.all.land)
        if (seen(t.$1.x, t.$1.y)) t,
    ];
    final signs = [
      for (final g in made.all.signs)
        if (seen(g.at.x, g.at.y)) g,
    ];
    final previous = made.masked;
    // Exploring only adds: the same number of edges and tiles is the same view (and the mesh of the realistic map is not rebuilt).
    final view = previous != null && previous.edges.length == edges.length && previous.band.length == band.length && previous.land.length == tiles.length
        ? previous
        : edges.isEmpty
            ? null
            : TerritoryView._(me, List.unmodifiable(edges), List.unmodifiable(band), _othersOf(me, edges), tiles, signs);
    made
      ..masked = view
      ..maskStamp = seenStamp;
    return view;
  }

  static _Made? _last;

  static Set<String> _othersOf(String me, List<TerritoryEdge> edges) => {
        for (final e in edges) ...[
          if (e.owner != me) e.owner,
          if (e.other != null && e.other != me) e.other!,
        ],
      };

  /// Every border of the territory (no mask).
  static ({List<TerritoryEdge> edges, List<(Position, String)> band, List<(Position, String)> land, List<LandSign> signs}) _borders(GameState state, Territory land, String me) {
    final edges = <TerritoryEdge>[];
    final onBand = <int>{};
    final band = <(Position, String)>[];
    bool water(int x, int y) => state.map.getTileAt(x, y).type == TileType.water;
    land.forEachClaimed((x, y, owner) {
      for (final (dx, dy) in const [(0, -1), (1, 0), (0, 1), (-1, 0)]) {
        final nx = x + dx, ny = y + dy;
        final next = land.ownerIdAt(nx, ny);
        if (next == owner) continue;
        if (next == null) {
          // Free land is bordered, the sea is not: no line along a coast, or along the edge of land that reaches into the sea.
          if (water(nx, ny) || water(x, y)) continue;
        } else {
          if (owner.compareTo(next) > 0) continue; // the other side tells it
          // Two players across a coast: no line along the shore either (open water between them keeps its line).
          if (water(x, y) != water(nx, ny)) continue;
        }
        edges.add(TerritoryEdge(x, y, dx, dy, owner, next));
        if (onBand.add(Position.hashKey(x, y))) band.add((Position(x: x, y: y), owner));
        if (next != null && onBand.add(Position.hashKey(nx, ny))) band.add((Position(x: nx, y: ny), next));
      }
    });
    final tiles = <(Position, String)>[];
    land.forEachClaimed((x, y, owner) => tiles.add((Position(x: x, y: y), owner)));
    return (edges: edges, band: band, land: tiles, signs: _signs(state, me, tiles));
  }

  /// The pieces of land (tiles of one owner that touch), each with a sign when it is big enough to name.
  static List<LandSign> _signs(GameState state, String me, List<(Position, String)> tiles) {
    final owner = <int, String>{for (final t in tiles) Position.hashKey(t.$1.x, t.$1.y): t.$2};
    final seen = <int>{};
    final out = <LandSign>[];
    for (final t in tiles) {
      final key = Position.hashKey(t.$1.x, t.$1.y);
      if (!seen.add(key)) continue;
      final piece = <Position>[t.$1];
      for (var i = 0; i < piece.length; i++) {
        final p = piece[i];
        for (final (dx, dy) in const [(0, -1), (1, 0), (0, 1), (-1, 0)]) {
          final k = Position.hashKey(p.x + dx, p.y + dy);
          if (owner[k] == t.$2 && seen.add(k)) piece.add(Position(x: p.x + dx, y: p.y + dy));
        }
      }
      if (piece.length < 14) continue;
      var cx = 0.0, cy = 0.0;
      for (final p in piece) {
        cx += p.x;
        cy += p.y;
      }
      cx /= piece.length;
      cy /= piece.length;
      var best = piece.first;
      var bestD = double.infinity;
      for (final p in piece) {
        final d = (p.x - cx) * (p.x - cx) + (p.y - cy) * (p.y - cy);
        if (d < bestD) {
          bestD = d;
          best = p;
        }
      }
      final mine = t.$2 == me;
      out.add(LandSign(
        at: best,
        owner: t.$2,
        name: state.playerManager.getPlayer(t.$2)?.name ?? t.$2,
        status: mine ? null : DiplomacyRules.statusOf(state, me, t.$2),
        open: mine || !TerritoryRules.isClosed(state, me, t.$2),
        passage: !mine && state.diplomacy.hasPassage(me, t.$2, state.turn),
        tiles: piece.length,
      ));
    }
    return out;
  }
}

final class _Made {
  _Made(this.land, this.map, this.me, this.all)
      : unmasked = all.edges.isEmpty
            ? null
            : TerritoryView._(me, List.unmodifiable(all.edges), List.unmodifiable(all.band), TerritoryView._othersOf(me, all.edges),
                List.unmodifiable(all.land), List.unmodifiable(all.signs));

  final Territory land;
  final TileMap map;
  final String me;
  final ({List<TerritoryEdge> edges, List<(Position, String)> band, List<(Position, String)> land, List<LandSign> signs}) all;

  /// The view without a mask (null: no border at all).
  final TerritoryView? unmasked;

  TerritoryView? masked;
  Object? maskStamp;
}
