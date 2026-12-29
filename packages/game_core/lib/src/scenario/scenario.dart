import 'package:game_world/game_world.dart' show DrawnMap, RegionLayer;

import '../models/ai/ai_difficulty.dart';
import '../models/ai/ai_setting.dart';
import '../models/buildings/building.dart';
import '../models/game/game_setup.dart';
import '../models/game/objective_state.dart';
import '../models/map/position.dart';
import '../models/resource/resource.dart';
import '../models/units/unit.dart';
import '../rules/objectives/objectives.dart';
import '../rules/objectives/orders.dart';
import 'city_count.dart';
import 'faction.dart';
import 'leaders.dart';
import 'presets/start_profile.dart';
import 'relations.dart';
import 'setup_option.dart';
import 'setup_policy.dart';
import 'start/player_ids.dart';
import 'start/start_options.dart';

part 'placed_start.dart';


/// How a game starts: the first axis of a scenario. Sealed, so that every place that starts a game must say what it does
/// for each kind.
sealed class StartKind {
  const StartKind();
}

/// A generated world with one settler per player on a circle round the origin: the free game.
final class CircleStart extends StartKind {
  const CircleStart();
}

/// A fixed map with cities and buildings at the sites of its region layer.
final class SiteStart extends StartKind {
  const SiteStart({
    required this.mapId,
    required this.regions,
    required this.defaultFaction,
    required this.cities,
    this.factions,
  });

  /// The terrain map (see `Maps`) and the region layer (see `RegionLayer`) the game is played on.
  final String mapId, regions;

  /// The faction played when the set-up names none, or one that is not there.
  final String defaultFaction;

  /// How many cities beside its capital a faction starts with.
  final CityCount cities;

  /// The factions, in the order the players are made; null: one per region ([Factions.perRegion]).
  final List<Faction>? factions;

  /// The factions of the game on [layer]: the ones the scenario names, or one per region.
  List<Faction> factionsOn(RegionLayer layer) => factions ?? Factions.perRegion(layer);

  /// How many cities [faction] starts with beside its capital (from the strength of its regions on [layer]).
  int citiesBesideCapital(Faction faction, RegionLayer layer) => cities.of(strengthOf(faction, layer));

  /// The strength of [faction]: the sum of the strength of its regions on [layer].
  static int strengthOf(Faction faction, RegionLayer layer) =>
      faction.regions.fold<int>(0, (sum, id) => sum + (layer.indexOf(id) >= 0 ? layer.regions[layer.indexOf(id)].strength : 0));
}

/// One scenario: an immutable value in its own file. The rest of the game (rules, AI, victory, scoring) is the free
/// game's, whatever the scenario.
final class Scenario {
  const Scenario({required this.id, required this.title, required this.start, this.blurb = '', this.group = '', this.factionNoun = 'faction',
      this.setup = SetupPolicy.free,
      this.profile = const StartProfile(),
      this.alliances = const [],
      this.wars = const [],
      this.allianceLimit,
      this.objectives});

  /// The free game: a circle of settlers on a generated world. It is never in the catalog and never in a `ScenarioState`
  /// (a free game has no scenario), so its saves and checksums do not move.
  static const Scenario free = Scenario(id: 'free', title: 'Free game', start: CircleStart());

  /// The id in the catalog, in a save (`ScenarioState.id`) and in the remembered set-up.
  final String id;
  final String title;
  final String blurb;

  /// The heading of the menu the scenario is listed under.
  final String group;

  /// What the UI calls a faction of this scenario in the singular ("country", "nation", "people"); the plural adds an "s"
  /// (or turns a final "y" into "ies").
  final String factionNoun;
  String get factionNounPlural =>
      factionNoun.endsWith('y') ? '${factionNoun.substring(0, factionNoun.length - 1)}ies' : '${factionNoun}s';

  final StartKind start;

  /// How the factions start where a faction's own profile says nothing (era, how the cities are built, the start resources);
  /// unset fields are the standard (`StartProfile.standard`).
  final StartProfile profile;

  /// Alliances and wars that exist from the first round, by faction id (any number of members each).
  final List<Alliance> alliances;
  final List<War> wars;

