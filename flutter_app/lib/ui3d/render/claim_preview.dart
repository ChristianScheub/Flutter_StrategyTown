import 'package:game_core/game_core.dart';

/// What a tower or a fortress on a tile would do to the land (design A): the free tiles it takes, the ones that are the player's
/// already and the ones that stay with someone else. Worked out with the real territory rules (the building is put into the state and
/// the territory built again), so what the picture shows is what the game does.
final class ClaimPreview {
  const ClaimPreview({required this.fresh, required this.mine, required this.kept, this.keeperName});

  /// Free tiles the building takes.
  final List<Position> fresh;

  /// Tiles in its reach that are the player's land already.
  final List<Position> mine;

  /// Tiles in its reach that another player holds (they stay with them), with the owner.
  final List<(Position, String)> kept;

  /// The name of the owner of most of the kept tiles (null: none).
  final String? keeperName;

  String? get keeper {
    final n = <String, int>{};
    for (final k in kept) {
      n[k.$2] = (n[k.$2] ?? 0) + 1;
    }
    String? best;
    for (final e in n.entries) {
      if (best == null || e.value > n[best]!) best = e.key;
    }
    return best;
  }

  /// The preview of [type] on [at] for [me], or null when the building claims nothing beyond its tile.
  static ClaimPreview? of(GameState state, BuildingType type, Position at, String me) {
    final (tier, reach) = TerritorySource.claimFor(type);
    if (tier != SourceTier.fortification || reach <= 0) return null;
    final before = Territory.of(state);
    final probe = Building.create(type, at, ownerID: me);
    final after = Territory.uncached(state.copyWith(buildings: [...state.buildings, probe]));
    final fresh = <Position>[], mine = <Position>[];
    final kept = <(Position, String)>[];
    for (var dx = -reach; dx <= reach; dx++) {
      for (var dy = -(reach - dx.abs()); dy <= reach - dx.abs(); dy++) {
        final p = Position(x: at.x + dx, y: at.y + dy);
        if (state.map.getTileAt(p.x, p.y).type == TileType.water) continue;
        final was = before.ownerAt(p);
        if (was == me) {
          mine.add(p);
        } else if (was != null) {
          kept.add((p, was));
        } else if (after.ownerAt(p) == me) {
          fresh.add(p);
        }
      }
    }
    final probeResult = ClaimPreview(fresh: fresh, mine: mine, kept: kept);
    final id = probeResult.keeper;
    return ClaimPreview(
        fresh: fresh, mine: mine, kept: kept, keeperName: id == null ? null : (state.playerManager.getPlayer(id)?.name ?? id));
  }
}
