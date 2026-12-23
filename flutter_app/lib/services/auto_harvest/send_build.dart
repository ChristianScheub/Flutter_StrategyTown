// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'auto_travel_service.dart';
import '../../utils/amounts.dart';
import '../../l10n/engine_texts.dart';

/// "Send to…" for a builder unit, after the destination was tapped: the
/// player still chooses what the unit builds there (or nothing) before it is
/// sent. A tap on another tile moves the destination.
class SendBuildDraft {
  final String unitId;
  final Position destination;

  /// What to build on arrival, null: just go.
  final BuildingType? build;

  const SendBuildDraft(this.unitId, this.destination, this.build);

  SendBuildDraft to(Position destination, BuildingType? build) => SendBuildDraft(unitId, destination, build);
  SendBuildDraft choose(BuildingType? build) => SendBuildDraft(unitId, destination, build);
}

/// One building a unit could be sent to put up at a destination.
class SendBuildOption {
  final BuildingType type;

  /// Why it cannot be built there now (null: it can). [ActionError.notEnoughResources]
  /// still lets the player choose it: the unit then waits there.
  final ActionError? error;

  /// What it costs the player.
  final Map<ResourceType, int> cost;

  const SendBuildOption(this.type, this.error, this.cost);

  /// Whether it can be chosen.
  bool get enabled => error == null || waits;

  /// Whether the unit would have to wait for resources.
  bool get waits => error == ActionError.notEnoughResources;
}

/// "Send to… and build there": what a builder unit could put up at a
/// destination, worked out with the build rule itself as if the unit stood
/// there with all its actions.
class SendBuild {
  SendBuild._();

  /// The buildings [unit] could be sent to build at [at]: those of its kind,
  /// researched and below the player's limit. Ones the tile does not allow
  /// are in the list with their reason; those that can be built come first.
  static List<SendBuildOption> options(GameState state, Unit unit, Position at) {
    final me = unit.ownerID;
    final there = rested(state, unit, at: at);
    final taken = state.getBuildingAt(at) != null;
    final ok = <SendBuildOption>[];
    final not = <SendBuildOption>[];
    for (final type in BuildRules.unitBuildableTypes) {
      final r = BuildRules.buildWithUnit(there, me, unit.id, type);
      // Taken by a building (the rule asks the tile, this the buildings).
      final e = r.error ?? (taken ? ActionError.occupied : null);
      if (e == ActionError.wrongUnitType || e == ActionError.alreadyBuilt || e == ActionError.notResearched) continue;
      if (e == ActionError.unitNotFound || e == ActionError.notOwner) continue;
      final option = SendBuildOption(type, e, ResearchRules.buildCost(state, me, type));
      (option.enabled ? ok : not).add(option);
    }
    return [...ok, ...not];
  }

  /// [state] with [unit] rested (all its actions) and standing at [at]: the
  /// build rule then says what it could build there at all.
  static GameState rested(GameState state, Unit unit, {Position? at}) => state.copyWith(units: [
        for (final u in state.units)
          if (u.id == unit.id) u.copyWith(position: at ?? u.position, actionsLeft: u.maxActions) else u
      ]);

  /// Whether [unit] builds anything at all (a destination then asks what to
  /// build there).
  static bool isBuilder(GameState state, Unit unit) {
    final ready = rested(state, unit);
    for (final type in BuildRules.unitBuildableTypes) {
      final r = BuildRules.buildWithUnit(ready, unit.ownerID, unit.id, type);
      if (r.error != ActionError.wrongUnitType && r.error != ActionError.unitNotFound) return true;
    }
    return false;
  }

  /// What is chosen when the sheet opens: a unit with a single building of
  /// its own (lumberjack, farmer, miner) builds it when the tile allows it;
  /// an architect, with many to choose from, just goes.
  static BuildingType? preselect(Unit unit, List<SendBuildOption> options) {
    if (unit.type == UnitType.architect) return null;
    final fits = [
      for (final o in options)
        if (o.enabled) o.type
    ];
    return fits.length == 1 ? fits.first : null;
  }