  /// How many players an alliance may hold in this scenario (null: the game's, `Diplomacy.maxAlliance`). Only the proposal of
  /// an alliance (by the human or by a computer player: both go through the rules) and the text of the diplomacy window read
  /// it; the AI's own logic never compares with it.
  final int? allianceLimit;

  /// The goals of a mission (null: the game ends as the free game does).
  final Objectives? objectives;

  /// What the player may choose of the set-up (see [SetupPolicy]); the free game and most scenarios leave it all free.
  final SetupPolicy setup;

  /// The options a screen does not offer: the ones the kind of start cannot use (a start at sites has no rivals to choose, no
  /// start distance and no generated world; the level of the computer players is the one `levels[0]`; its cities stand where
  /// the map puts them, so there is no city spacing) and those the policy hides.
  Set<SetupOption> get hiddenOptions => {
        ...setup.hidden,
        if (start is PlacedStart) ...SetupOption.values,
        if (start is SiteStart) ...const {SetupOption.rivals, SetupOption.distance, SetupOption.citySpacing},
      };

  /// [setup] as a start of this scenario takes it: what the policy fixes has the preset's value, and a start at sites has no
  /// city spacing (a remembered set-up may still name one).
  GameSetup enforce(GameSetup setup) {
    final enforced = this.setup.enforce(setup);
    // Copied only when there is something to take out: `copyWith` also fills an empty list of levels with one.
    if (start is! SiteStart || enforced.citySpacing == CitySpacing.close) return enforced;
    return enforced.copyWith(citySpacing: CitySpacing.close);
  }

  /// The faction played when the set-up names none (or one that is not there); null for a start without factions.
  String? get defaultFaction => switch (start) {
        SiteStart s => s.defaultFaction,
        CircleStart() || PlacedStart() => null,
      };

  /// What a start of this scenario does with the choices of [setup] (the AI level `setup.levels[0]`, the options; for the free
  /// game the opponents, their levels and styles and the distance) and the faction [faction] the human plays (a start at
  /// sites; null or an unknown one: the scenario's default). The policy comes first: a fixed option has the preset's value
  /// whatever [setup] says. [defaultSetting] is the AI setting of players that have none of their own (the game's current
  /// default; Easy if not given).
  StartPlan resolve(GameSetup setup, {String? faction, AiSetting? defaultSetting}) {
    final setting = defaultSetting ?? const AiSetting(AiDifficulty.easy);
    final enforced = enforce(setup);
    return switch (start) {
      SiteStart() => SitePlan(scenario: this, factionId: faction, setup: enforced, defaultSetting: setting),
      CircleStart() => CirclePlan.free(enforced, defaultSetting: setting),
      PlacedStart() => PlacedPlan(scenario: this, defaultSetting: setting),
    };
  }
}

/// A start, resolved and free of any screen. `ScenarioStart.build` turns it into a game.
sealed class StartPlan {
  const StartPlan({required this.defaultSetting});

  /// The AI setting of the players that have none of their own.
  final AiSetting defaultSetting;
}

/// The start of a scenario with sites: the faction the human plays (null or unknown: the scenario's default) and the
/// choices of the set-up (the level of all computer players, the options).
final class SitePlan extends StartPlan {
  SitePlan({required this.scenario, required super.defaultSetting, required this.factionId, required this.setup})
      : start = scenario.start is SiteStart ? scenario.start as SiteStart : throw ArgumentError('${scenario.id} is not a scenario with sites');

  final Scenario scenario;

  /// The start of [scenario]: a fixed map with cities at sites.
  final SiteStart start;
  final String? factionId;
  final GameSetup setup;
}

/// One player of a circle start: a human or a computer player, with the level and the fixed play style of a computer player.
final class Seat {
  const Seat.human(this.name, {this.id})
      : isAi = false,
        level = null,
        style = null;
  const Seat.ai(this.name, {this.id, this.level, this.style}) : isAi = true;

  final String name;
  final bool isAi;

  /// The id of the player; null: `human_player_N` or `ai_player_N` from the place in the list (N from 1).
  final String? id;

