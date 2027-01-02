import 'dart:math' as math;

// ignore: deprecated_member_use
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:game_core/game_core.dart';

import '../../widgets/building_level_text.dart';
import '../../widgets/upgrade_payback_view.dart';
import '../../widgets/founding_view.dart';

import '../render/resource_look.dart';
import '../render/defense_view.dart';
import 'reach_legend.dart';
import '../render/claim_preview.dart';
import '../render/scene_painter.dart' show PlacementGhost;
import '../../services/wall_chain.dart';
import 'building_info.dart';
import 'game_hud_3d.dart' show ScrollsItself;
import 'gather_panel_3d.dart';
import 'scroll_hint.dart';
import 'second_tap_guard.dart';
import 'selection_bar.dart';
import 'tile_strip_3d.dart';
import 'edge_fade.dart';
import 'fire_stats.dart';
import 'hangar_section.dart';
import 'unit_counter_lines.dart';
import 'stealth_lines.dart';
import 'spy_action.dart';
import 'foreign_card_3d.dart';
import 'owner_line.dart';
import 'building_fall.dart';
import 'hud_nav.dart' show HudBar;
import 'hud_style.dart';
import 'rank_widgets.dart';
import '../theme/ui3d_theme.dart';
import 'model_icon.dart';
import '../../utils/amounts.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';

/// The text for [key]: from the context when there is one, else English from the
/// translation file (the static helpers are also used without a widget, e.g. in tests).
String _tr(BuildContext? context, String key, {int? count, Map<String, Object> args = const {}}) => context != null
    ? context.t(key, count: count, args: args)
    : AppTexts.current.t(key, count: count, variables: {...args});

/// One thing the selection can do, worked out by asking the game's own rule
/// on the current state (the rules return a new state and change nothing),
/// so a button is enabled exactly when the game would accept it.
class PanelAction {
  final String id;
  final String emoji;
  final String label;
  final String? help;
  final Map<ResourceType, int> cost;

  /// Whether it is something that is paid for (build, train, upgrade).
  final bool paid;

  /// Why it cannot be done now (null: it can).
  final String? blocked;

  /// [blocked] in a word or two, for a tile that has no room for the whole of it (a tap then shows the whole).
  final String? blockedShort;

  /// Set when all it lacks is actions: how many it needs, 0 for all of them.
  final int? actionsNeeded;
  final VoidCallback onPressed;

  /// A drawn picture for the button (a model of what is built or trained);
  /// the emoji is used when there is none.
  final Widget? art;

  /// The building it puts on the unit's tile (shown on the map before).
  final BuildingType? builds;

  /// What a tap does while it is [blocked] for a reason the player can solve
  /// at once (a city building away from a city: pick a city tile for it);
  /// null: a blocked action cannot be tapped.
  final VoidCallback? fix;

  const PanelAction({
    this.builds,
    this.help,
    this.fix,
    required this.id,
    required this.emoji,
    required this.label,
    required this.onPressed,
    this.art,
    this.cost = const {},
    this.paid = false,
    this.blocked,
    this.blockedShort,
    this.actionsNeeded,
  });

  bool get enabled => blocked == null;

  /// This action once it is gone from the list: its tile stays, grey, and says [why].
  PanelAction done(String why, String short) => PanelAction(
      id: id, emoji: emoji, label: label, art: art, blocked: why, blockedShort: short, onPressed: onPressed);
}

/// What a selected unit or building can do in the 3D game: a header with
/// portrait, health and actions left, and a row of large buttons (easy to
/// hit with a finger), each with its cost and, when it cannot be done, the
/// reason. Buildings are built from here only; what the classic panel shows of a
/// building besides (markets, research) is one tap away under "Details", what
/// there is to know of a unit behind its question mark.
class ActionPanel3D extends StatefulWidget with ScrollsItself, TakesVerdict, PlacesStrip {
  final GameState gameState;

  /// The game as the player knows it (with fog of war: others out of sight
  /// left out or as last seen); others' things are shown from it.
  final GameState? known;
  final ResolvedSelection selection;

  /// The classic panel of an own building, shown under "Details".
  final Widget details;

  /// Opens "How to play" at a kind of unit: the question mark beside the name under "Info" (null: none).
  final void Function(UnitType type)? onGuide;

  final VoidCallback onFoundCity;
  final VoidCallback onHarvest;
  final void Function(BuildingType type) onBuild;
  final void Function(UnitType type) onTrain;
  final VoidCallback onUpgrade;
  final ValueChanged<String>? onUpgradeUnit;

  /// Upgrades every wall of the row the selected wall belongs to (null: not
  /// offered).
  final VoidCallback? onUpgradeAll;
  final VoidCallback onRepairWall;
  final VoidCallback onLayMine;

  /// A dam (architect) or a sea barrier (minelayer): the player then taps
  /// one of the [waterTargets] on the map; null: not offered.
  final void Function(BuildingType type)? onPickWater;
  final VoidCallback onClose;

  /// Switches the self-repair of the selected building (a tenth of its
  /// health each round while the stores allow); null: not offered.
  final void Function(bool on)? onAutoRepair;

  /// Makes the selected city the capital (the screen asks first); null: no
  /// such button.
  final VoidCallback? onMoveCapital;

  /// Opens the build plan of the selected own city (the architects' queue).
  final VoidCallback? onPlan;

  /// Opens the Cyber panel (the tile of a selected own data centre; null: not offered).
  final VoidCallback? onCyber;

  /// A city building cannot stand where the selected unit is: the player
  /// picks one of the free city tiles for it (null: not offered).
  final void Function(BuildingType type)? onPickSpot;

  /// An architect tears down the own building it stands on (the screen asks
  /// first); null: no such button.
  final VoidCallback? onDemolish;

  /// The level a computer player plays on, for the card of a tile with
  /// someone else's buildings or units (null: not shown).
  final AiDifficulty? Function(String playerId)? aiLevelOf;

  /// Opens diplomacy with a country, from its owner line on a tile card (null: the line cannot be tapped).
  final ValueChanged<String>? onDiplomacy;

  /// Whether the player has explored the tile ([x], [y]): only there is the owner of the land shown, as on the map
  /// (null: everywhere).
  final bool Function(int x, int y)? landSeen;

  /// Set while a build button is pressed or hovered: the building, see-
  /// through on the map where it would stand.
  final ValueNotifier<PlacementGhost?>? preview;

  /// More for a selected unit, under the header (the auto-harvest switch).
  final Widget? extra;

  /// The action tiles stay away until asked for (a blueprint runs).
  final bool quietTiles;

  /// The name in the bar instead of the unit's kind ("Architect 2").
  final String? unitTitle;

  /// Stands over the bar as long as the unit is selected, folded or not (the running blueprint).
  final Widget? card;

  /// [card] while "Info" is open (null: the same).
  final Widget? infoCard;

  /// More under "Info", at its top (the steps of a blueprint where [card] has no room for them).
  final Widget? infoExtra;

  /// How much wider than a usual bar button the [travelButtons] are together.
  final double travelButtonsExtra;

  /// Over everything else of an own unit (it waits at a rally point).
  final Widget? topBanner;

  /// Beside what an own building does (its rally point): it makes the card no taller, so the actions stay in view.
  final Widget? buildingExtra;

  /// The aircraft of the selected base, with their orders; it is handed the way to the tiles (to build more).
  final Widget Function(VoidCallback showTiles)? hangar;

  /// The parts of [extra] for the line of a phone held sideways: [leadExtra] (the wall plan) stands before the tiles,
  /// in view without swiping, [trailExtra] (the switches) after them.
  final Widget? leadExtra, trailExtra;

  /// Where a sent unit is heading and why it waits (null: not under way).
  final Widget? travelStatus;

  /// [travelStatus] asks something of the player (the unit waits): where the height is short it comes first and is read from its
  /// first line, with a sign when more lies below.
  final bool statusWaits;

  /// The buttons of the bar for "Send to…" and "Stop" (none for a unit that cannot be sent).
  final List<Widget> travelButtons;

  /// Shown instead of the hint of where a grey building could be put up (null: the hint).
  final String? buildNote;

  /// Why "Found city" waits, when the panel's own reason would mislead (null: its own).
  final String? foundNote;

  /// How many more "Add all" would gather with the selected unit (0: nobody): a row of its own over the bar where the
  /// screen has the height for it, else a button in the bar.
  final int addAll;
  final VoidCallback? onAddAll;

  const ActionPanel3D({
    super.key,
    required this.gameState,
    this.known,
    required this.selection,
    required this.details,
    this.onGuide,
    required this.onFoundCity,
    required this.onHarvest,
    required this.onBuild,
    required this.onTrain,
    required this.onUpgrade,
    this.onUpgradeUnit,
    this.onUpgradeAll,
    required this.onRepairWall,
    required this.onLayMine,
    this.onPickWater,
    required this.onClose,
    this.onPickSpot,
    this.onMoveCapital,
    this.onPlan,
    this.onCyber,
    this.onAutoRepair,
    this.onDemolish,
    this.aiLevelOf,
    this.onDiplomacy,
    this.landSeen,
    this.preview,
    this.extra,
    this.quietTiles = false,
    this.unitTitle,
    this.card,
    this.infoCard,
    this.infoExtra,
    this.travelButtonsExtra = 0,
    this.topBanner,
    this.buildingExtra,
    this.hangar,
    this.leadExtra,
    this.trailExtra,
    this.travelStatus,
    this.statusWaits = false,
    this.travelButtons = const [],
    this.buildNote,
    this.foundNote,
    this.addAll = 0,
    this.onAddAll,
  });

  /// Whether the screen is driven by fingers (phones and tablets), where
  /// everything is made larger.
  /// The kinds of units that can harvest what lies on [tile] (asked of the
  /// units themselves, the same check the harvest rule makes).
  static List<UnitType> harvesters(Tile tile) {
    final type = tile.resourceType;
    if (type == null || tile.resourceAmount <= 0) return const [];
    return _harvesters.putIfAbsent((type, tile.type), () {
      final found = <UnitType>[];
      for (final u in UnitType.values) {
        try {
          final unit = UnitFactory.createUnit(u, tile.position, ownerID: '');
          if (unit is HarvesterUnit && (unit as HarvesterUnit).canHarvest(type, tile)) found.add(u);
        } catch (_) {
          // A unit that cannot be made out of context harvests nothing here.
        }
      }
      return found;
    });
  }

  static final _harvesters = <(ResourceType, TileType), List<UnitType>>{};

  static const tileEmoji = {TileType.grass: '🌿', TileType.water: '🌊', TileType.mountain: '⛰️', TileType.forest: '🌲'};

  /// The system's text is so large that a tile gives its picture less room.
  static bool largeText(BuildContext context) => MediaQuery.textScalerOf(context).scale(12) > 12 * 1.3 + 0.01;

  static bool touch(BuildContext context) => HudStyle.isTouch(context);

  /// Where the build actions of [actions] could be done, when every one of
  /// them is grey for the tile the unit stands on ("Not on this tile"): a
  /// worker then learns which tile it needs and how to get there. Null
  /// otherwise (something can be built, or nothing is built at all).
  static String? buildHint(List<PanelAction> actions, [BuildContext? context]) {
    final builds = [for (final a in actions) if (a.builds != null) a];
    if (builds.isEmpty) return null;
    // Too few actions left: it can build next round.
    bool short(PanelAction a) => a.actionsNeeded != null;
    final notHere = _why(ActionError.cannotBuildHere, context);
    if (builds.every((a) => short(a) || a.blocked == notHere) && builds.any(short)) {
      final a = builds.firstWhere(short);
      final name = a.builds!.nameIn(context, count: 2);
      return a.actionsNeeded == 0
          ? _tr(context, 'actionCards:buildSoonAll', args: {'name': name})
          : _tr(context, 'actionCards:buildSoon', args: {'name': name, 'needed': a.actionsNeeded!});
    }
    if (builds.any((a) => a.blocked != notHere)) return null;
    final types = {for (final a in builds) a.builds!};
    final need = types.length == 1
        ? switch (types.single) {
            BuildingType.farm => _tr(context, 'actionCards:farmsNeed'),
            BuildingType.lumberCamp => _tr(context, 'actionCards:lumberCampsNeed'),
            BuildingType.mine => _tr(context, 'actionCards:minesNeed'),
            BuildingType.harbour => _tr(context, 'actionCards:harboursNeed'),
            BuildingType.cityCenter => _tr(context, 'actionCards:citiesNeed'),
            BuildingType.barracks => _tr(context, 'actionCards:barracksNeed'),
            final t => _tr(context, 'actionCards:otherNeedGrass', args: {'name': t.nameIn(context, count: 2)}),
          }
        : _tr(context, 'actionCards:buildingsNeed');
    return _tr(context, 'actionCards:buildHint', args: {'need': need});
  }

