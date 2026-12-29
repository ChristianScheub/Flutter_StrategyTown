import '../rules/air/air_bases.dart';
import '../rules/city_names.dart';
import 'package:game_world/game_world.dart' show Maps;

import 'leaders.dart';
import '../models/ai/ai_handicap.dart';
import '../models/ai/ai_setting.dart';
import '../models/game_rng.dart';
import '../rules/era_rules.dart';
import '../rules/research_rules.dart';
import '../models/buildings/building.dart';
import '../models/game/game_events.dart';
import '../models/game/objective_state.dart';
import '../models/map/tile.dart';
import '../rules/start/settler_circle.dart';
import '../models/game/game_state.dart';
import '../models/game/diplomacy.dart';
import '../models/game/scenario_state.dart';
import '../models/research/player_research.dart';
import '../models/map/position.dart';
import '../models/map/tile_map.dart';
import '../models/resource/resource.dart';
import '../models/resource/resources_collection.dart';
import '../models/units/unit.dart';
import '../models/units/unit_factory.dart';
import 'faction.dart';
import 'presets/city_preset.dart';
import 'presets/era_presets.dart';
import 'presets/start_profile.dart';
import 'scenario.dart';
import 'drawn/map_check.dart';
import 'start/ai_seat.dart';
import 'start/city_builder.dart';
import 'start/city_founder.dart';
import 'start/land_filler.dart';
import 'start/player_ids.dart';
import 'start/setup_options.dart';
import 'start/start_iron.dart';
import 'start/start_options.dart';
import 'started_game.dart';

/// The one entry that turns a resolved [StartPlan] into a game that is ready to be played (see [StartedGame]). Pure: it
/// touches no notifier and no screen; the adapter (`GameStarter`) adopts the result.
///
/// The order of the steps is code, not a pipeline: it is the order the id stream and the `GameRng.misc` stream were drawn in
/// before the scenario engine, pinned by the differential tests against the frozen oracle.
abstract final class ScenarioStart {
  /// The id of the one human player; the computer players are `ai_player_1`, `ai_player_2`, ... in the order of the factions.
  static const String humanId = PlayerIds.human;

  /// Builds the game of [plan] on the world made from [worldSeed]. Throws a `MapNotLoadedError` if the map or the region
  /// layer of the scenario is not built in or loaded (the adapter loads them first), and a [StateError] if a faction cannot
  /// found a city at any of its sites.
  static StartedGame build(StartPlan plan, {required int worldSeed}) {
    final game = switch (plan) {
      SitePlan() => _siteStart(plan, plan.start, worldSeed),
      CirclePlan() => _circleStart(plan, worldSeed),
      // A mission is the same map at every start.
      PlacedPlan() => _placedStart(plan, plan.start),
    };
    // The cities of the start are named together, once all of them stand.
    return StartedGame(state: CityNames.assign(game.state), focus: game.focus);
  }

