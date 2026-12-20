import 'package:riverpod/riverpod.dart';
import 'package:game_world/game_world.dart' show EuropeNation, europeNations;
import '../../agents/rule_based/ai_difficulty.dart';
import '../../agents/rule_based/ai_profile.dart';
import '../../models/models.dart';
import '../../rules/build_rules.dart';
import '../../rules/city_area.dart';
import '../game/game_state_notifier.dart';
import 'game_controller.dart';

/// Starts the Europe scenario: the fixed map, every country a player with its
/// cities already founded, one common level for the computer players.
///
/// A country starts with its capital and `EuropeNation.cities` more cities (the
/// real cities of `europe_data.dart`, moved to the nearest free grass tile of
/// the country), a settler at the capital, and start resources that grow with
/// the number of cities. Everything else is as in a free game: the options of
/// the set-up (fog of war, diplomacy, events, city spacing) are applied the same
/// way, and the computer players play with the level the player chose.
class EuropeStartService {
  final Ref _ref;
  EuropeStartService(this._ref);

  /// The id of the player (the human plays one country).
  static const String humanId = 'human_player_1';

  /// The country played when the set-up names none (or an unknown one).
  static const String defaultNation = 'DEU';

  /// The start resources of a country are the classic start times
  /// `1 + resourcesPerExtraCity x (cities - 1)`. A first value, not tuned.
  static const double resourcesPerExtraCity = 0.5;

  /// Iron lies only on mountains, so some small flat countries have none. A
  /// country without iron within [ironReach] tiles of its capital gets
  /// [ironDeposits] deposits (a mountain with iron) outside its city land.
  static const int ironReach = 12;
  static const int ironDeposits = 2;
  static const int ironAmount = 40;

  /// How far the start cities are built up. A city starts as a town (level [cityLevel], the capital
  /// level [capitalLevel]: a bigger area of its own, radius 3 and 4), with the [housing] that level
  /// needs people for (see `CityArea.peopleNeededFor`), and farms, lumber camps and mines in its
  /// countryside, on the nearest tiles that fit. First values, not tuned.
  static const int cityLevel = 3, capitalLevel = 5;
  static const int housing = 2, capitalHousing = 3;
  static const int farms = 2, lumberCamps = 2, mines = 1;

  /// How far from its site in the table (counted along the grid) a city may be
  /// moved to find a free grass tile of its country: the ordinary generator
  /// makes forests and mountains in blocks, and a real city can lie in one. The
  /// capital may move farther, so that it stays the first city (the block of forest and
  /// mountain round Belgrade is about 16 tiles wide: with 24 the capital of Serbia is at most
  /// 18 tiles from the real one in 12 seeds).
  static const int capitalReach = 24;
  static const int cityReach = 10;

  /// The country of the set-up (the default one when it names none).
  static EuropeNation nationOf(GameSetup setup) =>
      europeNations.firstWhere((n) => n.id == setup.nation, orElse: () => europeNations.firstWhere((n) => n.id == defaultNation));