  /// How many actions [unit] needs to build [type] where it stands, when
  /// that is all it lacks (it has some left, but too few); null otherwise.
  static int? _actionsNeeded(GameState real, String me, Unit unit, BuildingType type) {
    if (unit.actionsLeft >= unit.maxActions) return null;
    // Rested and with plenty of everything: only the tile and the actions
    // decide, and what the building takes off the unit is its action cost.
    final rested = real
        .copyWith(units: [
          for (final u in real.units)
            if (u.id == unit.id) u.resetActions() else u
        ])
        .updatePlayerResources(
            me,
            ResourcesCollection(resources: {
              for (final t in ResourceType.values) t: Resource(type: t, amount: 1000000000),
            }));
    final r = BuildRules.buildWithUnit(rested, me, unit.id, type);
    if (!r.ok) return null;
    final after = GameState.unitById(r.state.units, unit.id);
    return after == null ? 1 : unit.maxActions - after.actionsLeft;
  }

  /// To which city tile [p] belongs, or whose countryside it is (null:
  /// free land).
  static String? zoneLine(GameState state, Position p, [BuildContext? context]) {
    final me = state.currentPlayerId;
    final area = CityArea.of(state);
    final city = area.cityAt(p);
    if (city != null) {
      return city.ownerID == me
          ? _tr(context, 'actionCards:cityTileOwn', args: {'city': area.nameOf(city.id)})
          : _tr(context, 'actionCards:cityTileForeign', args: {'city': area.nameOf(city.id)});
    }
    final home = area.countrysideCityOf(me, p);
    if (home == null) return null;
    final bonus = (CityArea.countrysideBonusFor(home.level) * 100).round();
    return bonus > 0
        ? _tr(context, 'actionCards:countrysideBonus', args: {'city': area.nameOf(home.id), 'bonus': bonus})
        : _tr(context, 'actionCards:countrysideGrows', args: {'city': area.nameOf(home.id)});
  }

  /// Whose land [p] is and what applies to the player there (null: land nobody holds): the tile card of the borders. Only a
  /// display: the rules are in `TerritoryRules` and `BuildRules`.
  static String? landLine(GameState state, Position p, [BuildContext? context]) {
    final me = state.currentPlayerId;
    final owner = Territory.of(state).ownerAt(p);
    if (owner == null) return null;
    if (owner == me) return _tr(context, 'actionCards:landYours');
    // What lets the troops in (or not); the rules of the border are TerritoryRules', the words only follow them.
    final key = TerritoryRules.isClosed(state, me, owner)
        ? 'actionCards:landClosed'
        : switch (state.diplomacy.status(me, owner)) {
            DiplomaticStatus.war => 'actionCards:landWar',
            DiplomaticStatus.alliance => 'actionCards:landAllied',
            _ => 'actionCards:landPassage',
          };
    return _tr(context, key);
  }

  /// The actions for [selection], in the order they are shown.
  static List<PanelAction> actionsFor(GameState state, ResolvedSelection selection, ActionPanel3D cb,
      [BuildContext? context]) {
    final me = state.currentPlayerId;
    final unit = selection.selectedUnit;
    if (unit != null) return unit.ownerID == me ? _unitActions(state, unit, cb, context) : const [];
    final building = selection.selectedBuilding;
    if (building != null && building.ownerID == me) return _buildingActions(state, building, cb, context);
    return const [];
  }

  /// The text of [e].
  static String? _why(ActionError? e, [BuildContext? context]) => switch (e) {
        null => null,
        ActionError.notEnoughResources => _tr(context, 'actionCards:notEnough'),
        ActionError.cannotAct => _tr(context, 'actionCards:noActionsLeft'),
        ActionError.cannotBuildHere => _tr(context, 'actionCards:notOnTile'),
        ActionError.needsCoast => _tr(context, 'actionCards:needsOpenWater'),
        ActionError.alreadyBuilt => _tr(context, 'actionCards:limitReached'),
        ActionError.notResearched => _tr(context, 'actionCards:researchNeeded'),
        ActionError.missionLocked => _tr(context, 'actionCards:notInMission'),
        ActionError.noSpawnTile => _tr(context, 'actionCards:noFreeTile'),
        ActionError.airfieldFull => _tr(context, 'actionCards:airfieldFull'),
        ActionError.nothingToRepair => _tr(context, 'actionCards:undamaged'),
        ActionError.repairedThisRound => _tr(context, 'actionCards:repairedThisRound'),
        ActionError.nothingToHarvest => _tr(context, 'actionCards:nothingHere'),
        ActionError.cannotHarvest => _tr(context, 'actionCards:cannotHarvestThis'),
        ActionError.occupied => _tr(context, 'actionCards:tileTaken'),
        ActionError.embarked => _tr(context, 'actionCards:onBoard'),
        ActionError.actionsSpent => _tr(context, 'actionCards:needsAllActions'),
        ActionError.cargoAboard => _tr(context, 'actionCards:unloadFirst'),
        ActionError.noRunway => _tr(context, 'actionCards:needsRunway'),
        ActionError.maxLevel => _tr(context, 'actionCards:highestLevel'),
        ActionError.storeFull => _tr(context, 'actionCards:storeFull'),
        ActionError.cannotDemolish => _tr(context, 'actionCards:cityCentreStays'),
        ActionError.notInCityArea => _tr(context, 'actionCards:onlyInCity'),
        ActionError.reservedForCity => _tr(context, 'actionCards:notOnCityTiles'),
        ActionError.foreignCityArea => _tr(context, 'actionCards:anotherPlayersCity'),
        ActionError.foreignTerritory => _tr(context, 'actionCards:landOfAnother'),
        ActionError.notLinked => _tr(context, 'actionCards:mustTouchLand'),
        ActionError.notOwnTerritory => _tr(context, 'actionCards:onlyOnYourLand'),
        ActionError.tooCloseToCity => _tr(context, 'actionCards:onCityTiles'),
        ActionError.cityGap => _tr(context, 'actionCards:tooCloseToCity'),
        ActionError.siloLimit => _tr(context, 'actionCards:missileStockFull'),
        ActionError.wonderMissing => _tr(context, 'actionCards:needsManhattan'),
        ActionError.cityLimit => _tr(context, 'actionCards:cityFullUpgrade'),
        ActionError.needsPeople => _tr(context, 'actionCards:needsMorePeople'),
        ActionError.cityTooSmall => _tr(context, 'actionCards:needsCityLevel5'),
        ActionError.capitalTaken => _tr(context, 'actionCards:onlyTheCapital'),
        ActionError.isCapital => _tr(context, 'actionCards:yourCapital'),
        ActionError.capitalClaim => _tr(context, 'actionCards:countdownRunning'),
        ActionError.capitalStands => _tr(context, 'actionCards:capitalStays'),
        ActionError.plague => _tr(context, 'actionCards:noGrowthPlague'),
        ActionError.aircraftAboard => _tr(context, 'actionCards:aircraftAboard'),
        _ => _tr(context, 'actionCards:notPossible'),
      };

  /// [_why] in a word or two, for a tile that has no room for it (null: it always fits).
  static String? _short(ActionError? e, [BuildContext? context]) {
    final key = switch (e) {
      ActionError.cannotAct => 'noActionsLeft',
      ActionError.needsCoast => 'needsOpenWater',
      ActionError.missionLocked => 'notInMission',
      ActionError.nothingToRepair => 'undamaged',
      ActionError.noRunway => 'needsRunway',
      ActionError.cannotDemolish => 'cityCentreStays',
      ActionError.reservedForCity => 'notOnCityTiles',
      ActionError.notLinked => 'mustTouchLand',
      ActionError.notOwnTerritory => 'onlyOnYourLand',
      ActionError.foreignTerritory => 'landOfAnother',
      ActionError.cityGap => 'tooCloseToCity',
      ActionError.siloLimit => 'missileStockFull',
      ActionError.wonderMissing => 'needsManhattan',
      ActionError.cityTooSmall => 'needsCityLevel5',
      ActionError.plague => 'noGrowthPlague',
      ActionError.aircraftAboard => 'aircraftAboard',
      ActionError.airfieldFull => 'airfieldFull',
      _ => null,
    };
    return key == null ? null : _tr(context, 'tileReason:$key');
  }

  /// Why [city] cannot grow, in words with the numbers ("Needs 10 people
  /// (4): build housing").
  static String cityUpgradeText(GameState state, Building city, ActionError error, [BuildContext? context]) {
    if (error != ActionError.needsPeople) return _why(error, context)!;
    final need = CityArea.peopleNeededFor(city.level + 1);
    final have = CityArea.of(state).peopleOf(state, city.id);
    return _tr(context, 'actionCards:needsPeopleCount', args: {'need': need, 'have': have});
  }

