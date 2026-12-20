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
  const TerritoryView._(this.me, this.edges, this.band);

  /// The player the view is for (its land is drawn in its own colour).
  final String me;
  final List<TerritoryEdge> edges;

  /// The outermost tiles of every land, with their owner: where the tint lies.
  final List<(Position, String)> band;

  bool get isEmpty => edges.isEmpty;

  /// The other players whose land is in the view (for their colours).
  Set<String> get others => {
        for (final e in edges) ...[
          if (e.owner != me) e.owner,
          if (e.other != null && e.other != me) e.other!,
        ],
      };

  /// The view of the land in [state] for [me]; [seen] says which tiles the player has explored (null: all). Null when there is no
  /// border to draw. The view of the same territory, player and explored area is made once.
  static TerritoryView? of(GameState state, String me, {bool Function(int x, int y)? seen, Object? seenStamp}) {
    final land = Territory.of(state);
    final last = _last;
    if (last != null && identical(last.land, land) && identical(last.map, state.map) && last.me == me && last.stamp == seenStamp) {
      return last.view;
    }
    final view = _build(state, land, me, seen);
    _last = _Made(land, state.map, me, seenStamp, view);
    return view;
  }

  static _Made? _last;

  static TerritoryView? _build(GameState state, Territory land, String me, bool Function(int, int)? seen) {
    final edges = <TerritoryEdge>[];
    final onBand = <int>{};
    final band = <(Position, String)>[];
    bool water(int x, int y) => state.map.getTileAt(x, y).type == TileType.water;
    land.forEachClaimed((x, y, owner) {
      for (final (dx, dy) in const [(0, -1), (1, 0), (0, 1), (-1, 0)]) {
        final nx = x + dx, ny = y + dy;
        final next = land.ownerIdAt(nx, ny);
        if (next == owner) continue;
        if (seen != null && !seen(x, y) && !seen(nx, ny)) continue;
        if (next == null) {
          // Free land is bordered, the sea is not: no line along a coast, or along the edge of land that reaches into the sea.
          if (water(nx, ny) || water(x, y)) continue;
        } else if (owner.compareTo(next) > 0) {
          continue; // the other side tells it
        }
        edges.add(TerritoryEdge(x, y, dx, dy, owner, next));
        if (onBand.add(Position.hashKey(x, y))) band.add((Position(x: x, y: y), owner));
        if (next != null && onBand.add(Position.hashKey(nx, ny))) band.add((Position(x: nx, y: ny), next));
      }
    });
    if (edges.isEmpty) return null;
    return TerritoryView._(me, List.unmodifiable(edges), List.unmodifiable(band));
  }
}

final class _Made {
  _Made(this.land, this.map, this.me, this.stamp, this.view);

  final Territory land;
  final TileMap map;
  final String me;
  final Object? stamp;
  final TerritoryView? view;
}
