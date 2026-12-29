import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/player_names.dart';

/// What a tower or a fortress on a tile would do to the land (design A): the tiles it takes, the ones that are the player's already and
/// the ones that stay with someone else. Worked out with the real territory rules (the building is put into the state and the territory
/// built again), so what the picture shows is what the game does: a tower claims before the outposts do, so it also takes the tiles
/// that an outpost of another player held, and it claims water as well, whose tiles are counted like any other.
final class ClaimPreview {
  const ClaimPreview({required this.fresh, required this.mine, required this.kept, this.keeperName});

  /// Tiles the building takes: free ones, and ones an outpost of another player held.
  final List<Position> fresh;

  /// Tiles in its reach that are the player's land already.
  final List<Position> mine;

  /// Tiles in its reach that another player keeps, with the owner.
  final List<(Position, String)> kept;

  /// The name of the owner of most of the kept tiles (null: none).
  final String? keeperName;

  /// Whether a building of [type] claims land beyond its own tile that a preview can tell about (towers and fortresses).
  static bool claims(BuildingType? type) {
    if (type == null) return false;
    final (tier, reach) = TerritorySource.claimFor(type);
    return tier == SourceTier.fortification && reach > 0;
  }

  /// "+10 tiles": what the chip on the map says first.
  String get gain => tr('claimPreview:gain', args: {'count': fresh.length});

  /// " · 3 stay with Rival 1" (empty when nothing is kept by another).
  String get keptNote => kept.isEmpty
      ? ''
      : tr('claimPreview:keptNote', args: {'count': kept.length, 'keeper': keeperName ?? tr('claimPreview:others')});

  /// The line of the action panel while the building is previewed.
  String get line {
    final keeper = keeperName ?? tr('claimPreview:others');
    if (fresh.isEmpty) {
      return kept.isEmpty
          ? tr('claimPreview:takesNoLand')
          : tr('claimPreview:takesNoLandKept', args: {'kept': kept.length, 'keeper': keeper});
    }
    return kept.isEmpty
        ? tr('claimPreview:takesLand', args: {'fresh': fresh.length})
        : tr('claimPreview:takesLandKept', args: {'fresh': fresh.length, 'kept': kept.length, 'keeper': keeper});
  }

  static ({WeakReference<GameState> state, BuildingType type, Position at, String me, ClaimPreview? value})? _last;

  /// [of], for the last question asked again: the territory is built anew for each answer. The state is held weakly, so that the
  /// answer does not keep a game that has been left alive.
  static ClaimPreview? cached(GameState state, BuildingType type, Position at, String me) {
    final last = _last;
    if (last != null && identical(last.state.target, state) && last.type == type && last.at == at && last.me == me) return last.value;
    final value = of(state, type, at, me);
    _last = (state: WeakReference(state), type: type, at: at, me: me, value: value);
    return value;
  }

  /// The preview of [type] on [at] for [me], or null when the building claims nothing beyond its tile.
  static ClaimPreview? of(GameState state, BuildingType type, Position at, String me) {
    if (!claims(type)) return null;
    final reach = TerritorySource.claimFor(type).$2;
    final before = Territory.of(state);
    final after = Territory.uncached(state.copyWith(buildings: [...state.buildings, Building.create(type, at, ownerID: me)]));
    final fresh = <Position>[], mine = <Position>[];
    final kept = <(Position, String)>[];
    for (var dx = -reach; dx <= reach; dx++) {
      for (var dy = -(reach - dx.abs()); dy <= reach - dx.abs(); dy++) {
        final p = Position(x: at.x + dx, y: at.y + dy);
        final was = before.ownerAt(p), now = after.ownerAt(p);
        if (was == me) {
          mine.add(p);
        } else if (now == me) {
          fresh.add(p);
        } else if (now != null) {
          kept.add((p, now));
        }
      }
    }
    final count = <String, int>{};
    for (final k in kept) {
      count[k.$2] = (count[k.$2] ?? 0) + 1;
    }
    final keeper = count.isEmpty ? null : count.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    return ClaimPreview(
        fresh: fresh, mine: mine, kept: kept, keeperName: keeper == null ? null : (playerNameIn(state, keeper)));
  }
}