  /// The level of a computer player by name (null, unknown or not built: the game's default setting) and its fixed play style.
  final String? level;
  final String? style;
}

/// The start of the free game and of the games that tools and tests make: [seats] in order, one settler each on a circle of
/// [radius] tiles in a generated world.
final class CirclePlan extends StartPlan {
  const CirclePlan({
    required super.defaultSetting,
    required this.seats,
    required this.radius,
    this.options = const StartOptions(),
    this.currentId,
    this.drawn,
    this.endless = false,
    this.namesLeaders = false,
    this.leaderName,
  });

  /// A human player ("Player") and the opponents of [setup] (`ai_player_1` ...), the human to play first. Without
  /// [aiName] the opponents are called after leaders of history (see [Leaders]; [leaderName] translates them) once the
  /// world seed is known; with it they are [aiName], "[aiName] 2" and so on.
  /// With [drawn] the game is played on that map and the seats start on its places, in order (see `MapCheck`); the distance
  /// of the set-up means nothing there.
  factory CirclePlan.free(GameSetup setup,
          {String humanName = PlayerNames.player,
          String? aiName,
          String Function(Leader)? leaderName,
          required AiSetting defaultSetting,
          DrawnMap? drawn,
          bool endless = false}) =>
      CirclePlan(
        namesLeaders: aiName == null,
        leaderName: leaderName,
        defaultSetting: defaultSetting,
        seats: [
          Seat.human(humanName, id: PlayerIds.human),
          for (var i = 1; i <= setup.opponents; i++)
            Seat.ai(i == 1 ? aiName ?? 'Computer' : '${aiName ?? 'Computer'} $i', id: PlayerIds.ai(i), level: setup.levels[i - 1], style: setup.styleOf(i - 1)),
        ],
        radius: setup.distance.radius,
        options: StartOptions.of(setup),
        currentId: PlayerIds.human,
        drawn: drawn,
        endless: endless,
      );

  /// A game of [count] computer players only, as the tools and the trainer start it.
  factory CirclePlan.aiOnly({
    required int count,
    String namePrefix = 'AI Player',
    StartDistance distance = StartDistance.near,
    int? radius,
    int cityGap = 0,
    required AiSetting defaultSetting,
  }) =>
      CirclePlan(
        defaultSetting: defaultSetting,
        seats: [for (var i = 0; i < count; i++) Seat.ai('$namePrefix ${i + 1}', id: PlayerIds.ai(i + 1))],
        radius: radius ?? distance.radius,
        options: StartOptions(cityGap: cityGap),
        currentId: count > 0 ? PlayerIds.ai(1) : null,
      );

  /// A game of the given [seats] (the screenshot tools, the backend and tests; the hot-seat dialog of old is gone). The first human plays first, else
  /// the first player; an id that is not a player leaves nobody current, as it always did.
  factory CirclePlan.custom(List<Seat> seats, {required AiSetting defaultSetting, int? radius}) {
    String? current;
    final firstHuman = seats.where((s) => !s.isAi).firstOrNull;
    if (firstHuman != null) {
      current = firstHuman.id ?? PlayerIds.human;
    } else if (seats.isNotEmpty) {
      current = seats.first.id ?? PlayerIds.ai(1);
    }
    return CirclePlan(defaultSetting: defaultSetting, seats: seats, radius: radius ?? StartDistance.near.radius, currentId: current);
  }

  final List<Seat> seats;

  /// Whether the names of the computer seats give way to leaders of history (see [Leaders]) when the game is built.
  final bool namesLeaders;

  /// The name shown for a leader (null: the English one).
  final String Function(Leader)? leaderName;

  /// The radius of the circle the start positions lie on (see `StartDistance`).
  final int radius;
  final StartOptions options;

  /// The id of the player whose turn it is first (null: nobody is made current).
  final String? currentId;

  /// The map the player made, or null for a generated world with the seats on a circle.
  final DrawnMap? drawn;

  /// Whether the world goes on beyond [drawn]; without a drawn map it means nothing.
  final bool endless;
}