  /// A generated world and one settler per player on a circle (the free game and the games of the tools).
  static StartedGame _circleStart(CirclePlan plan, int worldSeed) {
    final drawn = plan.drawn;
    if (drawn != null) {
      if (plan.seats.length > drawn.starts.length) {
        throw StateError('the map ${drawn.name} has ${drawn.starts.length} start places, not ${plan.seats.length}');
      }
      final issue = MapCheck.check(drawn).where((i) => i.kind.blocking).firstOrNull;
      if (issue != null) throw StateError('the map ${drawn.name} cannot be played: $issue');
    }
    var state = GameState.empty();
    state = state.copyWith(map: drawn == null ? TileMap.generated(seed: worldSeed) : TileMap.drawn(drawn, seed: worldSeed, endless: plan.endless));

    // The players in order, each computer player with the setting of its level and play style.
    var players = state.playerManager;
    final settings = <String, AiSetting>{};
    final leaders = _leaderNames(plan, worldSeed).iterator;
    for (var i = 0; i < plan.seats.length; i++) {
      final seat = plan.seats[i];
      final id = seat.id ?? PlayerIds.defaultFor(isAi: seat.isAi, index: i);
      final name = seat.isAi && leaders.moveNext() ? leaders.current : seat.name;
      players = seat.isAi ? players.addAIPlayer(name: name, id: id) : players.addHumanPlayer(name: name, id: id);
      final setting = seat.isAi ? AiSeat.resolve(seat.level, style: seat.style) : null;
      if (setting != null) settings[id] = setting;
    }
    state = state.copyWith(playerManager: players);
    state = AiSeat.recordIn(state, settings);
    if (plan.currentId != null) state = state.switchToPlayer(plan.currentId!);

    // One settler each, on the circle or on the places of a drawn map, then the head start of the level (more resources,
    // a second settler).
    var options = plan.options;
    Position? focus;
    if (drawn == null) {
      state = placeSettlerCircle(state, state.playerManager.playerIds, plan.radius, GameRng.misc);
    } else {
      final places = [for (final (x, y) in drawn.starts.take(plan.seats.length)) Position(x: x, y: y)];
      final ids = state.playerManager.playerIds;
      state = state.copyWith(units: [
        ...state.units,
        for (var i = 0; i < ids.length; i++) UnitFactory.createUnit(UnitType.settler, places[i], ownerID: ids[i], currentTurn: state.turn),
      ]);
      // A city spacing wider than the places are apart would stop a rival from founding on its place.
      options = options.cappedCityGap(_closest(places));
      final human = plan.seats.indexWhere((s) => !s.isAi);
      focus = places[human < 0 ? 0 : human];
      state = state.copyWith(cameraPosition: focus);
    }
    for (final p in state.playerManager.allPlayers.where((p) => p.isAI)) {
      final handicap = (settings[p.id] ?? plan.defaultSetting).level.handicap;
      if (!handicap.isNone) state = AiHandicap.applyAtStart(state, p.id, handicap);
    }
    return StartedGame(state: SetupOptions.applyTo(state, options), focus: focus);
  }

  /// The names of the computer seats of [plan], in order; none if the plan keeps the names of its seats.
  static List<String> _leaderNames(CirclePlan plan, int worldSeed) {
    if (!plan.namesLeaders) return const [];
    final picked = Leaders.pick(
      [for (final s in plan.seats) if (s.isAi) (level: s.level, style: s.style)],
      seed: worldSeed,
      taken: {for (final s in plan.seats) if (!s.isAi) s.name},
      nameOf: plan.leaderName,
    );
    return [for (final l in picked) plan.leaderName?.call(l) ?? l.name];
  }

  /// The smallest distance along the grid between two of [places].
  static int _closest(List<Position> places) {
    var least = 1 << 20;
    for (var i = 0; i < places.length; i++) {
      for (var j = i + 1; j < places.length; j++) {
        final d = places[i].manhattanDistance(places[j]);
        if (d < least) least = d;
      }
    }
    return least;
  }