  static List<PanelAction> _unitActions(GameState real, Unit unit, ActionPanel3D cb, [BuildContext? context]) {
    final me = real.currentPlayerId;
    final out = <PanelAction>[];
    // The rules stop at "no actions left" before they say what the unit
    // could do at all: ask them with the unit rested, then mark what it
    // cannot do this round.
    final tired = !unit.canAct;
    final state = tired
        ? real.copyWith(units: [
            for (final u in real.units)
              if (u.id == unit.id) u.resetActions() else u
          ])
        : real;
    String? why(ActionError? e) {
      final shown = e == null && tired ? ActionError.cannotAct : e;
      // Half a point only moves: say so instead of "no actions left".
      if (shown == ActionError.cannotAct && !unit.canAct && unit.halfPoint) return _tr(context, 'actionCards:halfActionLeft');
      return _why(shown, context);
    }
    String? short(ActionError? e) {
      final shown = e == null && tired ? ActionError.cannotAct : e;
      if (shown == ActionError.cannotAct && !unit.canAct && unit.halfPoint) return _tr(context, 'tileReason:halfActionLeft');
      return _short(shown, context);
    }
    String? foundWhy(ActionError? e) =>
        (e == ActionError.cityGap ? FoundingView.blockedText(real, cb.known ?? real, unit.position) : null) ?? why(e);
    final next = unit.spec.successor;
    final upgrade = cb.onUpgradeUnit;
    if (next != null && upgrade != null && ResearchRules.canTrain(real, me, next)) {
      final spec = UnitSpecs.of(next);
      final error = UnitUpgradeRules.check(real, me, unit.id);
      final baseKey = switch (spec.domain) {
        UnitDomain.land => 'actionCards:needsBarracksBase',
        UnitDomain.water => 'actionCards:needsHarbourBase',
        UnitDomain.air => 'actionCards:needsAirfieldBase',
      };
      final shortBaseKey = switch (spec.domain) {
        UnitDomain.land => 'tileReason:needsBarracksBase',
        UnitDomain.water => 'tileReason:needsHarbourBase',
        UnitDomain.air => 'tileReason:needsAirfieldBase',
      };
      final delta = spec.upkeep - unit.spec.upkeep;
      final range = unit.combatCapability?.attackRange ?? 0;
      out.add(PanelAction(
        id: 'upgradeUnit',
        emoji: '⬆',
        art: ModelIcon.unit(next, size: 34),
        label: _tr(context, 'actionCards:upgradeUnit', args: {'name': next.nameIn(context)}),
        cost: UnitUpgradeRules.price(unit.type, next),
        paid: true,
        help: [
          _tr(context, 'actionCards:upgradeHelp', args: {
            'upkeep': '${delta >= 0 ? '+' : ''}$delta',
            'from': unit.maxActions,
            'to': spec.actions,
          }),
          if (range > spec.range) _tr(context, 'actionCards:upgradeRange', args: {'from': range, 'to': spec.range}),
        ].join(' · '),
        blocked: error == ActionError.noUpgradeBase ? _tr(context, baseKey)
            : error == ActionError.actionsSpent && tired
                ? _tr(context, 'actionCards:noActionsLeft')
                : _why(error, context),
        blockedShort: error == ActionError.noUpgradeBase ? _tr(context, shortBaseKey)
            : error == ActionError.actionsSpent && tired
                ? _tr(context, 'tileReason:noActionsLeft')
                : _short(error, context),
        onPressed: () => upgrade(unit.id),
      ));
    }
    // (a unit the mission needs takes no worker's order)
    final bound = ObjectiveLibrary.namedTagOf(real, unit.id) != null;
    if (unit is SettlerCapable && !bound) {
      final r = BuildRules.foundCity(state, me, unit.id);
      out.add(PanelAction(
          id: 'city',
          emoji: '🏛️',
          art: const ModelIcon.building(BuildingType.cityCenter, size: 34),
          builds: BuildingType.cityCenter,
          actionsNeeded: r.error == ActionError.actionsSpent ? 0 : null,
          label: _tr(context, 'actionCards:foundCity'),
          blocked: foundWhy(r.error) == null ? null : cb.foundNote ?? foundWhy(r.error),
          blockedShort: cb.foundNote != null
              ? _tr(context, 'tileReason:nextRound')
              : r.error == ActionError.cityGap
                  ? _tr(context, 'tileReason:tooClose')
                  : short(r.error),
          onPressed: cb.onFoundCity));
    }
    final tile = state.map.getTile(unit.position);
    if (!bound && unit is HarvesterUnit && tile.resourceType != null && tile.resourceAmount > 0) {
      final type = tile.resourceType!;
      final r = HarvestRules.harvest(state, me, unit.id);
      // What the harvest brings: the difference in the player's stock.
      final gain =
          r.ok ? r.state.getPlayerResources(me).getAmount(type) - state.getPlayerResources(me).getAmount(type) : 0;
      if (r.ok || r.error != ActionError.cannotHarvest) {
        out.add(PanelAction(
          id: 'harvest',
          emoji: Resource.resourceIcons[type] ?? '🧰',
          art: ResourceIcon(type, size: 30),
          label: r.ok ? _tr(context, 'actionCards:harvestGain', args: {'gain': gain}) : _tr(context, 'actionCards:harvest'),
          blocked: why(r.error),
          blockedShort: short(r.error),
          onPressed: cb.onHarvest,
        ));
      }
    }
    // Dams and sea barriers go on the water beside the unit: first in the row
    // when they can be built, else at its end with the reason.
    final water = bound ? null : _waterBuild(real, unit, cb, context);
    if (water != null && water.enabled) out.add(water);
    // Landmarks only once a city is big enough for one.
    final bigCity = real.buildings.any((b) => b is CityCenter && b.ownerID == me && CityArea.landmarkSlotsFor(b.level) > 0);
    final pick = cb.onPickSpot;
    for (final type in bound ? const <BuildingType>[] : BuildRules.unitBuildableTypes) {
      final r = BuildRules.buildWithUnit(state, me, unit.id, type);
      if (r.error == ActionError.wrongUnitType) continue;
      // At the limit of its kind (libraries, the workshops): shown with the
      // limit, so the player knows why there is no fourth; a landmark that
      // stands already is gone from the list.
      final limit = BuildRules.maxPerPlayer[type];
      if (r.error == ActionError.alreadyBuilt && limit == null) continue;
      if (r.error == ActionError.notResearched) continue;
      if (landmarkTypes.contains(type) && !bigCity) continue;
      final spec = BuildingSpecs.of(type);
      // A city building away from the city tiles: a tap picks a city tile
      // for it (Send to… there and build).
      final away = r.error == ActionError.notInCityArea && pick != null;
      // The rule tells too few actions as "cannot build here": asked again
      // with the unit rested, the real reason is the actions it lacks.
      var blocked = why(r.error);
      int? actionsNeeded = r.error == ActionError.actionsSpent ? 0 : null;
      if (r.error == ActionError.cannotBuildHere && !tired) {
        final need = _actionsNeeded(real, me, unit, type);
        if (need != null) {
          blocked = _tr(context, 'actionCards:needsActions', args: {'actions': need});
          actionsNeeded = need;
        }
      }
      out.add(PanelAction(
        id: 'build:${type.name}',
        emoji: spec.emoji,
        art: ModelIcon.building(type, size: 34),
        builds: type,
        label: type.nameIn(context),
        cost: ResearchRules.buildCost(state, me, type),
        paid: true,
        blocked: away
            ? _tr(context, 'actionCards:onlyInCityPickSpot')
            : r.error == ActionError.alreadyBuilt
                ? (ResearchRules.servedBy(type) != null
                    ? _tr(context, 'actionCards:maxServed', args: {'limit': limit!})
                    : _tr(context, 'actionCards:maxLimit', args: {'limit': limit!}))
                : blocked,
        blockedShort: away
            ? _tr(context, 'tileReason:onlyInCityPickSpot')
            : r.error == ActionError.alreadyBuilt
                ? _tr(context, 'tileReason:maxServed', args: {'limit': limit!})
                : actionsNeeded != null
                    ? null
                    : short(r.error),
        fix: away ? () => pick(type) : null,
        actionsNeeded: away ? null : actionsNeeded,
        onPressed: () => cb.onBuild(type),
      ));
    }
    if (water != null && !water.enabled) out.add(water);
    final demolish = cb.onDemolish;
    final target = demolish == null ? null : BuildRules.buildingToDemolish(state, me, unit.id);
    if (demolish != null && target != null) {
      out.add(PanelAction(
        id: 'demolish',
        emoji: '🧨',
        // The building's model, as on the build buttons, with a small
        // hammer badge: what goes is the picture, the word says what happens.
        art: _DemolishArt(target.type),
        label: _tr(context, 'actionCards:tearDown'),
        blocked: why(BuildRules.demolish(state, me, unit.id).error),
        blockedShort: short(BuildRules.demolish(state, me, unit.id).error),
        onPressed: demolish,
      ));
    }
    final mine = EngineeringRules.layMine(state, me, unit.id);
    if (mine.ok || (mine.error != ActionError.wrongUnitType && mine.error != ActionError.unitNotFound)) {
      out.add(PanelAction(
          id: 'mine', emoji: '💥', label: _tr(context, 'actionCards:laySeaMine'), blocked: why(mine.error), blockedShort: short(mine.error), onPressed: cb.onLayMine));
    }
    return out;
  }

  /// What [unit] builds on the water, if anything: an architect dams, a
  /// minelayer sea barriers, once researched.
  static BuildingType? waterBuildOf(GameState state, Unit unit) {
    final (type, tech) = switch (unit.type) {
      UnitType.architect => (BuildingType.dam, 'hydraulics'),
      UnitType.minelayer => (BuildingType.wall, 'harbour_defences'),
      _ => (null, ''),
    };
    return type != null && state.researchOf(unit.ownerID).completed.contains(tech) ? type : null;
  }

  /// The free water tiles right beside [unit] (up, down, left, right).
  static List<Position> waterTargets(GameState state, Unit unit) => [
        for (final (dx, dy) in const [(0, -1), (0, 1), (-1, 0), (1, 0)])
          if (Position(x: unit.position.x + dx, y: unit.position.y + dy) case final target
              when state.map.getTile(target).type == TileType.water &&
                  !state.buildings.any((b) => b.position == target) &&
                  !state.units.any((u) => u.position == target))
            target,
      ];

  /// The "Dam" or "Sea barrier" button: it asks for a tile on the map.
  static PanelAction? _waterBuild(GameState state, Unit unit, ActionPanel3D cb, [BuildContext? context]) {
    final pick = cb.onPickWater;
    final type = waterBuildOf(state, unit);
    if (pick == null || type == null) return null;
    final me = state.currentPlayerId;
    String? blocked = _tr(context, 'actionCards:noFreeWater');
    String? blockedShort = _tr(context, 'tileReason:noFreeWater');
    // Grey only when none of the tiles takes it (a flood closes single ones).
    for (final target in waterTargets(state, unit)) {
      final error = EngineeringRules.buildOnWater(state, me, unit.id, type, target).error;
      final actions = EngineeringRules.waterActionCost(type);
      blocked = error == ActionError.cannotAct && actions > 1
          ? _tr(context, 'actionCards:needsActions', args: {'actions': actions})
          : _why(error, context);
      // ("Needs 2 actions" has no short form: "No actions" would be wrong with one left.)
      blockedShort = error == ActionError.cannotAct && actions > 1 ? null : _short(error, context);
      if (blocked == null) break;
    }
    return PanelAction(
      id: 'water:${type.name}',
      emoji: BuildingSpecs.of(type).emoji,
      art: ModelIcon.building(type, size: 34),
      label: _tr(context, type == BuildingType.dam ? 'actionCards:dam' : 'actionCards:seaBarrier'),
      cost: ResearchRules.buildCost(state, me, type),
      paid: true,
      blocked: blocked,
      blockedShort: blockedShort,
      onPressed: () => pick(type),
    );
  }

  /// "Needs Mercenaries": the technology that unlocks [type].
  static String _needsTechFor(UnitType type, [BuildContext? context]) {
    final tech = TechTree.standard.technologies.where((t) => t.unlocksUnits.contains(type)).firstOrNull;
    return tech == null
        ? _why(ActionError.notResearched, context)!
        : _tr(context, 'actionCards:needsTech', args: {'tech': tech.nameIn(context)});
  }

  static List<PanelAction> _buildingActions(GameState state, Building b, ActionPanel3D cb, [BuildContext? context]) {
    final me = state.currentPlayerId;
    final out = <PanelAction>[];
    if (b is UnitTrainer) {
      final trainer = b as UnitTrainer;
      // What needs research comes after what can be trained.
      final unresearched = <PanelAction>[];
      for (final type in trainer.trainableUnits) {
        if (!UnitUpgradeRules.offeredIn(state, me, trainer, type)) continue;
        final r = TrainingRules.trainUnit(state, me, b.id, type);
        if (r.error == ActionError.cannotTrain) continue;
        final spec = UnitSpecs.of(type);
        (r.error == ActionError.notResearched ? unresearched : out).add(PanelAction(
          id: 'train:${type.name}',
          emoji: spec.emoji,
          art: ModelIcon.unit(type, size: 34),
          label: type.nameIn(context),
          cost: ResearchRules.trainingCost(state, me, trainer, type),
          paid: true,
          blocked: r.error == ActionError.notResearched ? _needsTechFor(type, context) : _why(r.error, context),
          blockedShort:
              r.error == ActionError.notResearched ? _tr(context, 'tileReason:needsTech') : _short(r.error, context),
          onPressed: () => cb.onTrain(type),
        ));
      }
      out.addAll(unresearched);
    }
    final up = BuildRules.upgradeBuilding(state, me, b.id);
    if (up.error == ActionError.maxLevel) {
      out.add(PanelAction(
        id: 'upgrade',
        emoji: '✅',
        art: const Icon(Icons.verified_rounded, color: HudStyle.gold, size: 28),
        label: BuildingLevelText.maxLevel(b) ?? _tr(context, 'actionCards:maxLevel'),
        blocked: BuildingLevelText.now(b) ?? _tr(context, 'actionCards:highestLevel'),
        blockedShort: _tr(context, 'tileReason:maxLevel'),
        onPressed: cb.onUpgrade,
      ));
    }
    if (up.ok ||
        up.error == ActionError.notEnoughResources ||
        up.error == ActionError.needsPeople ||
        up.error == ActionError.capitalTaken ||
        up.error == ActionError.capitalClaim) {
      final effect = BuildingLevelText.next(b);
      // A farm, lumber camp or mine: when the upgrade pays itself back.
      final payback = UpgradePayback.of(state, me, b);
      final back = payback != null && payback.paysBack ? UpgradePaybackText.tile(payback) : null;
      out.add(PanelAction(
        id: 'upgrade',
        emoji: '⬆️',
        art: const Icon(Icons.keyboard_double_arrow_up_rounded, color: HudStyle.gold, size: 30),
        // Short enough for the tile: the arrows already say "upgrade".
        label: effect != null
            ? _tr(context, 'actionCards:upgradeEffect', args: {'level': b.level + 1, 'effect': effect})
            : back != null
                ? _tr(context, 'actionCards:upgradePayback', args: {'level': b.level + 1, 'back': back})
                : _tr(context, 'actionCards:upgradeLevel', args: {'level': b.level + 1}),
        cost: ResearchRules.upgradeCost(state, me, b),
        paid: true,
        blocked: up.error == null || up.error == ActionError.notEnoughResources
            ? _why(up.error, context)
            : cityUpgradeText(state, b, up.error!, context),
        blockedShort: up.error == ActionError.needsPeople
            ? _tr(context, 'tileReason:needsPeopleCount',
                args: {'need': CityArea.peopleNeededFor(b.level + 1), 'have': CityArea.of(state).peopleOf(state, b.id)})
            : _short(up.error, context),
        onPressed: cb.onUpgrade,
      ));
    }
    // A city: its build plan (the architects' queue and the places chosen).
    final plan = cb.onPlan;
    if (b is CityCenter && plan != null) {
      out.add(PanelAction(
        id: 'plan',
        emoji: '🏗️',
        art: const Icon(Icons.architecture, color: HudStyle.gold, size: 28),
        label: _tr(context, 'actionCards:plan'),
        cost: const {},
        paid: false,
        blocked: null,
        onPressed: plan,
      ));
    }
    // A data centre: the Cyber panel, where the research of the others is hacked (stage 4).
    final cyber = cb.onCyber;
    if (b.type == BuildingType.dataCentre && cyber != null) {
      out.add(PanelAction(
        id: 'cyber',
        emoji: '🖥️',
        art: const Icon(Icons.security, color: HudStyle.gold, size: 28),
        label: _tr(context, 'actionCards:cyber'),
        cost: const {},
        paid: false,
        blocked: null,
        onPressed: cyber,
      ));
    }
    // A city: make it the capital (only the capital reaches level 8).
    final moveCapital = cb.onMoveCapital;
    if (b is CityCenter && moveCapital != null) {
      final e = BuildRules.moveCapitalError(state, me, b.id);
      final since = state.capitalMoved[me];
      out.add(PanelAction(
        id: 'capital',
        emoji: '👑',
        art: const Icon(Icons.workspace_premium_rounded, color: HudStyle.gold, size: 28),
        label: _tr(context, e == ActionError.isCapital ? 'actionCards:capital' : 'actionCards:makeCapital'),
        cost: e == ActionError.isCapital ? const {} : CapitalRules.moveCost(state, me),
        paid: e != ActionError.isCapital,
        blocked: e == ActionError.capitalPause && since != null
            ? _tr(context, 'actionCards:capitalAgain', count: CityArea.moveCapitalPause - (state.turn - since))
            : _why(e, context),
        blockedShort: _short(e, context),
        onPressed: moveCapital,
      ));
    }
    // A wall in a row: all of them up one level at once, each costing what
    // its own level costs.
    final upgradeAll = cb.onUpgradeAll;
    if (b is Wall && upgradeAll != null) {
      final chain = WallChain.of(state, me, b);
      if (chain.walls.length > 1 && chain.upgradable.isNotEmpty) {
        final n = chain.upgradable.length;
        out.add(PanelAction(
          id: 'upgradeAll',
          emoji: '⏫',
          art: const _UpgradeAllArt(),
          label: _tr(context, 'actionCards:upgradeAll', count: n),
          cost: chain.cost,
          paid: true,
          blocked: _why(chain.error, context),
          blockedShort: _short(chain.error, context),
          onPressed: upgradeAll,
        ));
      }
    }
    // Repair (a tenth of the health a round) and self-repair, for every
    // building but a city centre.
    if (BuildRules.repairable(b)) {
      final e = BuildRules.repairError(state, me, b.id);
      final (amount, cost) = BuildRules.repairStep(b);
      if (b.currentHealth < b.maxHealth || b is Wall) {
        out.add(PanelAction(
            id: 'repair',
            emoji: '🔧',
            art: const Icon(Icons.construction_rounded, color: HudStyle.gold, size: 28),
            label: amount > 0
                ? _tr(context, 'actionCards:repairAmount', args: {'amount': shortAmount(amount)})
                : _tr(context, 'actionCards:repair'),
            cost: cost,
            paid: amount > 0,
            blocked: _why(e, context),
            blockedShort: _short(e, context),
            onPressed: cb.onRepairWall));
      }
      final auto = cb.onAutoRepair;
      if (auto != null) {
        final on = state.autoRepair.contains(b.id);
        out.add(PanelAction(
            id: 'autoRepair',
            emoji: '♻️',
            // Drawn as a switch: the tile shows the state, a tap flips it.
            art: _MiniSwitch(on: on),
            label: _tr(context, 'actionCards:selfRepair'),
            onPressed: () => auto(!on)));
      }
    }
    return out;
  }

