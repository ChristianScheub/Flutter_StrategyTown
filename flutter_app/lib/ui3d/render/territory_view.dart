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

/// The borders of the land as the player knows it (concept ConceptBorder.md, 6.4): a line along the edge of every land, a band of
/// tint on its outermost tiles, no line along a coast. Pure data made from the [Territory] of a state; both map renderers draw it.
/// It only shows, no rule reads it.
final class TerritoryView {
  const TerritoryView._(this.me, this.edges, this.band, this.others);

  /// The player the view is for (its land is drawn in its own colour).
  final String me;
  final List<TerritoryEdge> edges;

  /// The outermost tiles of every land, with their owner: where the tint lies.
  final List<(Position, String)> band;

  /// The other players whose land is in the view (for their colours).
  final Set<String> others;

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
    final previous = made.masked;
    // Exploring only adds: the same number of edges and tiles is the same view (and the mesh of the realistic map is not rebuilt).
    final view = previous != null && previous.edges.length == edges.length && previous.band.length == band.length
        ? previous
        : edges.isEmpty
            ? null
            : TerritoryView._(me, List.unmodifiable(edges), List.unmodifiable(band), _othersOf(me, edges));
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
  static ({List<TerritoryEdge> edges, List<(Position, String)> band}) _borders(GameState state, Territory land, String me) {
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
    return (edges: edges, band: band);
  }
}

final class _Made {
  _Made(this.land, this.map, this.me, this.all)
      : unmasked = all.edges.isEmpty
            ? null
            : TerritoryView._(me, List.unmodifiable(all.edges), List.unmodifiable(all.band), TerritoryView._othersOf(me, all.edges));

  final Territory land;
  final TileMap map;
  final String me;
  final ({List<TerritoryEdge> edges, List<(Position, String)> band}) all;

  /// The view without a mask (null: no border at all).
  final TerritoryView? unmasked;

  TerritoryView? masked;
  Object? maskStamp;
}