  /// Starts the game of [setup] (see `GameSetup.scenario`); false when it
  /// could not be started.
  bool start(GameSetup setup) {
    try {
      final human = nationOf(setup);
      final controller = _ref.read(gameControllerProvider);
      final notifier = _ref.read(gameStateProvider.notifier);
      controller.startNewGame();
      // The fixed map instead of a generated one; the seed shapes its mountains, forests and resources.
      final fresh = _ref.read(gameStateProvider);
      notifier.updateState(fresh.copyWith(map: TileMap.fixed(TileMap.europeScenario, seed: fresh.map.seed)));

      // The players: the human first, then the others by name.
      final playerOf = <String, String>{}; // country id -> player id
      if (!controller.addHumanPlayer(human.name, playerId: humanId)) return false;
      playerOf[human.id] = humanId;
      var k = 0;
      for (final n in europeNations) {
        if (n.id == human.id) continue;
        final id = 'ai_player_${++k}';
        if (!controller.addAIPlayer(n.name, playerId: id)) return false;
        playerOf[n.id] = id;
      }
      // One level for all computer players (Easy when the set-up names none, an unknown one or one that cannot be played).
      final named = AiDifficulty.byName(setup.levels.firstOrNull ?? '');
      final level = named != null && named.available ? named : AiDifficulty.easy;
      for (final e in playerOf.entries) {
        if (e.value != humanId) notifier.setAiPlayerProfile(e.value, level.profile);
      }
      controller.switchToPlayer(humanId);

      var state = _ref.read(gameStateProvider);
      final capitals = <String, Position>{};
      final cityCount = <String, int>{};
      for (var i = 0; i < europeNations.length; i++) {
        final nation = europeNations[i];
        final owner = playerOf[nation.id]!;
        var cities = 0;
        for (final site in nation.sites) {
          if (cities >= 1 + nation.cities) break;
          final founded = _foundNear(state, owner, site, i, cities == 0 ? capitalReach : cityReach);
          if (founded == null) continue;
          state = founded.$1;
          capitals.putIfAbsent(nation.id, () => founded.$2);
          cities++;
        }
        final capital = capitals[nation.id];
        if (capital == null) return false;
        cityCount[nation.id] = cities;
        state = state.copyWith(units: [
          ...state.units,
          UnitFactory.createUnit(UnitType.settler, capital, ownerID: owner, currentTurn: state.turn),
        ]);
        state = state.updatePlayerResources(owner, _startResources(state.getPlayerResources(owner), cities));
      }
      for (var i = 0; i < europeNations.length; i++) {
        state = _ensureIron(state, i, capitals[europeNations[i].id]!);
      }
      state = _buildUp(state);
      // The head start of the level (more resources, a second settler), as in a free game.
      for (final e in playerOf.entries) {
        if (e.value == humanId) continue;
        final handicap = notifier.aiProfileOf(e.value).handicap;
        if (!handicap.isNone) state = AiHandicap.applyAtStart(state, e.value, handicap);
      }
      // The map opens on the capital of the country the player plays.
      state = state.copyWith(cameraPosition: capitals[human.id]);
      notifier.updateState(state);

      notifier.setFogOfWar(setup.fogOfWar);
      notifier.setCityGap(setup.citySpacing.gap);
      notifier.setDiplomacyDeep(setup.diplomacy == DiplomacyMode.deep);
      notifier.setEventFrequency(setup.events);
      notifier.setSkyFrequency(setup.events.isOn ? setup.sky : EventFrequency.off);
      return true;
    } catch (e, st) {
      print('The Europe scenario could not be started: $e\n$st');
      return false;
    }
  }

  static ResourcesCollection _startResources(ResourcesCollection base, int cities) {
    final factor = 1 + resourcesPerExtraCity * (cities - 1);
    var res = base;
    for (final t in ResourceType.values) {
      final extra = (base.getAmount(t) * (factor - 1)).round();
      if (extra > 0) res = res.add(t, extra);
    }
    return res;
  }

  /// The tiles around the origin by their distance (nearest first), up to [capitalReach].
  static final List<(int, int)> _spiral = () {
    final all = <(int, int)>[
      for (var dy = -capitalReach; dy <= capitalReach; dy++)
        for (var dx = -capitalReach; dx <= capitalReach; dx++)
          if (dx.abs() + dy.abs() <= capitalReach) (dx, dy),
    ];
    all.sort((a, b) {
      final d = (a.$1.abs() + a.$2.abs()).compareTo(b.$1.abs() + b.$2.abs());
      return d != 0 ? d : (a.$2 * 64 + a.$1).compareTo(b.$2 * 64 + b.$1);
    });
    return all;
  }();

  /// Founds a city of [owner] on the free grass tile of country [nationIndex]
  /// nearest to [site], with the rule of the game (a settler, so that every
  /// condition is checked). Returns the new state and the tile, or null.
  (GameState, Position)? _foundNear(GameState state, String owner, EuropeSite site, int nationIndex, int reach) {
    for (final (dx, dy) in _spiral) {
      if (dx.abs() + dy.abs() > reach) break;
      final x = site.x + dx, y = site.y + dy;
      if (state.map.nationIndexAt(x, y) != nationIndex) continue;
      if (!state.map.getTileAt(x, y).canBuildOn) continue;
      final at = Position(x: x, y: y);
      final settler = UnitFactory.createUnit(UnitType.settler, at, ownerID: owner, currentTurn: state.turn);
      final result = BuildRules.foundCity(state.copyWith(units: [...state.units, settler]), owner, settler.id);
      if (result.ok) return (result.state, at);
    }
    return null;
  }