  @override
  bool get takesVerdict => selection.selectedUnit != null;

  @override
  State<ActionPanel3D> createState() => _ActionPanel3DState();
}

class _ActionPanel3DState extends State<ActionPanel3D> {
  bool _details = false;

  /// Everything about the selection is unfolded above the bar. Until the player says so: not for my own things;
  /// for someone else's, where there is nothing else to do than to look, it is.
  bool? _infoChosen;

  bool get _info {
    final owner = _sel.selectedUnit?.ownerID ?? _sel.selectedBuilding?.ownerID;
    return _infoChosen ?? (owner != null && owner != widget.gameState.currentPlayerId);
  }

  /// The chips and action tiles folded away, so the map is free to see.
  bool _folded = false;

  /// The tiles of a quiet panel were asked for.
  bool _opened = false;

  /// The tiles wait for "Actions": a blueprint runs, or there is no height for them beside the map (set by [build]).
  bool _quiet = false;

  /// A very flat screen with more than one thing on the tile (set by [build]): the tiles start folded, whatever
  /// "Fold" said elsewhere, and opening them leaves that choice alone.
  bool _crowded = false;

  /// The tiles of this selection were not away at the last [build].
  bool _wereOpen = false;

  /// The tiles were open before the chips appeared: until they are folded they keep their size, so that the next tap
  /// hits the same one.
  bool _keepsSize = false;

  /// The tiles are low, for a tile with chips on a very flat screen.
  bool get _flatTiles => _crowded && !_keepsSize;

  /// The aircraft of a base stand in the place of the tiles until those are asked for.
  bool get _tilesAway => _crowded ? !_opened : _folded || ((_quiet || widget.hangar != null) && !_opened);

  /// The height of a row of tiles with the line around it.
  double _tileRowHeight(BuildContext context) =>
      94 + (MediaQuery.textScalerOf(context).scale(12) - 12).clamp(0, 24) * 2 + 16;
  List<PanelAction>? _actions;

  /// The tiles of the selection never move under the finger: one that did something stays, grey, and none gets narrower
  /// or wider. Kept while the same thing is selected where it stood, in the same turn and with the same research.
  final _kept = _KeptTiles();

  @override
  void didUpdateWidget(ActionPanel3D old) {
    super.didUpdateWidget(old);
    if (!identical(old.gameState, widget.gameState) ||
        old.selection.selectedUnitId != widget.selection.selectedUnitId ||
        old.selection.selectedBuildingId != widget.selection.selectedBuildingId) {
      _actions = null;
    }
    if (old.selection.selectedUnitId != widget.selection.selectedUnitId ||
        old.selection.selectedBuildingId != widget.selection.selectedBuildingId) {
      _infoChosen = null;
      _details = false;
      _opened = false;
      _wereOpen = false;
      _keepsSize = false;
      // (also when nothing was selected in between: opened anew, the tiles are in their own order)
      _kept.forget();
    }
  }

