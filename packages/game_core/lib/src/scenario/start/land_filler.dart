import '../../models/buildings/building.dart';
import '../../models/buildings/farm.dart';
import '../../models/buildings/lumber_camp.dart';
import '../../models/buildings/mine.dart';
import '../../models/buildings/wall.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/resource/resource.dart';
import '../../rules/build_rules.dart';
import '../../rules/city_area.dart';
import '../../rules/territory.dart';
import '../faction.dart';
import '../presets/land_preset.dart';

/// Builds up the land of the factions of a scenario beyond their cities (see [LandPreset]): a wall along the border and outposts
/// that fill the inside, so that the faction holds its land from the first round through what its buildings claim (the rule of
/// every game: there is no land apart from the buildings). Everything is placed directly (the start is not paid for), on tiles
/// that fit and are free and where the game lets the building stand, and nothing is random: the same start gives the same land.
abstract final class LandFiller {
  /// The four tiles right next to a tile, and the tile itself first: where an outpost may stand when the tile of the grid does not
  /// fit.
  static const List<(int, int)> _around = [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)];

  /// Builds the land of every faction as its [landOf] says (null: not at all). [ownerOf] is the player of each faction, by its index
  /// in the faction list (null: no player, nothing is built there). No wall runs along the border of two factions for which [allied]
  /// says yes (the start alliances of the scenario): a wall keeps out the units of an ally too, and allies are there to help each other.
  static GameState fill(GameState state, FactionTerritory territory, List<String?> ownerOf, LandPreset? Function(int faction) landOf,
      {bool Function(int a, int b)? allied}) {
    final presets = [for (var i = 0; i < ownerOf.length; i++) ownerOf[i] == null ? null : landOf(i)];
    if (presets.every((p) => p == null)) return state;
    final area = CityArea.of(state);
    final claimed = Territory.of(state); // the land the cities hold: the outposts stand where it is not held yet
    final map = state.map;
    final used = <Position>{for (final b in state.buildings) b.position};
    final added = <Building>[];
    final changed = <Tile>[];
    void place(Building b, Tile t) {
      added.add(b);
      used.add(b.position);
      changed.add(t.copyWith(hasBuilding: true));
    }

    final frame = territory.layer.frame;
    bool foreignLand(int x, int y, int home) {
      final f = territory.factionIndexAt(x, y);
      return f >= 0 && f != home && map.getTileAt(x, y).type != TileType.water && !(allied?.call(home, f) ?? false);
    }

    // The wall along the border, on the own side: every free tile that touches land of another faction. Not on a core (the sites
    // of the cities stay), not on iron (a country keeps the iron it can mine).
    for (var y = frame.minY; y <= frame.maxY; y++) {
      for (var x = frame.minX; x <= frame.maxX; x++) {
        final h = territory.factionIndexAt(x, y);
        if (h < 0 || presets[h] == null || !presets[h]!.borderWall) continue;
        final p = Position(x: x, y: y);
        if (used.contains(p) || area.cityAt(p) != null) continue;
        final t = map.getTile(p);
        if (!t.canBuildDefenceOn || t.resourceType == ResourceType.iron) continue;
        if (!(foreignLand(x + 1, y, h) || foreignLand(x - 1, y, h) || foreignLand(x, y + 1, h) || foreignLand(x, y - 1, h))) continue;
        place(Wall.create(p, ownerID: ownerOf[h]!), t);
      }
    }

    // The outposts: a grid whose diamonds (the claim of an outpost) tile the plane, the same for every point of the land; where the
    // tile of the grid does not fit, a tile right next to it. The diamond must lie inside the faction (so that no claim reaches over
    // the border or into the sea), and an outpost is only built where the cities do not hold the land already.
    for (var y = frame.minY; y <= frame.maxY; y++) {
      for (var x = frame.minX; x <= frame.maxX; x++) {
        final h = territory.factionIndexAt(x, y);
        if (h < 0 || presets[h] == null || presets[h]!.fillLevel <= 0) continue;
        final r = presets[h]!.fillRadius;
        final period = 2 * r * r + 2 * r + 1;
        if (((x + (2 * r + 1) * y) % period + period) % period != 0) continue;
        final owner = ownerOf[h]!;
        Building? outpost;
        Tile? onTile;
        for (final d in _around) {
          final p = Position(x: x + d.$1, y: y + d.$2);
          if (used.contains(p) || area.cityAt(p) != null || !_inside(territory, p.x, p.y, r, h)) continue;
          final t = map.getTile(p);
          Building? b;
          if (t.canBuildFarm() && (t.resourceType == null || t.resourceType == ResourceType.food)) {
            b = Farm.create(p, ownerID: owner);
          } else if (t.canBuildLumberCamp()) {
            b = LumberCamp.create(p, ownerID: owner);
          } else if (t.canBuildMine()) {
            b = Mine.create(p, isIronMine: t.resourceType == ResourceType.iron, ownerID: owner);
          }
          if (b == null || BuildRules.zoneError(state, owner, b.type, p) != null) continue;
          outpost = b;
          onTile = t;
          break;
        }
        if (outpost == null) continue;
        var fresh = 0;
        for (var dy = -r; dy <= r; dy++) {
          for (var dx = -(r - dy.abs()); dx <= r - dy.abs(); dx++) {
            if (claimed.ownerIdAt(outpost.position.x + dx, outpost.position.y + dy) == null) fresh++;
          }
        }
        if (fresh < period * 2 ~/ 5) continue;
        place(_leveled(outpost, presets[h]!.fillLevel), onTile!);
      }
    }
    if (added.isEmpty) return state;
    return state.copyWith(buildings: [...state.buildings, ...added], map: map.withTiles(changed));
  }

  /// Whether every tile of the diamond of radius [r] round ([x], [y]) is land of faction [home] (no claim reaches over a border).
  static bool _inside(FactionTerritory territory, int x, int y, int r, int home) {
    for (var dy = -r; dy <= r; dy++) {
      for (var dx = -(r - dy.abs()); dx <= r - dy.abs(); dx++) {
        if (territory.factionIndexAt(x + dx, y + dy) != home) return false;
      }
    }
    return true;
  }

  static Building _leveled(Building b, int level) {
    var x = b;
    while (x.level < level) {
      x = x.upgrade();
    }
    return x;
  }
}
