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

  /// Whether a building of [type] claims land beyond its own tile that a preview can tell about (towers and fortresses).
  static bool claims(BuildingType? type) {
    if (type == null) return false;
    final (tier, reach) = TerritorySource.claimFor(type);
    return tier == SourceTier.fortification && reach > 0;
  }

  /// "+10 tiles": what the chip on the map says first.
  String get gain => '+${fresh.length} tiles';

  /// " · 3 stay with Rival 1" (empty when nothing is kept by another).
  String get keptNote => kept.isEmpty ? '' : ' \u00b7 ${kept.length} stay with ${keeperName ?? 'others'}';

  /// The line of the action panel while the building is previewed.
  String get line => fresh.isEmpty
      ? 'Takes no new land${keptNote.isEmpty ? '' : keptNote.replaceFirst(' \u00b7', ';')}'
      : 'Takes ${fresh.length} new tiles${keptNote.isEmpty ? '' : keptNote.replaceFirst(' \u00b7', ';')}';

  static ({GameState state, BuildingType type, Position at, String me, ClaimPreview? value})? _last;

  /// [of], for the last question asked again: the panel asks for every action tile on every build, and the territory is built anew
  /// for each answer.
  static ClaimPreview? cached(GameState state, BuildingType type, Position at, String me) {
    final last = _last;
    if (last != null && identical(last.state, state) && last.type == type && last.at == at && last.me == me) return last.value;
    final value = of(state, type, at, me);
    _last = (state: state, type: type, at: at, me: me, value: value);
    return value;
  }

  /// The preview of [type] on [at] for [me], or null when the building claims nothing beyond its tile.
  static ClaimPreview? of(GameState state, BuildingType type, Position at, String me) {
    if (!claims(type)) return null;
    final reach = TerritorySource.claimFor(type).$2;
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
