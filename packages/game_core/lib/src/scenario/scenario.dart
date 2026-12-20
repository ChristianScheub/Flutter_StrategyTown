import '../agents/rule_based/ai_difficulty.dart';
import '../agents/rule_based/ai_profile.dart';
import '../models/game/game_setup.dart';
import 'city_count.dart';
import 'faction.dart';

/// How a game starts: the first axis of a scenario. Sealed, so that every place that starts a game must say what it does
/// for each kind (the free game's kind, a circle of settlers on a generated world, comes with PR 4).
sealed class StartKind {
  const StartKind();
}

/// A fixed map with cities and buildings at the sites of its region layer.
final class SiteStart extends StartKind {
  const SiteStart({
    required this.mapId,
    required this.regions,
    required this.defaultFaction,
    required this.cities,
    this.factions,
    this.resourcesPerExtraCity = 0.5,
  });

  /// The terrain map (see `Maps`) and the region layer (see `RegionLayer`) the game is played on.
  final String mapId, regions;

  /// The faction played when the set-up names none, or one that is not there.
  final String defaultFaction;

  /// How many cities beside its capital a faction starts with.
  final CityCount cities;

  /// The factions, in the order the players are made; null: one per region ([Factions.perRegion]).
  final List<Faction>? factions;

  /// The start resources of a faction are the ordinary start times `1 + resourcesPerExtraCity x (cities - 1)`. A first
  /// value, not tuned (moves into the start profile with PR 8).
  final double resourcesPerExtraCity;
}

/// One scenario: an immutable value in its own file. The rest of the game (rules, AI, victory, scoring) is the free
/// game's, whatever the scenario.
final class Scenario {
  const Scenario({required this.id, required this.title, required this.start, this.blurb = '', this.group = ''});

  /// The id in the catalog, in a save (`ScenarioState.id`) and in the remembered set-up.
  final String id;
  final String title;
  final String blurb;

  /// The heading of the menu the scenario is listed under.
  final String group;
  final StartKind start;

  /// The faction played when the set-up names none (or one that is not there).
  String get defaultFaction => switch (start) {
        SiteStart s => s.defaultFaction,
      };

  /// What a start of this scenario does with the choices of [setup] (the faction `setup.nation`, the AI level
  /// `setup.levels[0]`, the options). [defaultProfile] is the AI profile of players that have none of their own (the
  /// game's current default; Easy if not given).
  StartPlan resolve(GameSetup setup, {AiProfile? defaultProfile}) =>
      StartPlan(scenario: this, factionId: setup.nation, setup: setup, defaultProfile: defaultProfile ?? AiDifficulty.easy.profile);
}

/// A start, resolved and free of any screen: the scenario, the faction the human plays (null or unknown: the
/// scenario's default), the options and the default AI profile. `ScenarioStart.build` turns it into a game.
final class StartPlan {
  const StartPlan({required this.scenario, required this.factionId, required this.setup, required this.defaultProfile});

  final Scenario scenario;
  final String? factionId;
  final GameSetup setup;
  final AiProfile defaultProfile;
}
