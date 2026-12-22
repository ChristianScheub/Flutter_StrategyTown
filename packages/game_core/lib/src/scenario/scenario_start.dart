import 'package:game_world/game_world.dart' show Maps;

import '../agents/rule_based/ai_profile.dart';
import '../models/game_rng.dart';
import '../rules/era_rules.dart';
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
import 'start/ai_seat.dart';
import 'start/city_builder.dart';
import 'start/city_founder.dart';
import 'start/land_filler.dart';
import 'start/player_ids.dart';
import 'start/setup_options.dart';
import 'start/start_iron.dart';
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
  static StartedGame build(StartPlan plan, {required int worldSeed}) => switch (plan) {
        SitePlan() => _siteStart(plan, plan.start, worldSeed),
        CirclePlan() => _circleStart(plan, worldSeed),
      };

  /// A generated world and one settler per player on a circle (the free game and the games of the tools).
  static StartedGame _circleStart(CirclePlan plan, int worldSeed) {
    var state = GameState.empty();
    state = state.copyWith(map: TileMap.generated(seed: worldSeed, style: plan.worldStyle));

    // The players in order, each computer player with the profile of its level and play style.
    var players = state.playerManager;
    final profiles = <String, AiProfile>{};
    for (var i = 0; i < plan.seats.length; i++) {
      final seat = plan.seats[i];
      final id = seat.id ?? PlayerIds.defaultFor(isAi: seat.isAi, index: i);
      players = seat.isAi ? players.addAIPlayer(name: seat.name, id: id) : players.addHumanPlayer(name: seat.name, id: id);
      final profile = seat.isAi ? AiSeat.resolve(seat.level, style: seat.style) : null;
      if (profile != null) profiles[id] = profile;
    }
    state = state.copyWith(playerManager: players);
    state = AiSeat.recordIn(state, profiles);
    if (plan.currentId != null) state = state.switchToPlayer(plan.currentId!);

    // One settler each on the circle, then the head start of the level (more resources, a second settler).
    state = placeSettlerCircle(state, state.playerManager.playerIds, plan.radius, GameRng.misc);
    for (final p in state.playerManager.allPlayers.where((p) => p.isAI)) {
      final handicap = (profiles[p.id] ?? plan.defaultProfile).handicap;
      if (!handicap.isNone) state = AiHandicap.applyAtStart(state, p.id, handicap);
    }
    return StartedGame(state: SetupOptions.applyTo(state, plan.options), profiles: profiles);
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
    // profile (and no level in the state), as in a free game.
    final profile = AiSeat.resolve(plan.setup.levels.firstOrNull);
    final profiles = <String, AiProfile>{
      if (profile != null)
        for (final e in playerOf.entries)
          if (e.value != humanId) e.value: profile,
    };
    state = AiSeat.recordIn(state, profiles);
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

    // A faction that starts in a later era knows what that era's start knows (its libraries keep it, see `CityPreset`), and the
    // alliances and wars of the scenario stand from the first round.
    for (final f in factions) {
      final era = profileOf(f).eraOrFirst;
      if (era > 1) state = _seedResearch(state, playerOf[f.id]!, era);
    }
    state = _relate(state, plan.scenario, playerOf);

    // The head start of the level (more resources, a second settler), as in a free game.
    for (final e in playerOf.entries) {
      if (e.value == humanId) continue;
      final handicap = (profiles[e.value] ?? plan.defaultProfile).handicap;
      if (!handicap.isNone) state = AiHandicap.applyAtStart(state, e.value, handicap);
    }

    // The map opens on the capital of the faction the player plays; then the options of the set-up.
    final focus = capitals[human.id]!;
    state = state.copyWith(
      cameraPosition: focus,
      scenario: ScenarioState(
          id: plan.scenario.id,
          regions: start.regions,
          factionOf: {for (final e in playerOf.entries) e.value: e.key},
          allianceLimit: plan.scenario.allianceLimit),
    );
    state = SetupOptions.apply(state, plan.setup);
    return StartedGame(state: state, profiles: profiles, focus: focus);
  }

  /// [owner] knows the technologies of a start in [era] (see [EraPresets]); the free mastery levels of the era it starts in are
  /// not given again at the end of the first round (`giftEra`). Only units without a fight value exist yet (the settlers), so
  /// there is nothing to shape: the units made later are shaped by `ResearchRules.shapeNewUnit` as ever.
  static GameState _seedResearch(GameState state, String owner, int era) {
    final seeded = state.copyWith(research: {...state.research, owner: PlayerResearch(completed: EraPresets.techsFor(era))});
    final stands = EraRules.eraOf(seeded, owner);
    return seeded.copyWith(research: {...seeded.research, owner: seeded.researchOf(owner).copyWith(giftEra: stands)});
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