  /// Builds up every city: its level, its housing in the core and farms, lumber camps and mines in its
  /// countryside, all of them directly (the start is not paid for: no resources are spent and nothing
  /// needs to be researched), on tiles that fit and are free, outside the cores for the farms (the
  /// rule of the game), in the country of the city. The cities and the tiles are worked out once.
  GameState _buildUp(GameState state) {
    // The levels first: they decide the size of the cores.
    final firstOf = <String, String>{}; // player -> its first city, the capital
    for (final b in state.buildings) {
      if (b.type == BuildingType.cityCenter) firstOf.putIfAbsent(b.ownerID, () => b.id);
    }
    int target(Building b) => firstOf[b.ownerID] == b.id ? capitalLevel : cityLevel;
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
        final home = first.map.nationIndexAt(city.position.x, city.position.y);
        final free = area.coreOf(city.id).where((p) => !used.contains(p) && first.map.nationIndexAt(p.x, p.y) == home && first.map.getTile(p).canBuildOn).length;
        if (free < (firstOf[city.ownerID] == city.id ? capitalHousing : housing)) small.add(city.id);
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

    for (final city in area.cities) {
      final nation = map.nationIndexAt(city.position.x, city.position.y);
      final isCapital = firstOf[city.ownerID] == city.id;
      // The housing on the core, nearest to the centre first.
      final core = [...area.coreOf(city.id)]..sort((a, b) => a.manhattanDistance(city.position).compareTo(b.manhattanDistance(city.position)));
      var houses = small.contains(city.id) ? 0 : (isCapital ? capitalHousing : housing);
      for (final p in core) {
        if (houses == 0) break;
        final t = map.getTile(p);
        // A core can reach over a border: the housing stands in the country of its city.
        if (used.contains(p) || !t.canBuildOn || map.nationIndexAt(p.x, p.y) != nation) continue;
        place(state.createBuilding(BuildingType.housing, p, ownerID: city.ownerID), t);
        houses--;
      }
      // The countryside: the tiles round the core, in the country of the city, free, outside every core.
      final reach = CityArea.radiusFor(city.level) + CityArea.countrysideReach;
      final near = <(int, Position, Tile)>[];
      for (var dy = -reach; dy <= reach; dy++) {
        for (var dx = -reach; dx <= reach; dx++) {
          if (dx.abs() + dy.abs() > reach) continue;
          final p = Position(x: city.position.x + dx, y: city.position.y + dy);
          if (used.contains(p) || map.nationIndexAt(p.x, p.y) != nation || area.cityAt(p) != null) continue;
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
      take(mines, (t) => t.canBuildMine(), (p, t) => Mine.create(p, isIronMine: t.resourceType == ResourceType.iron, ownerID: city.ownerID));
      final onWood = take(lumberCamps, (t) => t.canBuildLumberCamp() && t.resourceType == ResourceType.wood, (p, t) => LumberCamp.create(p, ownerID: city.ownerID));
      take(lumberCamps - onWood, (t) => t.canBuildLumberCamp(), (p, t) => LumberCamp.create(p, ownerID: city.ownerID));
      take(farms, (t) => t.canBuildFarm() && (t.resourceType == null || t.resourceType == ResourceType.food), (p, t) => Farm.create(p, ownerID: city.ownerID));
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

  /// Gives the country at [nationIndex] iron deposits when it has none near its capital.
  GameState _ensureIron(GameState state, int nationIndex, Position capital) {
    final map = state.map;
    for (var dy = -ironReach; dy <= ironReach; dy++) {
      for (var dx = -ironReach; dx <= ironReach; dx++) {
        final x = capital.x + dx, y = capital.y + dy;
        if (map.nationIndexAt(x, y) == nationIndex && map.getTileAt(x, y).resourceType == ResourceType.iron) return state;
      }
    }
    final area = CityArea.of(state);
    final placed = <Position>[];
    final tiles = <Tile>[];
    // Outside the core of the capital as it will be (see [capitalLevel]) and within its countryside.
    for (var dist = CityArea.radiusFor(capitalLevel) + 1; dist <= 9 && tiles.length < ironDeposits; dist++) {
      for (var dy = -dist; dy <= dist && tiles.length < ironDeposits; dy++) {
        for (var dx = -dist; dx <= dist && tiles.length < ironDeposits; dx++) {
          if (dx.abs() + dy.abs() != dist) continue;
          final p = Position(x: capital.x + dx, y: capital.y + dy);
          if (map.nationIndexAt(p.x, p.y) != nationIndex) continue;
          final t = map.getTile(p);
          if (!t.canBuildOn || area.cityAt(p) != null) continue;
          if (placed.any((q) => q.manhattanDistance(p) < 3)) continue;
          placed.add(p);
          tiles.add(t.copyWith(type: TileType.mountain, resourceType: ResourceType.iron, resourceAmount: ironAmount));
        }
      }
    }
    return tiles.isEmpty ? state : state.copyWith(map: map.withTiles(tiles));
  }
}

/// Provider for the [EuropeStartService].
final europeStartServiceProvider = Provider<EuropeStartService>((ref) => EuropeStartService(ref));
