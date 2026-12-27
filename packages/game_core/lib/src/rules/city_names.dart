import 'package:game_world/game_world.dart' show RegionLayer;

import '../models/buildings/building.dart';
import '../models/buildings/city_center.dart';
import '../models/game/fog_memory.dart';
import '../models/game/game_state.dart';
import '../models/same_sort.dart';
import 'objectives/objective_library.dart';
import 'objectives/objectives.dart';

/// The names of the cities. A city gets its name once, when the start of its game is done or when it is founded, and keeps it
/// as long as it stands ([CityCenter.cityName], saved with it). No new name is one a standing city carries.
///
/// A name is picked by the position (so a replay names alike), the next free one when taken. In a game with a region layer a
/// city at one of its sites carries the real name (see [_realNames]), and a mission names some cities itself
/// ([Objectives.cityNames], which comes first). The name is only shown, no part of the rules.
abstract final class CityNames {
  /// [state] with a name for every city that has none: all cities of a new game, or of a save from before cities carried
  /// their names (they get the names they showed). The cities a player remembers under fog of war are called the same.
  static GameState assign(GameState state) {
    final cities = _cities(state);
    if (cities.every((c) => c.cityName != null)) return state;
    final names = of(cities, state.regionLayer, ofMission(state));
    final byId = {for (var i = 0; i < cities.length; i++) cities[i].id: names[i]};
    Building named(Building b) {
      final name = byId[b.id];
      return b is CityCenter && b.cityName == null && name != null ? b.copyWith(cityName: name) : b;
    }

    return state.copyWith(
      buildings: [for (final b in state.buildings) named(b)],
      fogMemory: {
        for (final e in state.fogMemory.entries)
          e.key: FogMemory({
            for (final seen in e.value.buildings.entries)
              seen.key: RememberedBuilding(named(seen.value.building), seen.value.round),
          }),
      },
    );
  }

  /// [city], about to be founded in [state], with its name.
  static CityCenter named(GameState state, CityCenter city) =>
      city.copyWith(cityName: of([..._cities(state), city], state.regionLayer, ofMission(state)).last);

  static List<CityCenter> _cities(GameState state) => [
        for (final b in state.buildings)
          if (b is CityCenter) b,
      ];

  /// The names the mission of [state] gives some of its cities (see [Objectives.cityNames]).
  static List<CityName> ofMission(GameState state) {
    final scenario = state.scenario;
    return scenario?.objectives == null ? const [] : ObjectiveLibrary.find(scenario!.id)?.cityNames ?? const [];
  }

  /// The names of [cities], oldest first: those they carry, and for the others the ones they would get now.
  static List<String> of(List<CityCenter> cities, RegionLayer? layer, List<CityName> own) {
    final kept = {for (final c in cities) if (c.cityName != null) c.cityName!};
    final real = layer == null ? const <int, String>{} : _realNames(cities, layer, kept);
    final taken = {...kept, ...real.values};
    final out = <String>[];
    for (var k = 0; k < cities.length; k++) {
      final c = cities[k];
      var name = c.cityName;
      if (name == null) {
        name = real[k] ?? _fromList(c, taken);
        final mission = own.where((n) => n.x == c.position.x && n.y == c.position.y).firstOrNull?.name;
        if (mission != null && !kept.contains(mission)) name = mission;
      }
      out.add(name);
    }
    return List.unmodifiable(out);
  }

  static const _list = [
    'Riverford', 'Eastmarsh', 'Northwatch', 'Stonebridge', 'Oakham', 'Ashford', 'Highgate', 'Westmere',
    'Brightwater', 'Coldharbour', 'Elmstead', 'Fairhaven', 'Greywood', 'Hollowell', 'Ironvale', 'Kingsbury',
    'Lakeshire', 'Millbrook', 'Newhaven', 'Oldcastle', 'Pinecrest', 'Queensport', 'Redcliff', 'Silverton',
    'Thornbury', 'Underhill', 'Valemont', 'Whitby', 'Yarrow', 'Amberley', 'Blackmoor', 'Cresthill',
    'Dunmore', 'Everdale', 'Foxley', 'Glenrock', 'Harrowgate', 'Kestrel', 'Larkspur', 'Moorfield',
  ];

  /// The name of the list for [city] that is not in [taken] yet, and puts it there.
  static String _fromList(CityCenter city, Set<String> taken) {
    // Plain arithmetic: the same on the web as on the device.
    var i = ((city.position.x * 31 + city.position.y * 17) % _list.length + _list.length) % _list.length;
    var round = 0;
    String name() => round == 0 ? _list[i] : '${_list[i]} ${round + 1}';
    while (!taken.add(name())) {
      i++;
      if (i >= _list.length) {
        i = 0;
        round++;
      }
    }
    return name();
  }

  /// How far (in steps along the grid) a city may stand from the site of a real city to carry its name
  /// (a capital of the Europe scenario is founded up to 24 tiles off its site).
  static const int _siteReach = 26;

  /// The real name of each city without a name that stands at a site of the region layer (index in [cities] -> name). The
  /// nearest pairs of city and site come first, so each site names one city at most, and none that is in [kept]; a city that
  /// was founded elsewhere (by a player, later) has none and is named as in every game.
  static Map<int, String> _realNames(List<CityCenter> cities, RegionLayer layer, Set<String> kept) {
    final sites = <(int, int, String)>[
      for (final region in layer.regions)
        for (final s in region.sites)
          if (!kept.contains(layer.nameOfSite(s))) (s.x, s.y, layer.nameOfSite(s)),
    ];
    final pairs = <(int, int, int)>[]; // distance, city, site
    for (var i = 0; i < cities.length; i++) {
      if (cities[i].cityName != null) continue;
      final p = cities[i].position;
      for (var j = 0; j < sites.length; j++) {
        final d = (p.x - sites[j].$1).abs() + (p.y - sites[j].$2).abs();
        if (d <= _siteReach) pairs.add((d, i, j));
      }
    }
    pairs.sortSame((a, b) {
      if (a.$1 != b.$1) return a.$1.compareTo(b.$1);
      return a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$3.compareTo(b.$3);
    });
    final named = <int, String>{};
    final taken = <int>{};
    for (final (_, city, site) in pairs) {
      if (named.containsKey(city) || !taken.add(site)) continue;
      named[city] = sites[site].$3;
    }
    return named;
  }
}