  /// The buttons' words come from the language: build them again when it changes.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _actions = null;
  }

  ResolvedSelection get _sel => widget.selection;

  @override
  Widget build(BuildContext context) {
    final unit = _sel.selectedUnit;
    final building = _sel.selectedBuilding;
    if (unit == null && building == null) {
      final tile = _sel.selectedTile;
      final p = _sel.selectedTilePosition;
      final me = widget.gameState.currentPlayerId;
      // Someone else's buildings or units (the map shows them everywhere):
      // whose they are and what.
      final known = widget.known ?? widget.gameState;
      if (p != null &&
          _sel.buildingToBuild == null &&
          (known.buildings.any((b) => b.position == p && b.ownerID != me) ||
              known.units.any((u) => u.position == p && u.ownerID != me))) {
        // (this panel scrolls itself: the cards without a bar as a whole)
        return SingleChildScrollView(
          child: ForeignCard3D(
            state: known,
            tile: p,
            onClose: widget.onClose,
            aiLevelOf: widget.aiLevelOf,
            big: ActionPanel3D.touch(context),
            landOwner: _shownLandOwner(p),
            openDiplomacy: _openDiplomacy,
          ),
        );
      }
      final mineHere = p != null && widget.gameState.units.any((u) => u.position == p && u.ownerID == me);
      // A plain tile gets its own card; placing a building and my units on
      // the tile keep the classic panel, which says those best.
      if (tile != null && _sel.buildingToBuild == null && !mineHere) {
        return SingleChildScrollView(child: _tileCard(tile, ActionPanel3D.touch(context)));
      }
      return SingleChildScrollView(child: _classic());
    }
    final big = ActionPanel3D.touch(context);
    _kept.of((
      unit?.id ?? building!.id,
      unit?.position,
      widget.gameState.turn,
      widget.gameState.currentPlayerId,
      widget.gameState.researchOf(widget.gameState.currentPlayerId).completed.length,
    ), unit?.type ?? building!.type);
    final actions = _actions ??= _kept.merge(ActionPanel3D.actionsFor(widget.gameState, _sel, widget, context), context);
    final hint = unit == null ? null : widget.buildNote ?? ActionPanel3D.buildHint(actions, context);
    final mine = (unit?.ownerID ?? building!.ownerID) == widget.gameState.currentPlayerId;
    final size = MediaQuery.sizeOf(context);
    final extra = unit == null ? null : widget.extra;
    // What can be folded away from the map: the tiles and the standing orders.
    final foldable = actions.isNotEmpty || extra != null;
    // With the card of an attack open only the bar stands under it.
    final cardOpen = HudVerdict.of(context)?.open ?? false;
    final adds = widget.addAll > 0 && widget.onAddAll != null && !cardOpen && mine && unit != null;
    final hintRow = adds && GatherHintRow.fits(context);
    final addInBar = adds && !hintRow ? _addAllLabel(context) : null;
    // Sideways on a phone the tiles stand in the bar's own line: there is no height for a row over it.
    // How many places the bar's buttons take; the tiles stand in its line only if they leave a tile and a half.
    final slots = (mine && unit != null && HudVerdict.of(context)?.chip != null ? 2 : 0) +
        (mine && unit != null ? widget.travelButtons.length + (widget.travelStatus != null ? 1 : 0) : 0) +
        (mine && building != null && widget.buildingExtra != null ? 1 : 0) +
        1 +
        (foldable ? 1 : 0);
    // What is left for the tiles in the line, beside the name (110), the buttons and the close button.
    final chipShown = mine && unit != null && HudVerdict.of(context)?.chip != null;
    final forTiles = (size.width >= 720 ? size.width - 240 : size.width - 16) -
        110 -
        HudStyle.touch -
        24 -
        (slots - (chipShown ? 2 : 0)) * BarButton.widthOf(context) -
        (chipShown ? BarChip.widthOf(context, false) : 0) -
        // ("Blueprint", "Actions" and "Add all" are as wide as their words)
        widget.travelButtonsExtra -
        (addInBar == null ? 0 : BarButton.wholeWidthOf(context, addInBar)) -
        // (only beside "Blueprint": every other selection lays its tiles out as ever)
        (foldable && widget.travelButtonsExtra > 0
            ? BarButton.wholeWidthOf(context, context.t('actionPanel:unfold')) - BarButton.widthOf(context)
            : 0);
    final fits = size.height < 560 && size.width >= 600 && forTiles >= 150;
    // "Blueprint" may push the tiles out of the line: a row of their own only while enough of the map stays.
    var startAway = false;
    if (size.height < 560 && !fits && widget.travelButtonsExtra > 0 && actions.isNotEmpty) {
      final padding = MediaQuery.paddingOf(context);
      final map = size.height -
          (64 + HudBar.topDrop + padding.top) -
          ((HudBar.useRail(context) ? 0 : HudBar.height) + 8 + padding.bottom) -
          64 -
          _tileRowHeight(context);
      startAway = map < 96;
    }
    _quiet = widget.quietTiles || startAway;
    // The chips of the tile, where this panel places them.
    final over = PanelStrip.of(context);
    final strip = over?.chips;
    final crowded = strip != null && actions.isNotEmpty;
    // Open tiles stay open when chips appear for the same selection (training several units in a row); they start
    // folded only when such a tile is selected.
    if (crowded && !_crowded && _wereOpen) _opened = _keepsSize = true;
    _crowded = crowded;
    _wereOpen = actions.isNotEmpty && !_tilesAway;
    final showTiles = actions.isNotEmpty && !_tilesAway && !cardOpen;
    final inline = showTiles && fits;
    // A very flat screen has no height for both: open tiles take the card's place until "Fold". On a flat one the card
    // scrolls with what "Info" says.
    final veryFlat = size.height <= veryFlatHeight;
    final infoScrolls = _info && size.height < 500;
    final card = unit == null || cardOpen || (veryFlat && showTiles && !_info)
        ? null
        : _info
            ? widget.infoCard ?? widget.card
            : widget.card;
    final threat = unit != null && mine ? DefenseView.threatAt(widget.known ?? widget.gameState, unit, unit.position) : 0;
    final breach = building == null ? null : BuildingFall.note(building, mine: mine);
    Widget line(Widget child, {bool tight = false, double vertical = 6}) => Container(
        decoration: HudStyle.box(color: HudStyle.panelSolid),
        padding: tight ? const EdgeInsets.fromLTRB(10, 1, 8, 1) : EdgeInsets.fromLTRB(10, vertical, 8, vertical),
        margin: EdgeInsets.only(bottom: tight ? 2 : 4),
        child: child);
    Widget warning(IconData icon, Color color, String text, {Key? key}) => line(Row(key: key, children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 12.5))),
        ]));
    // A waiting unit's question on a low screen: first, and read from the top.
    final asks = widget.statusWaits && widget.travelStatus != null && mine && unit != null && size.height < 560;
    // Upright, its title and types come first; on a flat screen it is one row at the end.
    final hangarAbove = !cardOpen && !_info && widget.hangar != null && _tilesAway && size.height >= 500;
    final above = cardOpen ? const <Widget>[] : <Widget>[
      if (asks) widget.travelStatus!,
      if (_info) line(_infoPanel(unit, building, big, mine, threat, breach)),
      if (unit != null && widget.topBanner != null) widget.topBanner!,
      // How far it reaches, with the patterns of the map: not behind "Info".
      // (an airfield's own, beside its hangar, where the sheet is tall enough for both)
      if (!_info && mine && (widget.hangar == null || (building != null && size.height >= 700)) && _reachesOf(unit, building).isNotEmpty)
        line(ReachLines(_reachesOf(unit, building), color: HudStyle.text)),
      // Standing in reach of an enemy tower: what its shot does tonight.
      if (!_info && threat > 0)
        warning(Icons.castle_rounded, Ui3dTheme.towerFire, context.t('actionPanel:towerReach', args: {'hit': threat}),
            key: const ValueKey('towerThreat')),
      if (!_info && breach != null && CombatRules.inBreach(building!))
        line(Text(breach, key: const ValueKey('breachNote'), style: const TextStyle(color: HudStyle.bad, fontSize: 12.5))),
      // What a spy is sent to do, and why an aircraft cannot fly: not behind "Info".
      if (!_info && mine && unit != null && unit.type == UnitType.spy) line(SpyAction(state: widget.gameState, spy: unit)),
      if (!_info && mine && unit != null && unit.spec.runway && NavalRules.runwayMissing(widget.gameState, unit))
        warning(Icons.flight_rounded, HudStyle.gold, context.t('actionPanel:needsAirfield')),
      if (!asks && mine && unit != null && widget.travelStatus != null) widget.travelStatus!,
      if (extra != null && !(_crowded ? !_opened : _folded) && !inline) line(extra),
      // (last: it stays in view where the lines over it scroll)
      if (!_info && widget.hangar != null && _tilesAway)
        line(widget.hangar!(() => setState(() {
              _folded = false;
              _opened = true;
              _infoChosen = false;
            }))),
    ];
    final rows = <Widget>[
      if (infoScrolls && card != null) card,
      ...above,
      if (showTiles && !inline)
        if (_flatTiles)
          line(_underClaim(actions, _tiles(actions, hint, big, flat: true)), tight: true)
        else
          line(
              Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _claimLine(actions),
                _tiles(actions, hint, big),
              ]),
              // Large text: less frame around the row, so that the sheet leaves the map its room.
              vertical: ActionPanel3D.largeText(context) ? 4 : 6),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (over?.hint != null && !cardOpen) ...[over!.hint!, const SizedBox(height: 4)],
        // The chips of the tile stand where the open tiles would.
        if (strip != null && !showTiles && !cardOpen) ...[strip, const SizedBox(height: 4)],
        // Everything over the bar scrolls where the height is short (the tiles, at its end, stay in view until
        // "Info" is opened); the bar keeps its place.
        if (rows.isNotEmpty)
          Flexible(
            child: _info || asks || hangarAbove
                // "Info" (and a question, and a hangar) reads from the top and says when there is more below.
                ? ScrollHint(
                    key: ValueKey(_info ? 'over-info' : (asks ? 'over-asks' : 'over-hangar')),
                    holdsBottom: _info, // (a question and a hangar have no tiles below them: their top stays)
                    child: Column(
                        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: rows))
                : SingleChildScrollView(
                    key: const ValueKey('over'),
                    reverse: true,
                    child: Column(
                        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
                  ),
          ),
        if (card != null && !infoScrolls) card,
        if (inline && !_flatTiles) _claimLine(actions),
        if (hintRow) GatherHintRow(count: widget.addAll, onAddAll: widget.onAddAll!),
        _bar(unit, building, mine,
            foldable: foldable,
            slots: slots,
            addAll: addInBar,
            middle: !inline
                ? null
                : _flatTiles
                    ? _underClaim(actions, _inlineTiles(actions, hint, flat: true))
                    : _inlineTiles(actions, hint)),
      ],
    );
  }

  Widget _inlineTiles(List<PanelAction> actions, String? hint, {bool flat = false}) => _tiles(actions, hint, false,
      flat: flat, lead: _tilesAway ? null : widget.leadExtra, trail: _tilesAway ? null : widget.trailExtra);

  /// [row] with what a tower or a fortress would do floating over it while its button is pressed: no line is kept for
  /// it, and no button moves.
  Widget _underClaim(List<PanelAction> actions, Widget row) {
    final preview = widget.preview;
    if (preview == null || !actions.any((a) => ClaimPreview.claims(a.builds))) return row;
    return Stack(children: [
      row,
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        child: IgnorePointer(
          child: ValueListenableBuilder<PlacementGhost?>(
            valueListenable: preview,
            builder: (context, ghost, _) => ghost?.claim == null
                ? const SizedBox.shrink()
                : Container(
                    color: HudStyle.panelSolid,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text(ghost!.claim!.line,
                        key: const ValueKey('claimLine'), style: const TextStyle(color: HudStyle.gold, fontSize: 12.5)),
                  ),
          ),
        ),
      ),
    ]);
  }

  /// What a tower or a fortress would do to the land, while its button is pressed or hovered. The line keeps its
  /// place, so that the buttons do not move under the finger.
  Widget _claimLine(List<PanelAction> actions) {
    final preview = widget.preview;
    if (preview == null || !actions.any((a) => ClaimPreview.claims(a.builds))) return const SizedBox.shrink();
    return SizedBox(
      height: 18,
      child: ValueListenableBuilder<PlacementGhost?>(
        valueListenable: preview,
        builder: (context, ghost, _) => ghost?.claim == null
            ? const SizedBox.shrink()
            : Text(ghost!.claim!.line,
                key: const ValueKey('claimLine'), style: const TextStyle(color: HudStyle.gold, fontSize: 12.5)),
      ),
    );
  }

  /// The row of what the selection can build, train or do; it fades out at the right edge, with a chevron, when there
  /// is more to swipe to.
  Widget _tiles(List<PanelAction> actions, String? hint, bool big, {bool flat = false, Widget? lead, Widget? trail}) =>
      SizedBox(
        key: const ValueKey('actionTiles'),
        // (with switches or a button after them in the same line the tiles stay narrow: a long reason is then short)
        // (larger text needs a taller tile: the name takes two lines; on a very flat screen the model gives way)
        height: _kept.height(actions.fold<double>(
            flat
                ? _ActionTile.flatHeight(context)
                : (big ? 100 : 94) + (MediaQuery.textScalerOf(context).scale(12) - 12).clamp(0, 24) * 2,
            // Name and reason whole, with the tile's padding and a small model.
            (height, a) => math.max(
                height,
                _kept.layout(context, a, big, flat: flat, narrow: trail != null).textHeight +
                    (flat ? 6 + 14 : 13 + 20)))),
        child: EdgeFadeRow(
          // (another kind of selection starts at its first tile; the next unit of the same kind stays at the place)
          key: ValueKey(_kept.kind),
          builder: (controller) => ListView.separated(
            controller: controller,
            scrollDirection: Axis.horizontal,
            itemCount: (lead == null ? 0 : 1) + actions.length + (hint == null ? 0 : 1) + (trail == null ? 0 : 1),
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, at) {
              if (lead != null && at == 0) {
                return SizedBox(width: 210, child: Center(child: SingleChildScrollView(child: lead)));
              }
              final i = at - (lead == null ? 0 : 1);
              if (hint != null && i == actions.length) return _BuildHint(hint);
              if (i >= actions.length) {
                // As wide as what stands there, so that none of it is pushed out of view by empty room.
                return ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 210),
                    child: Align(widthFactor: 1, child: SingleChildScrollView(child: trail)));
              }
              return _ActionTile(
                  key: ValueKey(actions[i].id),
                  action: actions[i],
                  stock: widget.gameState.getPlayerResources(widget.gameState.currentPlayerId),
                  big: big,
                  flat: flat,
                  layout: _kept.layout(context, actions[i], big, flat: flat, narrow: trail != null),
                  ghost: _ghostFor(actions[i]),
                  preview: widget.preview);
            },
            padding: const EdgeInsets.only(right: 24),
          ),
        ),
      );

  List<TowerReach> _reachesOf(Unit? unit, Building? building) => building != null
      ? DefenseView.reachesOf(widget.gameState, building)
      : unit == null
          ? const []
          : DefenseView.reachesOfUnit(widget.gameState, unit);

  /// A city goes by its name.
  String _nameOf(Unit? unit, Building? building) =>
      (unit == null ? null : widget.unitTitle ?? unit.type.nameIn(context)) ??
      (building is CityCenter ? CityArea.of(widget.gameState).nameOf(building.id) : building!.type.nameIn(context));

  /// "Add all" over its number, for a button of the bar.
  String _addAllLabel(BuildContext context) =>
      context.t('gather:addAll', args: {'count': widget.addAll}).replaceFirst(' (', '\n(');

  Widget _bar(Unit? unit, Building? building, bool mine,
      {required bool foldable, required int slots, String? addAll, Widget? middle}) {
    final hp = unit?.currentHealth ?? building!.currentHealth;
    final maxHp = unit?.maxHealth ?? building!.maxHealth;
    final owner = mine ? HudStyle.own : HudStyle.bad;
    final verdict = mine && unit != null ? HudVerdict.of(context) : null;
    final chip = verdict?.chip;
    final rank = unit != null && VeteranRules.canRank(unit) ? VeteranRules.rankOf(unit) : UnitRank.recruit;
    return SelectionBar(
      portrait: SizedBox.square(
        dimension: 38,
        child: unit != null
            ? ModelIcon.unit(unit.type, owner: owner, size: 38)
            : ModelIcon.building(building!.type, ownerId: building.ownerID, owner: owner, size: 38),
      ),
      name: _nameOf(unit, building),
      under: Wrap(crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 2, children: [
        SizedBox(
            width: 40,
            child: BreachBar(hp: hp, max: maxHp, height: 6, falls: building != null && BuildingFall.applies(building))),
        const SizedBox(width: 5),
        Text(shortAmount(hp), style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
        if (building != null) ...[const SizedBox(width: 5), _LevelBadge(level: building.level)],
        if (!mine) ...[
          const SizedBox(width: 5),
          Text(context.t('actionPanel:enemy'), style: const TextStyle(color: HudStyle.bad, fontSize: 12)),
        ],
        if (rank != UnitRank.recruit) ...[const SizedBox(width: 5), RankMark(rank, size: 14)],
        if (mine && unit != null) ...[const SizedBox(width: 6), _ActionPips(left: unit.actionsLeft, half: unit.halfPoint, max: unit.maxActions)],
      ]),
      middle: middle,
      // (a button is 50 wide, the verdict's chip 64 in a narrow line)
      buttonsWidth: (narrow) =>
          (slots - (chip != null ? 2 : 0)) * BarButton.widthOf(context) +
          widget.travelButtonsExtra +
          (addAll == null ? 0 : BarButton.wholeWidthOf(context, addAll)) +
          (foldable
              ? BarButton.wholeWidthOf(context, context.t(_tilesAway ? 'actionPanel:unfold' : 'actionPanel:fold')) -
                  BarButton.widthOf(context)
              : 0) +
          (chip != null ? BarChip.widthOf(context, narrow) : 0),
      buttons: (narrow) => [
        if (chip != null) chip(narrow),
        if (addAll != null)
          BarButton(
            key: const ValueKey('addAll'),
            whole: true,
            icon: Icons.group_add_rounded,
            label: addAll,
            tooltip: context.t('gather:addAll', args: {'count': widget.addAll}),
            onTap: widget.onAddAll,
          ),
        if (mine && unit != null) ...widget.travelButtons,
        if (mine && building != null && widget.buildingExtra != null) widget.buildingExtra!,
        BarButton(
          key: const ValueKey('info'),
          icon: Icons.info_outline,
          label: context.t('actionPanel:info'),
          lit: _info && !(verdict?.open ?? false),
          onTap: () => setState(() {
            if (verdict?.open ?? false) verdict!.close();
            _infoChosen = !_info || (verdict?.open ?? false);
            if (!_info) _details = false;
          }),
        ),
        if (foldable)
          BarButton(
            key: const ValueKey('panelFold'),
            whole: true,
            icon: _tilesAway ? Icons.expand_less_rounded : Icons.expand_more_rounded,
            label: context.t(_tilesAway ? 'actionPanel:unfold' : 'actionPanel:fold'),
            tooltip: context.t(_tilesAway ? 'actionPanel:showActions' : 'actionPanel:hideActions'),
            onTap: () => setState(() {
              // (the button does what its word says, also after a "Fold" on another selection)
              if (_crowded) {
                _opened = !_opened;
                _keepsSize = false;
                if (_opened) _infoChosen = false;
              } else if (_tilesAway) {
                _folded = false;
                _opened = true;
              } else if (_quiet || widget.hangar != null) {
                // (a hangar puts the tiles away by itself: folding here says nothing about other selections)
                _opened = false;
              } else {
                _folded = true;
              }
            }),
          ),
      ],
      onClose: widget.onClose,
    );
  }

  /// Everything the bar does not say.
  Widget _infoPanel(Unit? unit, Building? building, bool big, bool mine, int threat, String? breach) => Column(
        key: const ValueKey('infoPanel'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(unit, building, big),
          if (widget.infoExtra != null && unit != null) ...[const SizedBox(height: 8), widget.infoExtra!],
          // What my building does (and brings each round).
          if (building != null && mine) ...[
            const SizedBox(height: 8),
            BuildingInfo(state: widget.gameState, building: building),
          ],
          if (threat > 0) ...[
            const SizedBox(height: 6),
            Row(key: const ValueKey('towerThreat'), children: [
              const Icon(Icons.castle_rounded, size: 16, color: Ui3dTheme.towerFire),
              const SizedBox(width: 6),
              Expanded(
                child: Text(context.t('actionPanel:towerReach', args: {'hit': threat}),
                    style: const TextStyle(color: Ui3dTheme.towerFire, fontSize: 12.5)),
              ),
            ]),
          ],
          // (a unit has its question mark instead, see [_header])
          if (mine && building != null) ...[
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const ValueKey('details'),
                onPressed: () => setState(() => _details = !_details),
                style: TextButton.styleFrom(minimumSize: const Size(64, HudStyle.touch)),
                child: Text(context.t(_details ? 'actionPanel:less' : 'actionPanel:details')),
              ),
            ),
            if (_details) _classic(),
          ],
        ],
      );

  Widget _classic() => Container(
        clipBehavior: Clip.antiAlias,
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(HudStyle.radius),
          border: Border.all(color: HudStyle.rim),
        ),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(HudStyle.radius)),
        child: Theme(data: _classicTheme(context), child: widget.details),
      );

  /// The classic panel inside the dark HUD: larger, rounder buttons.
  ThemeData _classicTheme(BuildContext context) {
    final base = Theme.of(context);
    final big = ActionPanel3D.touch(context);
    return base.copyWith(
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: Size(0, big ? 48 : 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          backgroundColor: const Color(0xFF2A3546),
          foregroundColor: HudStyle.text,
          disabledBackgroundColor: const Color(0x22FFFFFF),
          disabledForegroundColor: HudStyle.muted,
          side: const BorderSide(color: HudStyle.rim),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: TextStyle(fontSize: big ? 14 : 13, fontWeight: FontWeight.w600),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
      ),
    );
  }

  /// The other player whose land [p] is, as the player knows the game (null: nobody's or mine).
  String? _foreignOwner(Position p) {
    final owner = Territory.of(widget.known ?? widget.gameState).ownerAt(p);
    return owner == widget.gameState.currentPlayerId ? null : owner;
  }

  /// [_foreignOwner], but only where the map shows whose land it is: on explored tiles.
  String? _shownLandOwner(Position p) => (widget.landSeen?.call(p.x, p.y) ?? true) ? _foreignOwner(p) : null;

  VoidCallback? _openDiplomacy(String id) {
    final open = widget.onDiplomacy;
    return open != null && OwnerLine.listed(widget.gameState, id) ? () => open(id) : null;
  }

  Widget _tileCard(Tile tile, bool big) {
    final type = tile.resourceType;
    final amount = tile.resourceAmount;
    final full = type == null ? 1 : ResourceLook.fullAmount(type, tile.type);
    final share = type == null ? 0.0 : (amount / full).clamp(0.0, 1.0);
    final who = ActionPanel3D.harvesters(tile);
    final portrait = big ? 52.0 : 46.0;
    // On another player's land nobody builds: the card does not say that one can.
    final foreign = _foreignOwner(tile.position) != null;
    final owner = _shownLandOwner(tile.position);
    final hint = type != null && amount > 0
        ? who.isEmpty
            ? context.t('actionPanel:nobodyHarvests')
            : context.t('actionPanel:bringToHarvest', args: {
                'units': who.map((u) => u.nameIn(context)).join(context.t('common:or'))})
        : (type == ResourceType.stone || type == ResourceType.iron) && tile.canBuildMine()
            ? foreign ? null : context.t('actionPanel:allTaken', args: {'resource': type!.wordIn(context)})
            : type == ResourceType.food && tile.type != TileType.water && tile.canBuildFarm()
                ? foreign ? null : context.t('actionPanel:fieldHarvested')
                : tile.type == TileType.forest
                    ? tile.canBuildOn && !foreign
                        ? context.t('actionPanel:noWoodBuild')
                        : context.t('actionPanel:noWood')
                    : tile.canBuildOn
                        ? foreign ? null : context.t('actionPanel:freeLand')
                        : tile.type == TileType.water
                            ? context.t('actionPanel:boatsSail')
                            : context.t('actionPanel:nothingToHarvest');
    // What the card says of the tile, under its name.
    final notes = <Widget>[
      if (hint != null) ...[
        const SizedBox(height: 4),
        Text(hint, style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
      ],
      if (ActionPanel3D.zoneLine(widget.gameState, tile.position, context) case final zone?) ...[
        const SizedBox(height: 2),
        Text(zone, key: const ValueKey('zoneLine'), style: const TextStyle(color: HudStyle.gold, fontSize: 12.5)),
      ],
      if (ActionPanel3D.landLine(widget.known ?? widget.gameState, tile.position, context) case final land?) ...[
        const SizedBox(height: 2),
        Text(land, key: const ValueKey('landLine'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
      ],
    ];
    final title = type != null && amount > 0
        ? '${_tileName(context, tile.type)} · ${type.wordIn(context)}'
        : tile.type == TileType.forest
            ? context.t('actionPanel:forestWithoutWood')
            : _tileName(context, tile.type);
    final titleStyle = TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: big ? 17 : 15.5);
    final left = type != null && amount > 0 ? context.t('actionPanel:amountLeft', args: {'amount': amount}) : null;
    const leftStyle = TextStyle(color: HudStyle.muted, fontSize: 12.5);
    final heading = <Widget>[
      // Beside the owner line the name of the tile is never cut.
      Text(title, maxLines: owner == null ? 1 : null, overflow: owner == null ? TextOverflow.ellipsis : null, style: titleStyle),
      if (left != null) ...[
        const SizedBox(height: 5),
        Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: 110,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: share,
                minHeight: 7,
                backgroundColor: const Color(0x22FFFFFF),
                color: HudStyle.gold,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(left, style: leftStyle),
        ]),
      ],
    ];
    final picture = Container(
      width: portrait,
      height: portrait,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0x22FFFFFF),
        border: Border.all(color: HudStyle.rim, width: 2),
      ),
      child: type != null && amount > 0
          ? ResourceIcon(type, size: portrait * 0.6)
          : Icon(_terrainIcon(tile.type), color: const Color(0xFFB9C7A8), size: portrait * 0.52),
    );
    final close = IconButton(
      tooltip: HudStyle.withKey(context, context.t('common:close'), 'Esc'),
      icon: const Icon(Icons.close, color: HudStyle.text),
      style: IconButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
      onPressed: widget.onClose,
    );
    // The picture, the name of the tile and the close button; [line] stands between the last two when there is room.
    Widget head({Widget? line}) => Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          picture,
          const SizedBox(width: 12),
          if (line == null)
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [...heading, if (owner == null) ...notes]),
            )
          else ...[
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: heading),
            const SizedBox(width: 12),
            Expanded(child: line),
            const SizedBox(width: 8),
          ],
          close,
        ]);
    Widget body() {
      if (owner == null) return head();
      final state = widget.known ?? widget.gameState;
      final line =
          OwnerLine(state: state, owner: owner, aiLevel: widget.aiLevelOf?.call(owner), onOpen: _openDiplomacy(owner), big: big);
      return LayoutBuilder(builder: (context, box) {
        // On a low screen the line stands beside the name, where it fits there: the card must leave the map its room.
        double width(String text, TextStyle style) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          final w = painter.width;
          painter.dispose();
          return w;
        }

        final headingWidth = math.max(width(title, titleStyle), left == null ? 0.0 : 118 + width(left, leftStyle));
        // Picture, the gaps and the close button take the rest.
        final room = box.maxWidth - portrait - 12 - headingWidth - 12 - 8 - kMinInteractiveDimension;
        final beside = MediaQuery.sizeOf(context).height < _lowScreen &&
            room >= OwnerLine.oneRowWidth(context, state, owner, big: big);
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (beside)
            head(line: line)
          else ...[
            head(),
            const SizedBox(height: 8),
            Padding(padding: const EdgeInsets.only(right: 6), child: line),
          ],
          const SizedBox(height: 2),
          ...notes,
        ]);
      });
    }

    return Container(
      key: const ValueKey('tileCard'),
      decoration: HudStyle.box(color: HudStyle.panelSolid),
      padding: EdgeInsets.fromLTRB(12, 10, 6, big ? 12 : 10),
      child: body(),
    );
  }

  /// Screens lower than this get the owner line beside the name of the tile.
  static const double _lowScreen = 500;

  /// [a]'s building on the selected unit's tile, or null.
  PlacementGhost? _ghostFor(PanelAction a) {
    final type = a.builds;
    final at = _sel.selectedUnit?.position;
    if (widget.preview == null || type == null || at == null) return null;
    // The land the player knows, not the whole game: what hides in the fog is not told by the preview.
    final known = widget.known ?? widget.gameState;
    return PlacementGhost(type, at,
        ok: a.enabled,
        claimOf: a.enabled && ClaimPreview.claims(type) ? () => ClaimPreview.cached(known, type, at, known.currentPlayerId) : null,
        basis: known);
  }

  Widget _header(Unit? unit, Building? building, bool big) {
    final mine = (unit?.ownerID ?? building!.ownerID) == widget.gameState.currentPlayerId;
    final emoji = unit?.emoji ?? building!.emoji;
    // A city goes by its name.
    final name = (unit == null ? null : widget.unitTitle ?? unit.type.nameIn(context)) ??
        (building is CityCenter ? CityArea.of(widget.gameState).nameOf(building.id) : building!.type.nameIn(context));
    final hp = unit?.currentHealth ?? building!.currentHealth;
    final maxHp = unit?.maxHealth ?? building!.maxHealth;
    final ring = mine ? HudStyle.own : HudStyle.bad;
    final fire = building == null ? null : TowerFire.of(widget.gameState, building);
    final portrait = big ? 52.0 : 46.0;
    final guide = mine && unit != null ? widget.onGuide : null;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: portrait,
          height: portrait,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(colors: [Color(0xFF324055), Color(0xFF1A2230)]),
            border: Border.all(color: ring, width: 2.2),
          ),
          child: unit != null
              ? ModelIcon.unit(unit.type, owner: mine ? HudStyle.own : HudStyle.bad, size: portrait * 0.82)
              : building != null
                  ? ModelIcon.building(building.type, ownerId: building.ownerID, owner: mine ? HudStyle.own : HudStyle.bad, size: portrait * 0.82)
                  : Text(emoji, style: TextStyle(fontSize: portrait * 0.48)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _withGuide(guide, unit?.type, Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                Flexible(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: big ? 16 : 15),
                  ),
                ),
                if (!mine) ...[
                  const SizedBox(width: 6),
                  Text(context.t('actionPanel:enemy'), style: const TextStyle(color: HudStyle.bad, fontSize: 12)),
                ],
                // (room for the question mark, see [_withGuide])
                if (guide != null) const SizedBox(width: 32),
              ]),
              const SizedBox(height: 4),
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 4, children: [
                SizedBox(width: big ? 110 : 96, child: BreachBar(hp: hp, max: maxHp, height: 7, falls: building != null && BuildingFall.applies(building))),
                Text('${shortAmount(hp)}/${shortAmount(maxHp)}', style: const TextStyle(color: HudStyle.muted, fontSize: 11.5)),
                if (building != null) _LevelBadge(level: building.level),
                if (unit != null && mine) ...[
                  _ActionPips(left: unit.actionsLeft, half: unit.halfPoint, max: unit.maxActions),
                  if (unit.canMove && !unit.spec.expendable && !AirBases.isBased(unit))
                    Text(context.t('actionPanel:moves',
                        count: MovementRules.reachBudget(widget.gameState, unit),
                        args: {'own': unit.moveHalves * MovementRules.strideOf(widget.gameState, unit)})),
                ],
              ]),
              if (mine && unit != null)
                if (_aboardLine(unit) case final line?) Text(line, key: const ValueKey('aboard')),
              if (mine && unit != null && AirBases.isBased(unit)) Text(airBaseLine(context, widget.gameState, unit)),
              if (mine && unit != null && unit.spec.runway)
                Text(NavalRules.runwayMissing(widget.gameState, unit)
                    ? context.t('actionPanel:needsAirfield')
                    : context.t('actionPanel:runwayReady')),
              if (mine && unit?.type == UnitType.transportHelicopter)
                Text(context.t('actionPanel:helicopterLoads')),
              if (mine && unit != null && unit.type == UnitType.spy) SpyAction(state: widget.gameState, spy: unit),
              if (unit != null && unit.isCombatUnit) ...[
                const SizedBox(height: 3),
                FireStats.unit(unit, color: HudStyle.muted, size: 12, moves: false),
                // The role and what the counter table says of it (arsenal concept, 6.4).
                const SizedBox(height: 3),
                UnitCounterLines(spec: unit.spec),
                if (unit.spec.splash > 0)
                  Text(context.t('actionPanel:areaAttack', args: {'range': unit.spec.splash})),
                if (unit.spec.amphibious)
                  Text(context.t('actionPanel:amphibious')),
                // Stealth: the medium and signature, concealed or exposed, the detection (arsenal concept, 6.4, stage 2).
                StealthLines(state: widget.gameState, unit: unit, mine: mine),
              ],
              if (unit != null && VeteranRules.canRank(unit)) ...[
                const SizedBox(height: 4),
                if (mine)
                  ConstrainedBox(constraints: const BoxConstraints(maxWidth: 320), child: XpBar(VeteranRules.xpOf(unit)))
                else if (VeteranRules.rankOf(unit) != UnitRank.recruit)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    RankMark(VeteranRules.rankOf(unit), size: 20),
                    const SizedBox(width: 6),
                    Text(rankLabel(context, VeteranRules.rankOf(unit)),
                        style: TextStyle(color: rankColor(VeteranRules.rankOf(unit)), fontSize: 13, fontWeight: FontWeight.w800)),
                  ]),
              ],
              if (building != null && fire != null) ...[
                const SizedBox(height: 3),
                FireStats.tower(fire, color: HudStyle.muted, size: 12),
              ],
              if (mine && building != null && DefenseView.reachesOf(widget.gameState, building).isNotEmpty)
                ReachLines(DefenseView.reachesOf(widget.gameState, building), color: HudStyle.muted),
              if (mine && building == null && unit != null && DefenseView.reachesOfUnit(widget.gameState, unit).isNotEmpty)
                ReachLines(DefenseView.reachesOfUnit(widget.gameState, unit), color: HudStyle.muted),
              if (BuildingFall.note(building, mine: mine) case final note?) ...[
                const SizedBox(height: 3),
                Text(note,
                    key: const ValueKey('breachNote'),
                    style: TextStyle(color: CombatRules.inBreach(building!) ? HudStyle.bad : HudStyle.muted, fontSize: 12, height: 1.3)),
              ],
            ],
          )),
        ),
      ],
    );
  }

  /// How [unit] steps off the ship or aircraft it is on board of; null: it is on none.
  String? _aboardLine(Unit unit) {
    final state = widget.gameState;
    if (!state.isEmbarked(unit.id)) return null;
    final carrier = state.units.where((u) => state.cargo[u.id]?.contains(unit.id) ?? false).firstOrNull;
    if (carrier == null) return null;
    if (!NavalRules.runwayMissing(state, carrier)) return context.t('actionPanel:aboard');
    // (paratroopers jump: that is an order of the plane)
    return unit.spec.dropRange > 1 ? null : context.t('actionPanel:aboardNoRunway');
  }

  /// The question mark in the corner beside the name. It lies over the lines ([lines]) instead of standing in the first
  /// one: its touch area is higher than the name and would push the lines apart.
  Widget _withGuide(void Function(UnitType type)? guide, UnitType? type, Widget lines) => guide == null || type == null
      ? lines
      : Stack(children: [
          ConstrainedBox(constraints: const BoxConstraints(minWidth: double.infinity, minHeight: kMinInteractiveDimension), child: lines),
          Positioned(
            top: 0,
            right: 0,
            child: IconButton(
              key: const ValueKey('unitGuide'),
              tooltip: context.t('actionPanel:guide', args: {'name': type.nameIn(context)}),
              padding: EdgeInsets.zero,
              alignment: Alignment.topRight,
              style: IconButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
              icon: const Icon(Icons.help_outline_rounded, color: HudStyle.gold),
              onPressed: () => guide(type),
            ),
          ),
        ]);
}