  static StartedGame _siteStart(SitePlan plan, SiteStart start, int worldSeed) {
    final layer = Maps.layerOf(start.regions);
    final factions = start.factionsOn(layer);
    final territory = FactionTerritory(layer, factions);
    final human = factions.firstWhere((f) => f.id == plan.factionId, orElse: () => factions.firstWhere((f) => f.id == start.defaultFaction));
    // How each faction starts: its own profile over the scenario's over the standard (today's Europe 2020).
    final scenarioProfile = plan.scenario.profile.over(StartProfile.standard);
    StartProfile profileOf(Faction f) => f.profile.over(scenarioProfile);
    // How its cities are built up: the preset its profile names, else the table by its strength, else the standard.
    CityPreset cityPresetOf(Faction f) => profileOf(f).cityPresetFor(SiteStart.strengthOf(f, layer));

    // The world and the players: the human first, then the others in the order of the factions.
    var state = GameState.empty();
    state = state.copyWith(map: TileMap.fixed(start.mapId, seed: worldSeed));
    var players = state.playerManager.addHumanPlayer(name: human.name, id: humanId);
    final playerOf = <String, String>{human.id: humanId}; // faction id -> player id
    var k = 0;
    for (final f in factions) {
      if (f.id == human.id) continue;
      final id = PlayerIds.ai(++k);
      players = players.addAIPlayer(name: f.name, id: id);
      playerOf[f.id] = id;
    }
    state = state.copyWith(playerManager: players);

    // One level for all computer players: the first of the set-up. A level that does not resolve leaves the game's default
    // setting (and no level in the state), as in a free game.
    final setting = AiSeat.resolve(plan.setup.levels.firstOrNull);
    final settings = <String, AiSetting>{
      if (setting != null)
        for (final e in playerOf.entries)
          if (e.value != humanId) e.value: setting,
    };
    state = AiSeat.recordIn(state, settings);
    state = state.switchToPlayer(humanId);

    // The cities of every faction, a settler at its capital, and start resources that grow with the cities.
    final capitals = <String, Position>{};
    for (var i = 0; i < factions.length; i++) {
      final faction = factions[i];
      final owner = playerOf[faction.id]!;
      final regions = [for (final id in faction.regions) if (layer.indexOf(id) >= 0) layer.regions[layer.indexOf(id)]];
      final wanted = 1 + start.citiesBesideCapital(faction, layer);
      var cities = 0;
      for (final site in [for (final r in regions) ...r.sites]) {
        if (cities >= wanted) break;
        final founded = CityFounder.foundNear(
            state, owner, site, i, cities == 0 ? CityFounder.capitalReach : CityFounder.cityReach, territory);
        if (founded == null) continue;
        state = founded.$1;
        capitals.putIfAbsent(faction.id, () => founded.$2);
        cities++;
      }
      final capital = capitals[faction.id];
      if (capital == null) {
        throw StateError('the faction ${faction.id} could not found a city: it needs a region of the layer with a site on land it can build on');
      }
      state = state.copyWith(units: [
        ...state.units,
        UnitFactory.createUnit(UnitType.settler, capital, ownerID: owner, currentTurn: state.turn),
      ]);
      state = state.updatePlayerResources(owner, _startResources(state.getPlayerResources(owner), cities, profileOf(faction).perExtraCity));
    }
    for (var i = 0; i < factions.length; i++) {
      state = StartIron.ensure(state, i, capitals[factions[i].id]!, territory, preset: cityPresetOf(factions[i]));
    }
    final presetOf = <String, CityPreset>{for (final f in factions) playerOf[f.id]!: cityPresetOf(f)};
    state = CityBuilder.buildUp(state, territory, (owner) => presetOf[owner]!);
    // The land beyond the cities: a wall along the border and outposts that fill the inside (only where the profile says so).
    // (no wall between the factions of a start alliance: it would keep their units from helping each other)
    final alliedFactions = <(int, int)>{
      for (final a in plan.scenario.alliances)
        for (final m in a.members)
          for (final n in a.members)
            if (m != n) (factions.indexWhere((f) => f.id == m), factions.indexWhere((f) => f.id == n)),
    };
    state = LandFiller.fill(state, territory, [for (final f in factions) playerOf[f.id]], (i) => profileOf(factions[i]).land,
        allied: (a, b) => alliedFactions.contains((a, b)));
    state = _raised(state, {for (final f in factions) playerOf[f.id]!: profileOf(f).extraLevels ?? 0});

    // A faction that starts in a later era knows what that era's start knows (its libraries keep it, see `CityPreset`), and the
    // alliances and wars of the scenario stand from the first round.
    for (final f in factions) {
      final era = profileOf(f).eraOrFirst;
      if (era > 1) state = _seedResearch(state, playerOf[f.id]!, EraPresets.techsFor(era));
    }
    state = _relate(state, plan.scenario, playerOf);

    // The head start of the level (more resources, a second settler), as in a free game.
    for (final e in playerOf.entries) {
      if (e.value == humanId) continue;
      final handicap = (settings[e.value] ?? plan.defaultSetting).level.handicap;
      if (!handicap.isNone) state = AiHandicap.applyAtStart(state, e.value, handicap);
    }

    // The real capital of every country (its first city) is its capital from the start (see `CapitalRules`).
    final capitalIds = <String, String>{
      for (final f in factions)
        playerOf[f.id]!: state.buildings
            .firstWhere((b) => b.type == BuildingType.cityCenter && b.position == capitals[f.id])
            .id,
    };

    // The map opens on the capital of the faction the player plays; then the options of the set-up.
    final focus = capitals[human.id]!;
    state = state.copyWith(
      capitals: capitalIds,
      cameraPosition: focus,
      scenario: ScenarioState(
          id: plan.scenario.id,
          regions: start.regions,
          factionOf: {for (final e in playerOf.entries) e.value: e.key},
          allianceLimit: plan.scenario.allianceLimit),
    );
    state = SetupOptions.apply(state, plan.setup);
    return StartedGame(state: state, focus: focus);
  }

