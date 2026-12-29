import '../../models/buildings/building.dart';
import '../../models/buildings/farm.dart';
import '../../models/buildings/harbour.dart';
import '../../models/buildings/lumber_camp.dart';
import '../../models/buildings/mine.dart';
import '../../models/buildings/wall.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/map/tile_map.dart';
import '../../models/resource/resource.dart';
import '../../rules/build_rules.dart';
import '../../rules/city_area.dart';
import '../faction.dart';
import '../presets/city_preset.dart';
import 'start_iron.dart';
import '../../models/same_sort.dart';

/// Builds up the start cities of a scenario with sites (moved from the Europe start, unchanged for [CityPreset.modern]).
abstract final class CityBuilder {
  /// Builds up every city as its owner's [CityPreset] says: its level, its housing and what stands beside it on the core, its
  /// harbours and the ring of walls round the core, and farms, lumber camps and mines in its countryside, all of them directly
  /// (the start is not paid for: no resources are spent and nothing needs to be researched), on tiles that fit and are free,
  /// outside the cores for the farms (the rule of the game), in the country of the city. The cities and the tiles are worked
  /// out once.
  static GameState buildUp(GameState state, FactionTerritory territory, CityPreset Function(String owner) presetOf) {
    // The levels first: they decide the size of the cores.
    final firstOf = <String, String>{}; // player -> its first city, the capital
    for (final b in state.buildings) {
      if (b.type == BuildingType.cityCenter) firstOf.putIfAbsent(b.ownerID, () => b.id);
    }
    int target(Building b) => firstOf[b.ownerID] == b.id ? presetOf(b.ownerID).capitalLevel : presetOf(b.ownerID).cityLevel;
    GameState levelled(Set<String> small) => state.copyWith(buildings: [
          for (final b in state.buildings)
            if (b.type == BuildingType.cityCenter) leveled(b, small.contains(b.id) ? 2 : target(b)) else b,
        ]);
    // A city whose core has no room for its housing stays a village (level 2 needs no people).
    final first = levelled(const {});
    final small = <String>{};
    {
      final area = CityArea.of(first);
      final used = {for (final b in first.buildings) b.position};
      for (final city in area.cities) {
        final home = territory.factionIndexAt(city.position.x, city.position.y);
        final free = area.coreOf(city.id).where((p) => !used.contains(p) && territory.factionIndexAt(p.x, p.y) == home && first.map.getTile(p).canBuildOn).length;
        final preset = presetOf(city.ownerID);
        if (free < (firstOf[city.ownerID] == city.id ? preset.capitalHousing : preset.housing)) small.add(city.id);
      }
    }
    state = small.isEmpty ? first : levelled(small);
    final area = CityArea.of(state);
    var map = state.map;
    final used = <Position>{for (final b in state.buildings) b.position};
    final added = <Building>[];
    final changed = <Tile>[];

    void place(Building b, Tile t) {
      added.add(b);
      used.add(b.position);
      changed.add((b.type == BuildingType.farm ? t.ploughed : t).copyWith(hasBuilding: true));
    }

    // The place of every city among its owner's, the capital first: what stands beside the housing goes to the first ones.
    final rank = <String, int>{};
    final seen = <String, int>{};
    for (final b in state.buildings) {
      if (b.type == BuildingType.cityCenter) rank[b.id] = seen[b.ownerID] = (seen[b.ownerID] ?? -1) + 1;
    }
    // The tiles of every wall ring are kept free: no farm of a neighbouring city takes one before its ring is built.
    final ringTiles = <String, List<Position>>{};
    final reserved = <Position>{};
    for (final city in area.cities) {
      if (!presetOf(city.ownerID).wallRing) continue;
      final ring = _ringOf(city, area, territory, map);
      ringTiles[city.id] = ring;
      // Only the tiles outside the cores are kept: the housing has the core (a core tile at the border is walled after it, if it is still free).
      reserved.addAll(ring.where((p) => area.cityAt(p) == null));
    }
    // Every tile that will be a wall (the ring, the wall along the border, the border tiles of a core too).
    final walled = <Position>{for (final ring in ringTiles.values) ...ring};
    // The ring is closed everywhere it can be (iron too: no building stands in it, the mines go elsewhere), with one condition: a
    // country keeps iron it can mine where it can (what [StartIron] makes sure of). If no free iron lies within its reach of the
    // capital that no wall covers and where the game lets a mine stand, the country gets a deposit on the nearest free grass tile
    // outside every core and wall (the ring is then walled over the iron); only where there is no such tile, the wall tile with
    // iron nearest to the capital stays open for a mine.
    final keptIron = <Position>{};
    final deposits = <Tile>[];
    for (final e in firstOf.entries) {
      if (!presetOf(e.key).wallRing) continue;
      final capital = area.cities.firstWhere((c) => c.id == e.value).position;
      final home = territory.factionIndexAt(capital.x, capital.y);
      var spare = false;
      Position? nearest;
      for (var dy = -StartIron.ironReach; dy <= StartIron.ironReach; dy++) {
        for (var dx = -StartIron.ironReach; dx <= StartIron.ironReach; dx++) {
          final p = Position(x: capital.x + dx, y: capital.y + dy);
          if (territory.factionIndexAt(p.x, p.y) != home) continue;
          final t = map.getTile(p);
          if (t.resourceType != ResourceType.iron || t.hasBuilding) continue;
          if (BuildRules.zoneError(state, e.key, BuildingType.mine, p) != null) continue;
          if (!walled.contains(p)) {
            spare = true;
          } else if (nearest == null || p.manhattanDistance(capital) < nearest.manhattanDistance(capital)) {
            nearest = p;
          }
        }
      }
      if (spare) continue;
      Tile? site;
      for (var dist = 1; dist <= StartIron.ironReach && site == null; dist++) {
        for (var dy = -dist; dy <= dist && site == null; dy++) {
          final dx = dist - dy.abs();
          for (final sx in dx == 0 ? const [0] : [-dx, dx]) {
            final p = Position(x: capital.x + sx, y: capital.y + dy);
            if (territory.factionIndexAt(p.x, p.y) != home || area.cityAt(p) != null || walled.contains(p)) continue;
            final t = map.getTile(p);
            if (!t.canBuildOn || BuildRules.zoneError(state, e.key, BuildingType.mine, p) != null) continue;
            site = t.copyWith(type: TileType.mountain, resourceType: ResourceType.iron, resourceAmount: StartIron.ironAmount);
            break;
          }
        }
      }
      if (site != null) {
        deposits.add(site);
      } else if (nearest != null) {
        keptIron.add(nearest);
      }
    }
    if (deposits.isNotEmpty) map = map.withTiles(deposits);
    for (final ring in ringTiles.values) {
      ring.removeWhere(keptIron.contains);
    }
    reserved.removeAll(keptIron);
    walled.removeAll(keptIron);
    for (final city in area.cities) {
      final home = territory.factionIndexAt(city.position.x, city.position.y);
      final isCapital = firstOf[city.ownerID] == city.id;
      final preset = presetOf(city.ownerID);
      // The housing on the core, nearest to the centre first.
      final core = [...area.coreOf(city.id)]..sortSame((a, b) => a.manhattanDistance(city.position).compareTo(b.manhattanDistance(city.position)));
      // The housing first, then what stands beside it (a library, a university) as far as the core has room.
      final onCore = small.contains(city.id)
          ? <BuildingType>[]
          : [
              for (var h = 0; h < (isCapital ? preset.capitalHousing : preset.housing); h++) BuildingType.housing,
              if (isCapital) ...preset.capitalCore else if (rank[city.id]! <= preset.cityCoreCities) ...preset.cityCore,
            ];
      var next = 0;
      for (final p in core) {
        if (next >= onCore.length) break;
        final t = map.getTile(p);
        // A core can reach over a border: the housing stands in the country of its city.
        if (used.contains(p) || !t.canBuildOn || territory.factionIndexAt(p.x, p.y) != home) continue;
        place(state.createBuilding(onCore[next++], p, ownerID: city.ownerID), t);
      }
      // The harbours: on the core or right next to it, on a tile that touches open water and where the game lets a harbour stand.
      if (preset.harbours > 0) {
        final candidates = <Position>{
          for (final p in core) ...[p, for (final d in _around) Position(x: p.x + d.$1, y: p.y + d.$2)],
        }.toList()
          ..sortSame((a, b) {
            // A tile of a ring last: the harbour stands in the wall only where no other tile at the water will do.
            final r = (walled.contains(a) ? 1 : 0).compareTo(walled.contains(b) ? 1 : 0);
            if (r != 0) return r;
            final d = a.manhattanDistance(city.position).compareTo(b.manhattanDistance(city.position));
            return d != 0 ? d : (a.y * 4096 + a.x).compareTo(b.y * 4096 + b.x);
          });
        final harbours = <Position>[];
        for (final p in candidates) {
          if (harbours.length >= preset.harbours) break;
          if (used.contains(p) || territory.factionIndexAt(p.x, p.y) != home) continue;
          // Only the first harbour of a city may take a tile of the ring (a gate in the wall); a second one stands inside.
          if (harbours.isNotEmpty && walled.contains(p)) continue;
          final t = map.getTile(p);
          if (!t.canBuildOn || !BuildRules.touchesWater(state, p) || harbours.any((q) => q.manhattanDistance(p) < 3)) continue;
          if (BuildRules.zoneError(state, city.ownerID, BuildingType.harbour, p) != null) continue;
          harbours.add(p);
          place(Harbour.create(p, ownerID: city.ownerID), t);
        }
      }
      // The ring of walls just outside the core: on every tile of the ring that is still free (a harbour may stand in it).
      for (final p in ringTiles[city.id] ?? const <Position>[]) {
        if (!used.contains(p)) place(Wall.create(p, ownerID: city.ownerID), map.getTile(p));
      }
      // The countryside: the tiles round the core, in the country of the city, free, outside every core.
      // A city with a ring of walls has its fields, camps and mines beyond the ring, which lies on the edge of its claim: three
      // tiles farther out (they claim a little land of their own there).
      final reach = CityArea.claimRadiusFor(city.level) + (preset.wallRing ? 3 : 0);
      final near = <(int, Position, Tile)>[];
      for (var dy = -reach; dy <= reach; dy++) {
        for (var dx = -reach; dx <= reach; dx++) {
          if (dx.abs() + dy.abs() > reach) continue;
          final p = Position(x: city.position.x + dx, y: city.position.y + dy);
          if (used.contains(p) || reserved.contains(p) || territory.factionIndexAt(p.x, p.y) != home || area.cityAt(p) != null) continue;
          near.add((dx.abs() + dy.abs(), p, map.getTile(p)));
        }
      }
      near.sortSame((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : (a.$2.y * 4096 + a.$2.x).compareTo(b.$2.y * 4096 + b.$2.x));
      /// Builds up to [count] of what [make] makes on the nearest tiles that [fits]; how many it built.
      int take(int count, bool Function(Tile) fits, Building Function(Position, Tile) make) {
        var n = count;
        for (final (_, p, t) in near) {
          if (n <= 0) break;
          if (used.contains(p) || t.hasBuilding || !fits(t)) continue;
          place(make(p, t), t);
          n--;
        }
        return count - (n < 0 ? 0 : n);
      }

      // The mines on the stone and iron first (a farm must not take their tile), then the camps on wood
      // (forest with wood before the bare), then the farms on fields, ploughing plain grass where needed.
      take(preset.mines, (t) => t.canBuildMine(), (p, t) => Mine.create(p, isIronMine: t.resourceType == ResourceType.iron, ownerID: city.ownerID));
      final onWood = take(preset.lumberCamps, (t) => t.canBuildLumberCamp() && t.resourceType == ResourceType.wood, (p, t) => LumberCamp.create(p, ownerID: city.ownerID));
      take(preset.lumberCamps - onWood, (t) => t.canBuildLumberCamp(), (p, t) => LumberCamp.create(p, ownerID: city.ownerID));
      take(preset.farms, (t) => t.canPlough, (p, t) => Farm.create(p, ownerID: city.ownerID));
    }
    if (added.isEmpty) return state;
    return state.copyWith(buildings: [...state.buildings, ...added], map: map.withTiles(changed));
  }

  /// The tiles of the ring of walls round [city]: the tiles one step beyond the farthest tile of its core (along the grid), in the
  /// country of the city, outside the core of every city, on land a unit can walk on that holds no building. Water and bare
  /// mountain leave a gap. Where the ring would cross the border, the wall runs along the border on the own side instead: the
  /// free tiles inside the ring that touch land of another country (a core tile of the city itself too: the cores of border
  /// towns reach to the border, and no wall may stand in the other country).
  static List<Position> _ringOf(Building city, CityArea area, FactionTerritory territory, TileMap map) {
    var reach = 0;
    for (final p in area.coreOf(city.id)) {
      final d = p.manhattanDistance(city.position);
      if (d > reach) reach = d;
    }
    final home = territory.factionIndexAt(city.position.x, city.position.y);
    final ring = reach + 1;
    final tiles = <Position>[
      for (var dy = -ring; dy <= ring; dy++)
        for (final sx in (ring - dy.abs()) == 0 ? const [0] : [-(ring - dy.abs()), ring - dy.abs()])
          if (_ringTile(Position(x: city.position.x + sx, y: city.position.y + dy), home, area, territory, map))
            Position(x: city.position.x + sx, y: city.position.y + dy),
    ];
    bool foreignLand(int x, int y) {
      final f = territory.factionIndexAt(x, y);
      return f >= 0 && f != home && map.getTileAt(x, y).type != TileType.water;
    }

    final seen = tiles.toSet();
    for (var dy = -ring; dy <= ring; dy++) {
      for (var dx = -ring; dx <= ring; dx++) {
        if (dx.abs() + dy.abs() > ring) continue;
        final p = Position(x: city.position.x + dx, y: city.position.y + dy);
        if (seen.contains(p) || territory.factionIndexAt(p.x, p.y) != home || !map.getTile(p).canBuildDefenceOn) continue;
        final core = area.cityAt(p);
        if (core != null && core.id != city.id) continue;
        if (!_around.any((d) => foreignLand(p.x + d.$1, p.y + d.$2))) continue;
        seen.add(p);
        tiles.add(p);
      }
    }
    return tiles;
  }

  /// A wall may stand on any land a unit can walk on that holds no building (a wood, a field, stone, iron: the resource stays
  /// under it, as when an architect builds it).
  static bool _ringTile(Position p, int home, CityArea area, FactionTerritory territory, TileMap map) =>
      territory.factionIndexAt(p.x, p.y) == home && area.cityAt(p) == null && map.getTile(p).canBuildDefenceOn;

  /// The four tiles right next to a tile.
  static const List<(int, int)> _around = [(1, 0), (-1, 0), (0, 1), (0, -1)];

  /// [b] upgraded to [level].
  static Building leveled(Building b, int level) {
    var x = b;
    while (x.level < level) {
      x = x.upgrade();
    }
    return x;
  }
}