/// Filled dots for the actions left this round.
class _ActionPips extends StatelessWidget {
  final int left, max;

  /// Half a point beside the whole ones: a half-filled dot.
  final bool half;

  const _ActionPips({required this.left, required this.half, required this.max});

  @override
  Widget build(BuildContext context) => Tooltip(
        message: context.t('actionPanel:actionsLeft', args: {'left': half ? '${left == 0 ? '' : left}½' : left, 'max': max}),
        child: Wrap(runSpacing: 2, children: [
          for (var i = 0; i < max.clamp(0, 8); i++)
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: 3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < left ? HudStyle.gold : null,
                gradient: half && i == left
                    ? const LinearGradient(colors: [HudStyle.gold, HudStyle.gold, Colors.transparent, Colors.transparent], stops: [0, 0.5, 0.5, 1])
                    : null,
                border: Border.all(color: HudStyle.gold.withValues(alpha: 0.7)),
              ),
            ),
        ]),
      );
}

/// A large square button: icon, name, cost; dimmed with the reason when it
/// cannot be done.
class _ActionTile extends StatefulWidget {
  final PanelAction action;
  final bool big;

  /// On a very flat screen: a small model, so that name and price are whole.
  final bool flat;

  static const double _flatArt = 16;

  /// A tile with the small model, its name in two lines and the price (or the reason) below.
  static double flatHeight(BuildContext context) =>
      _flatArt + MediaQuery.textScalerOf(context).scale(12) * 3.5 + 9;