  /// Every building but the city centres [extra] levels of its owner higher, where its type has so many.
  static GameState _raised(GameState state, Map<String, int> extra) {
    if (extra.values.every((n) => n == 0)) return state;
    return state.copyWith(buildings: [
      for (final b in state.buildings)
        if (b.type != BuildingType.cityCenter && (extra[b.ownerID] ?? 0) > 0) _higher(b, extra[b.ownerID]!) else b,
    ]);
  }

  static Building _higher(Building b, int levels) {
    final wanted = b.level + levels;
    final max = b.maxLevel;
    return CityBuilder.leveled(b, max == null || wanted < max ? wanted : max);
  }

  /// [owner] knows [techs] (for a start in an era: see [EraPresets]); the free mastery levels of the era it starts in are
  /// not given again at the end of the first round (`giftEra`). Only units without a fight value exist yet (the settlers), so
  /// there is nothing to shape: the units made later are shaped by `ResearchRules.shapeNewUnit` as ever.
  static GameState _seedResearch(GameState state, String owner, Set<String> techs) {
    final seeded = state.copyWith(research: {...state.research, owner: PlayerResearch(completed: techs)});
    final stands = EraRules.eraOf(seeded, owner);
    return seeded.copyWith(research: {...seeded.research, owner: seeded.researchOf(owner).copyWith(giftEra: stands)});
  }

