import '../../models/buildings/building.dart';
import '../../models/buildings/farm.dart';
import '../../models/buildings/lumber_camp.dart';
import '../../models/buildings/mine.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/resource/resource.dart';
import '../../rules/city_area.dart';
import '../faction.dart';
import '../presets/city_preset.dart';

/// Builds up the start cities of a scenario with sites (moved from the Europe start, unchanged for [CityPreset.modern]).
abstract final class CityBuilder {
  /// Builds up every city as its owner's [CityPreset] says: its level, its housing and what stands beside it on the core and
  /// farms, lumber camps and mines in its countryside, all of them directly (the start is not paid for: no resources are
  /// spent and nothing needs to be researched), on tiles that fit and are free, outside the cores for the farms (the rule of
  /// the game), in the country of the city. The cities and the tiles are worked out once.
  static GameState buildUp(GameState state, FactionTerritory territory, CityPreset Function(String owner) presetOf) {
    // The levels first: they decide the size of the cores.
    final firstOf = <String, String>{}; // player -> its first city, the capital
    for (final b in state.buildings) {
      if (b.type == BuildingType.cityCenter) firstOf.putIfAbsent(b.ownerID, () => b.id);
    }
    int target(Building b) => firstOf[b.ownerID] == b.id ? presetOf(b.ownerID).capitalLevel : presetOf(b.ownerID).cityLevel;
    GameState leveled(Set<String> small) => state.copyWith(buildings: [
          for (final b in state.buildings)
            if (b.type == BuildingType.cityCenter) _leveled(b, small.contains(b.id) ? 2 : target(b)) else b,
        ]);
    // A city whose core has no room for its housing stays a village (level 2 needs no people).
    final first = leveled(const {});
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
    state = small.isEmpty ? first : leveled(small);
    final area = CityArea.of(state);
    final map = state.map;
    final used = <Position>{for (final b in state.buildings) b.position};
    final added = <Building>[];
    final changed = <Tile>[];

    void place(Building b, Tile t) {
      added.add(b);
      used.add(b.position);
      changed.add(t.copyWith(hasBuilding: true));
    }

    // The place of every city among its owner's, the capital first: what stands beside the housing goes to the first ones.
    final rank = <String, int>{};
    final seen = <String, int>{};
    for (final b in state.buildings) {
      if (b.type == BuildingType.cityCenter) rank[b.id] = seen[b.ownerID] = (seen[b.ownerID] ?? -1) + 1;
    }
    for (final city in area.cities) {
      final home = territory.factionIndexAt(city.position.x, city.position.y);
      final isCapital = firstOf[city.ownerID] == city.id;
      final preset = presetOf(city.ownerID);
      // The housing on the core, nearest to the centre first.
      final core = [...area.coreOf(city.id)]..sort((a, b) => a.manhattanDistance(city.position).compareTo(b.manhattanDistance(city.position)));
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
      // The countryside: the tiles round the core, in the country of the city, free, outside every core.
      final reach = CityArea.radiusFor(city.level) + CityArea.countrysideReach;
      final near = <(int, Position, Tile)>[];
      for (var dy = -reach; dy <= reach; dy++) {
        for (var dx = -reach; dx <= reach; dx++) {
          if (dx.abs() + dy.abs() > reach) continue;
          final p = Position(x: city.position.x + dx, y: city.position.y + dy);
          if (used.contains(p) || territory.factionIndexAt(p.x, p.y) != home || area.cityAt(p) != null) continue;
          near.add((dx.abs() + dy.abs(), p, map.getTile(p)));
        }
      }
      near.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : (a.$2.y * 4096 + a.$2.x).compareTo(b.$2.y * 4096 + b.$2.x));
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
      // (forest with wood before the bare), then the farms on grass without a resource or with food.
      take(preset.mines, (t) => t.canBuildMine(), (p, t) => Mine.create(p, isIronMine: t.resourceType == ResourceType.iron, ownerID: city.ownerID));
      final onWood = take(preset.lumberCamps, (t) => t.canBuildLumberCamp() && t.resourceType == ResourceType.wood, (p, t) => LumberCamp.create(p, ownerID: city.ownerID));
      take(preset.lumberCamps - onWood, (t) => t.canBuildLumberCamp(), (p, t) => LumberCamp.create(p, ownerID: city.ownerID));
      take(preset.farms, (t) => t.canBuildFarm() && (t.resourceType == null || t.resourceType == ResourceType.food), (p, t) => Farm.create(p, ownerID: city.ownerID));
    }
    if (added.isEmpty) return state;
    return state.copyWith(buildings: [...state.buildings, ...added], map: map.withTiles(changed));
  }

  static Building _leveled(Building b, int level) {
    var x = b;
    while (x.level < level) {
      x = x.upgrade();
    }
    return x;
  }
}