  /// What the player has: a price is red only in the resources that are short.
  final ResourcesCollection stock;

  /// The building to show on the map while pressed or hovered, and where.
  final PlacementGhost? ghost;
  final ValueNotifier<PlacementGhost?>? preview;
  final _TileLayout layout;

  const _ActionTile(
      {super.key,
      required this.action,
      required this.stock,
      required this.big,
      this.flat = false,
      required this.layout,
      this.ghost,
      this.preview});

  @override
  State<_ActionTile> createState() => _ActionTileState();
}

class _ActionTileState extends State<_ActionTile> {
  bool _down = false;

  /// What this tile put on the map (cleared by that, whatever changed since).
  PlacementGhost? _shown;

  void _press(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
    _show(down);
  }

  void _show(bool on) {
    final notifier = widget.preview;
    if (notifier == null) return;
    if (on && widget.ghost != null) {
      _shown = notifier.value = widget.ghost;
    } else if (!on && _shown != null) {
      if (notifier.value == _shown) notifier.value = null;
      _shown = null;
    }
  }

  @override
  void didUpdateWidget(_ActionTile old) {
    super.didUpdateWidget(old);
    // Still pressed or hovered but the building or its place changed:
    // show the new one.
    if (_shown != null && widget.ghost != _shown) {
      _show(false);
      if (widget.ghost != null) _show(true);
    }
  }

  @override
  void dispose() {
    _show(false);
    super.dispose();
  }

  /// The whole reason, held open by a tap on a tile that only has room for its short form.
  final GlobalKey<TooltipState> _whyKey = GlobalKey<TooltipState>();

  void _tellWhy() {
    _whyKey.currentState?.ensureTooltipVisible();
    SemanticsService.sendAnnouncement(View.of(context), widget.action.blocked!, Directionality.of(context));
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.action;
    final big = widget.big;
    final layout = widget.layout;
    final labelStyle = _TileLayout.labelStyle(big);
    // (a reason with no room at all is a mark: a tap shows it)
    final short = layout.marked || layout.reason != null && layout.reason != a.blocked;
    // Large text takes its room from the picture, not from the name or the price.
    final art = big ? 34.0 : 30.0;
    final artHeight =
        ActionPanel3D.largeText(context) ? math.max(24.0, art - (MediaQuery.textScalerOf(context).scale(12) - 12)) : art;
    final tip = HudStyle.hoverTip(context, [a.label, if (a.blocked != null) a.blocked!, if (a.help != null) a.help!].join('\n'));
    return TapTarget(name: a.id, child: MouseRegion(
      onEnter: (_) => _show(true),
      onExit: (_) => _show(false),
      child: _MaybeTooltip(
        // (a tile with the short form always has the whole reason to show, on a touch screen too)
        tooltipKey: short ? _whyKey : null,
        message: short ? a.blocked : tip,
        // Gives a little under the finger.
        child: AnimatedScale(
          scale: _down && (a.enabled || a.fix != null) ? 0.95 : 1,
          duration: const Duration(milliseconds: 90),
          child: Opacity(
            opacity: a.enabled ? 1 : (a.fix != null ? 0.85 : 0.5),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: ValueKey('action:${a.id}'),
                onTapDown: (_) => _press(true),
                onTapUp: (_) => _press(false),
                onTapCancel: () => _press(false),
                onTap: a.enabled
                    ? () {
                        if (big) HapticFeedback.lightImpact();
                        a.onPressed();
                      }
                    : a.fix ?? (short ? _tellWhy : null),
                borderRadius: BorderRadius.circular(12),
                child: Ink(
                  width: layout.width,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF34425A), Color(0xFF222C3B)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: a.enabled ? HudStyle.gold.withValues(alpha: 0.7) : HudStyle.rim),
                  ),
                  padding: widget.flat ? const EdgeInsets.fromLTRB(4, 2, 4, 2) : const EdgeInsets.fromLTRB(4, 6, 4, 5),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // (a reason in two lines takes its room from the picture)
                      Flexible(
                        child: SizedBox(
                          height: widget.flat ? _ActionTile._flatArt : artHeight,
                          child: FittedBox(
                            // A flat tile's small model is scaled into its room, the others only ever shrink.
                            fit: widget.flat ? BoxFit.contain : BoxFit.scaleDown,
                            child: a.art ?? Text(a.emoji, style: widget.flat ? null : TextStyle(fontSize: big ? 26 : 22)),
                          ),
                        ),
                      ),
                      Text(
                        a.label,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: labelStyle,
                      ),
                      if (layout.reason != null)
                        // Never smaller and never cut off: the tile is as wide as that takes.
                        Text(layout.reason!,
                            textAlign: TextAlign.center,
                            semanticsLabel: a.blocked,
                            style: _TileLayout.reasonStyle.copyWith(color: a.fix != null ? HudStyle.gold : HudStyle.bad))
                      else if (layout.marked)
                        Icon(Icons.block, size: 14, color: HudStyle.bad, semanticLabel: a.blocked)
                      else if (a.paid)
                        _Cost(cost: a.cost, stock: widget.stock)
                      else
                        const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ));
  }
}

/// How wide a tile is and what stands on it as its reason: at least 12 sp, at most two lines, never scaled down or
/// cut off.
class _TileLayout {
  const _TileLayout({required this.width, required this.reason, required this.textHeight, this.marked = false});

  /// It cannot be done, and the tile has no room for a word of why.
  final bool marked;