  /// A sketched map with every building and unit of every side placed by hand.
  static StartedGame _placedStart(PlacedPlan plan, PlacedStart start) {
    final scenario = plan.scenario;
    var state = GameState.empty().copyWith(map: TileMap.fixed(start.mapId, seed: start.worldSeed));

    var players = state.playerManager;
    final playerOf = <String, String>{}; // side id -> player id
    final settings = <String, AiSetting>{};
    var human = 0, ai = 0;
    for (final side in start.sides) {
      final seat = side.seat;
      final id = seat.isAi ? PlayerIds.ai(++ai) : (human++ == 0 ? humanId : throw StateError('${scenario.id}: one human side only'));
      players = seat.isAi ? players.addAIPlayer(name: seat.name, id: id) : players.addHumanPlayer(name: seat.name, id: id);
      playerOf[seat.id ?? id] = id;
      final setting = seat.isAi ? AiSeat.resolve(seat.level, style: seat.style) : null;
      if (setting != null) settings[id] = setting;
    }
    state = AiSeat.recordIn(state.copyWith(playerManager: players), settings);
    state = state.switchToPlayer(humanId);

    Position? focus;
    final tags = <String, List<String>>{};
    final seats = <String, SeatRole>{};
    var i = 0;
    for (final side in start.sides) {
      final owner = playerOf.values.elementAt(i++);
      if (side.role != null) seats[owner] = side.role!;
      if (side.techs.isNotEmpty) {
        // A side a mission gives a role needs no library: without one it only fights with what it knows.
        if (side.role == null && !side.pieces.any((p) => p.building == BuildingType.library)) {
          throw StateError('${scenario.id}: ${side.seat.name} has technologies but no library');
        }
        state = _seedResearch(state, owner, side.techs);
      }
      final stock = side.stock;
      if (stock != null) {
        final base = state.getPlayerResources(owner);
        state = state.updatePlayerResources(
            owner, ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: stock[t] ?? base.getAmount(t))}));
      }
      for (final piece in side.pieces) {
        final at = piece.position;
        final tile = state.map.getTile(at);
        if (piece.building case final type?) {
          if (tile.type == TileType.water || tile.hasBuilding) {
            throw StateError('${scenario.id}: no ${type.name} can stand at ${piece.x},${piece.y}');
          }
          final building = CityBuilder.leveled(state.createBuilding(type, at, ownerID: owner), piece.level);
          // A farm placed by hand on plain grass stands on a field, as every farm does.
          final placed = (type == BuildingType.farm ? tile.ploughed : tile).copyWith(hasBuilding: true);
          state = state.copyWith(map: state.map.withTile(placed), buildings: [...state.buildings, building]);
        } else {
          final made = UnitFactory.createUnit(piece.unit!, at, ownerID: owner, currentTurn: state.turn);
          if (made.isNaval ? tile.type != TileType.water : !tile.isWalkable) {
            throw StateError('${scenario.id}: no ${made.type.name} can stand at ${piece.x},${piece.y}');
          }
          final unit = ResearchRules.shapeNewUnit(state, owner, made);
          state = state.copyWith(units: [...state.units, unit]);
          if (piece.tag != null) (tags[piece.tag!] ??= []).add(unit.id);
        }
        if (owner == humanId) focus ??= at;
      }
    }
    // Aircraft stand on their base, wherever the mission drew them.
    state = AirBases.station(state, [for (final u in state.units) u.id]);
    state = _relate(state, scenario, playerOf);

    // The head start of the level, as in every game; not for a directed side, whose strength is written in its pieces.
    for (final e in settings.entries) {
      if (seats[e.key] != SeatRole.directed && !e.value.level.handicap.isNone) {
        state = AiHandicap.applyAtStart(state, e.key, e.value.level.handicap);
      }
    }

    if (start.ruins.isNotEmpty) {
      state = state.copyWith(
          events: state.events.copyWith(sites: [
        for (final (x, y) in start.ruins)
          FindSite(id: 'ruin@$x,$y', kind: EventKind.find, player: humanId, x: x, y: y),
      ]));
    }

    final objectives = scenario.objectives;
    state = state.copyWith(
      cameraPosition: focus ?? state.cameraPosition,
      scenario: ScenarioState(
        id: scenario.id,
        factionOf: {for (final e in playerOf.entries) e.value: e.key},
        seats: seats,
        objectives: objectives == null ? null : ObjectiveState(side: humanId, stage: objectives.stages.first.id, tags: tags),
      ),
    );
    state = SetupOptions.applyTo(state, StartOptions(fogOfWar: start.fogOfWar, researchVictory: false));
    return StartedGame(state: state, focus: focus);
  }

  /// The start alliances and wars of [scenario], written for every pair of their members (wars first: a pair named in both an
  /// alliance and a war is allied). Not checked: it is the author's business that the groups are whole and that they do not
  /// hold every player (the game would be over in the second round).
  static GameState _relate(GameState state, Scenario scenario, Map<String, String> playerOf) {
    if (scenario.alliances.isEmpty && scenario.wars.isEmpty) return state;
    var d = state.diplomacy;
    void pairs(List<String> members, DiplomaticStatus status) {
      final ids = [for (final m in members) if (playerOf[m] != null) playerOf[m]!];
      for (var a = 0; a < ids.length; a++) {
        for (var b = a + 1; b < ids.length; b++) {
          d = d.withRelation(ids[a], ids[b], Relation(status, since: state.turn));
        }
      }
    }

    for (final w in scenario.wars) {
      pairs(w.members, DiplomaticStatus.war);
    }
    for (final a in scenario.alliances) {
      pairs(a.members, DiplomaticStatus.alliance);
    }
    return state.copyWith(diplomacy: d);
  }

  static ResourcesCollection _startResources(ResourcesCollection base, int cities, double perExtraCity) {
    final factor = 1 + perExtraCity * (cities - 1);
    var res = base;
    for (final t in ResourceType.values) {
      final extra = (base.getAmount(t) * (factor - 1)).round();
      if (extra > 0) res = res.add(t, extra);
    }
    return res;
  }
}