  /// Keeps [chosen] when it can still be chosen in [options], otherwise what
  /// [preselect] gives.
  static BuildingType? keep(Unit unit, BuildingType? chosen, List<SendBuildOption> options) {
    if (chosen == null) return null;
    for (final o in options) {
      if (o.type == chosen && o.enabled) return chosen;
    }
    return preselect(unit, options);
  }

  /// The name of [type] for the player.
  static String nameOf(BuildingType type) => BuildingSpecs.of(type).name;

  /// [name] with "a" or "an" in front.
  static String withArticle(String name) => '${'AEIOU'.contains(name[0]) ? 'an' : 'a'} $name';

  /// What [playerId] still lacks for [type] (empty: nothing).
  static Map<ResourceType, int> missing(GameState state, String playerId, BuildingType type) {
    final cost = ResearchRules.buildCost(state, playerId, type);
    final have = state.getPlayerResources(playerId);
    return {
      for (final e in cost.entries)
        if (e.value > have.getAmount(e.key)) e.key: e.value - have.getAmount(e.key)
    };
  }

  /// [missing] as text, e.g. "20 stone and 5 wood".
  static String missingText(GameState state, String playerId, BuildingType type, {BuildContext? context}) {
    final parts = [for (final e in missing(state, playerId, type).entries) '${shortCost(e.value)} ${e.key.wordIn(context)}'];
    if (parts.isEmpty) return namedText(context, 'common:nothing', 'nothing');
    if (parts.length == 1) return parts.first;
    return '${parts.sublist(0, parts.length - 1).join(', ')}${namedText(context, 'common:and', ' and ')}${parts.last}';
  }

  /// Why a building could not be put up at [at], for a message.
  static String failureText(GameState state, Position at, ActionError? error) {
    if (state.getBuildingAt(at) != null) return 'the tile is taken';
    return switch (error) {
      ActionError.needsCoast => 'it needs the coast',
      ActionError.alreadyBuilt => 'the limit is reached',
      ActionError.notResearched => 'research is needed',
      ActionError.cannotBuildHere => 'not on this kind of tile',
      ActionError.notInCityArea => 'it only stands on your city tiles',
      ActionError.reservedForCity => 'city tiles are for city buildings',
      ActionError.foreignCityArea => "it is another player's city",
      ActionError.foreignTerritory => 'it is land of another player',
      ActionError.notLinked => 'a tower must touch land of your city, tower or fortress',
      ActionError.notOwnTerritory => 'it only goes on land of yours',
      ActionError.cityLimit => 'the city is full (upgrade it)',
      ActionError.cityTooSmall => 'it needs a city of level 5',
      _ => 'not possible',
    };
  }

  /// Why an option cannot be chosen, short, for its tile.
  static String? blockedText(SendBuildOption o) => switch (o.error) {
        null || ActionError.notEnoughResources => null,
        ActionError.needsCoast => 'Needs the coast',
        ActionError.occupied => 'Tile is taken',
        ActionError.cannotBuildHere => 'Not on this tile',
        ActionError.notInCityArea => 'Only in a city',
        ActionError.reservedForCity => 'Not on city tiles',
        ActionError.foreignCityArea => "Another player's city",
        ActionError.foreignTerritory => 'Land of another player',
        ActionError.notLinked => 'Must touch your land',
        ActionError.notOwnTerritory => 'Only on your land',
        ActionError.cityLimit => 'City is full',
        ActionError.cityTooSmall => 'Needs a City (level 5)',
        _ => 'Not possible',
      };

  /// How long [unit] takes to [at], in turns (null: no route found).
  static int? turnsTo(GameState state, Unit unit, Position at, TravelRoutes routes) =>
      AutoTravelService.plannedRoute(state, unit, at, routes)?.turns;
}