  final double width;

  /// The reason as the tile shows it (null: it shows the price, or nothing).
  final String? reason;

  /// The height of the name and the reason together.
  final double textHeight;

  static const TextStyle reasonStyle = TextStyle(fontSize: 12, height: 1.15);

  static TextStyle labelStyle(bool big) =>
      TextStyle(color: HudStyle.text, fontSize: big ? 12 : 11.5, fontWeight: FontWeight.w600, height: 1.1);

  /// The widest a tile gets for its reason.
  static const double _widest = 140;

  /// The padding and the frame left and right of the text.
  static const double _sides = 10;

  /// With [held] the tile keeps that width (it is on screen): the reason takes what fits into it, in up to three lines
  /// and into [room], the height the row has for name and reason. It only gets wider for a word of its name.
  static _TileLayout of(BuildContext context, PanelAction a, bool big,
      {bool narrow = false, double? held, double room = double.infinity}) {
    final painter = TextPainter(textDirection: Directionality.of(context), textScaler: MediaQuery.textScalerOf(context));
    // (as the tile draws them: its Material sets the body style)
    final base = Theme.of(context).textTheme.bodyMedium ?? DefaultTextStyle.of(context).style;
    // (the phone's "bold text" makes [Text] draw bold)
    final bold = MediaQuery.boldTextOf(context) ? const TextStyle(fontWeight: FontWeight.bold) : null;
    void lay(String text, TextStyle style, {double width = double.infinity, int? maxLines}) => painter
      ..text = TextSpan(text: text, style: base.merge(style).merge(bold))
      ..maxLines = maxLines
      ..layout(maxWidth: width);
    double longestWord(String text, TextStyle style) {
      var longest = 0.0;
      for (final word in text.split(' ')) {
        lay(word, style);
        longest = math.max(longest, painter.width);
      }
      return longest.ceilToDouble();
    }

    // As wide as the longest word of its name: a name wraps between words, never inside one.
    final label = labelStyle(big);
    var width = math.max(big ? 96.0 : 86.0, longestWord(a.label, label) + 12);
    var reason = a.blocked == context.t('actionCards:notEnough') ? null : a.blocked;
    var reasonHeight = 0.0;
    var marked = false;
    if (held != null) {
      width = math.max(held, longestWord(a.label, label) + 12);
      if (reason != null) {
        lay(a.label, label, width: width - _sides, maxLines: 2);
        final left = room - painter.height;
        bool fits(String text) {
          if (longestWord(text, reasonStyle) > width - _sides) return false;
          lay(text, reasonStyle, width: width - _sides, maxLines: 3);
          return !painter.didExceedMaxLines && painter.height <= left;
        }

        reason = [reason, a.blockedShort].nonNulls.where(fits).firstOrNull;
        marked = reason == null;
        if (reason != null) {
          lay(reason, reasonStyle, width: width - _sides);
          reasonHeight = painter.height;
        } else {
          reasonHeight = 14;
        }
      }
    } else if (reason != null) {
      final widest = narrow && a.blockedShort != null ? width : math.max(_widest, width);
      bool twoLines(String text, double at) {
        if (longestWord(text, reasonStyle) > at - _sides) return false;
        lay(text, reasonStyle, width: at - _sides, maxLines: 2);
        return !painter.didExceedMaxLines;
      }

      if (!twoLines(reason, widest)) reason = a.blockedShort ?? reason;
      lay(reason, reasonStyle);
      final oneLine = painter.width.ceilToDouble() + _sides + 1;
      if (oneLine <= widest) {
        width = math.max(width, oneLine);
      } else {
        width = widest;
        while (!twoLines(reason, width)) {
          width += 8;
        }
      }
      lay(reason, reasonStyle, width: width - _sides);
      reasonHeight = painter.height;
    }
    lay(a.label, label, width: width - _sides, maxLines: 2);
    final textHeight = painter.height + reasonHeight;
    painter.dispose();
    return _TileLayout(width: width, reason: reason, textHeight: textHeight.ceilToDouble(), marked: marked);
  }
}

/// The tiles of one selection as they were first laid out, so that a tile stays under the finger that tapped it.
class _KeptTiles {
  Object? _of;
  List<PanelAction> _actions = const [];
  final _widths = <String, double>{};
  Object? _sizes;
  double _height = 0;

  /// The kind of the selection when it was chosen: the row scrolls back to its start for another kind only (an upgraded
  /// unit keeps its place).
  Object? kind;

  /// Lays out anew at the next [of].
  void forget() => _of = null;

  /// Forgets all when [of] is another selection.
  void of(Object selection, Object kindNow) {
    final before = _of;
    if (before == selection) return;
    final same = before is (String, Object?, int, String, int) &&
        selection is (String, Object?, int, String, int) &&
        before.$1 == selection.$1;
    if (!same) kind = kindNow;
    _of = selection;
    _actions = const [];
    _widths.clear();
    _height = 0;
  }

  /// [now] in the order the tiles were shown before: a tile that is gone stays, grey; a new one goes to the end.
  List<PanelAction> merge(List<PanelAction> now, BuildContext context) {
    final left = {for (final a in now) a.id: a};
    return _actions = [
      for (final before in _actions)
        left.remove(before.id) ?? _gone(before, context),
      for (final a in now)
        if (left.containsKey(a.id)) a,
    ];
  }

  static PanelAction _gone(PanelAction a, BuildContext context) => switch (a.id) {
        'repair' => a.done(context.t('actionCards:undamaged'), context.t('tileReason:undamaged')),
        'harvest' => a.done(context.t('actionCards:nothingHere'), context.t('actionCards:nothingHere')),
        'upgrade' || 'upgradeAll' => a.done(context.t('actionCards:highestLevel'), context.t('tileReason:maxLevel')),
        _ => a.done(context.t('actionCards:done'), context.t('tileReason:done')),
      };

  _TileLayout layout(BuildContext context, PanelAction a, bool big, {required bool flat, required bool narrow}) {
    // Another size of tiles (a turned phone, larger text, another language): laid out anew.
    final sizes = (big, flat, narrow, MediaQuery.textScalerOf(context), MediaQuery.boldTextOf(context), context.t('actionCards:done'));
    if (sizes != _sizes) {
      _sizes = sizes;
      _widths.clear();
      _height = 0;
    }
    final layout = _TileLayout.of(context, a, big,
        narrow: narrow,
        held: _widths[a.id],
        // (what the row leaves beside the tile's padding and a small model)
        room: _height == 0 ? double.infinity : _height - (flat ? 6 + 14 : 13 + 20));
    _widths[a.id] = layout.width;
    return layout;
  }

  /// A row of tiles never gets lower while it is on screen.
  double height(double now) => _height = math.max(_height, now);
}

/// Next to grey build buttons: which tile the building needs and that
/// "Send to…" takes the unit there.
class _BuildHint extends StatelessWidget {
  final String text;

  const _BuildHint(this.text);

  @override
  Widget build(BuildContext context) {
    final sendTo = context.t('travelButton:sendTo');
    final i = text.indexOf(sendTo);
    return Container(
      key: const ValueKey('buildHint'),
      width: 200,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.only(left: 4, right: 8),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(text: i < 0 ? text : text.substring(0, i)),
          if (i >= 0) ...[
            TextSpan(text: sendTo, style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w700)),
            TextSpan(text: text.substring(i + sendTo.length)),
          ],
        ]),
        style: const TextStyle(color: HudStyle.muted, fontSize: 12.5, height: 1.35),
      ),
    );
  }
}

/// Several walls going up: the upgrade arrows over a small row of walls.
class _UpgradeAllArt extends StatelessWidget {
  const _UpgradeAllArt();

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 44,
        height: 34,
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          const Positioned(left: 0, bottom: 0, child: ModelIcon.building(BuildingType.wall, size: 22)),
          const Positioned(right: 0, bottom: 0, child: ModelIcon.building(BuildingType.wall, size: 22)),
          const Positioned(bottom: 2, child: ModelIcon.building(BuildingType.wall, size: 22)),
          const Positioned(
              top: -4, child: Icon(Icons.keyboard_double_arrow_up_rounded, color: HudStyle.gold, size: 22)),
        ]),
      );
}

/// [child] with a tooltip, or alone when [message] is null (touch screens). With a [tooltipKey] the tooltip is opened
/// by hand, and then stays until the player taps elsewhere.
class _MaybeTooltip extends StatelessWidget {
  final String? message;
  final GlobalKey<TooltipState>? tooltipKey;
  final Widget child;

  const _MaybeTooltip({required this.message, required this.child, this.tooltipKey});

  @override
  Widget build(BuildContext context) => message == null
      ? child
      : Tooltip(
          key: tooltipKey,
          message: message!,
          triggerMode: tooltipKey == null ? null : TooltipTriggerMode.manual,
          child: child);
}

/// A small "Lv 2" tag next to a building's health.
class _LevelBadge extends StatelessWidget {
  final int level;

  const _LevelBadge({required this.level});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: HudStyle.gold.withValues(alpha: 0.6)),
        ),
        child:
            Text(context.t('actionPanel:level', args: {'level': level}),
                style: const TextStyle(color: HudStyle.gold, fontSize: 11, fontWeight: FontWeight.w700)),
      );
}

class _Cost extends StatelessWidget {
  final Map<ResourceType, int> cost;
  final ResourcesCollection stock;

  const _Cost({required this.cost, required this.stock});

  @override
  Widget build(BuildContext context) {
    final parts = [
      for (final e in cost.entries)
        if (e.value > 0) e
    ];
    if (parts.isEmpty) return Text(context.t('actionPanel:free'), style: const TextStyle(color: HudStyle.good, fontSize: 12));
    TextStyle style(MapEntry<ResourceType, int> e) =>
        TextStyle(color: stock.hasEnough(e.key, e.value) ? const Color(0xFFC9D0DC) : const Color(0xFFF08A80), fontSize: 12);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Text(shortCost(parts[i].value), style: style(parts[i])),
          const SizedBox(width: 1),
          ResourceIcon(parts[i].key, size: 13),
        ],
      ]),
    );
  }
}

String _tileName(BuildContext context, TileType type) => switch (type) {
      TileType.grass => context.t('actionPanel:tile.grass'),
      TileType.water => context.t('actionPanel:tile.water'),
      TileType.mountain => context.t('actionPanel:tile.mountain'),
      TileType.forest => context.t('actionPanel:tile.forest'),
    };

IconData _terrainIcon(TileType type) {
  switch (type) {
    case TileType.water:
      return Icons.water_rounded;
    case TileType.forest:
      return Icons.forest_rounded;
    case TileType.mountain:
      return Icons.terrain_rounded;
    case TileType.grass:
      return Icons.grass_rounded;
  }
}

/// The model of the building to tear down with a hammer badge in its corner.
class _DemolishArt extends StatelessWidget {
  final BuildingType type;

  const _DemolishArt(this.type);

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 40,
        height: 36,
        child: Stack(clipBehavior: Clip.none, children: [
          Center(child: ModelIcon.building(type, size: 34)),
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              key: const ValueKey('demolish-badge'),
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF2A1A1A),
                border: Border.all(color: HudStyle.bad, width: 1.5),
              ),
              child: const Icon(Icons.hardware_rounded, size: 11, color: HudStyle.bad),
            ),
          ),
        ]),
      );
}

/// A small on/off switch as the picture of a toggle tile.
class _MiniSwitch extends StatelessWidget {
  final bool on;

  const _MiniSwitch({required this.on});

  @override
  Widget build(BuildContext context) => Container(
        key: ValueKey(on ? 'switchOn' : 'switchOff'),
        // (as wide and high as its word takes; never smaller than this)
        constraints: const BoxConstraints(minWidth: 46, minHeight: 24),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: on ? HudStyle.good.withValues(alpha: 0.9) : const Color(0x33FFFFFF),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: on ? HudStyle.good : HudStyle.muted),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: on ? MainAxisAlignment.end : MainAxisAlignment.start, children: [
          if (on)
            Padding(
                padding: EdgeInsets.only(right: 4),
                child: Text(context.t('actionPanel:switchOn'), style: TextStyle(color: Color(0xFF0E1A10), fontSize: 12, fontWeight: FontWeight.w800))),
          Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(color: on ? Colors.white : HudStyle.muted, shape: BoxShape.circle)),
          if (!on)
            Padding(
                padding: EdgeInsets.only(left: 4),
                child: Text(context.t('actionPanel:switchOff'), style: TextStyle(color: HudStyle.muted, fontSize: 12, fontWeight: FontWeight.w800))),
        ]),
      );
}
