import 'dart:async';
import 'package:game_scenarios/game_scenarios.dart';
import '../ui3d/render/place_signs.dart';
import '../ui3d/hud/group_quota.dart';
import '../ui3d/hud/foreign_card_3d.dart';
import '../ui3d/hud/air_lift_bar.dart';
import '../ui3d/hud/air_preview_card.dart';
import '../ui3d/hud/hangar_section.dart';
import '../ui3d/hud/waiting_units.dart';
import '../l10n/app_texts.dart';
import '../services/air/air_draft.dart';
import '../services/music/music_director.dart';
import '../services/known_game.dart';
import '../services/game/game_state_notifier.dart' show gameMapControllerProvider;
import '../services/rally/rally_provider.dart';
import '../services/rally/rally_runner.dart';
import '../ui3d/widgets/free_view.dart';
import '../widgets/map_pick_bar.dart';
import '../widgets/rally_ui.dart';
import '../services/settings_service.dart';
import '../ui3d/hud/research_tree_model.dart';
import '../ui3d/hud/mission_panel.dart';
import '../ui3d/hud/battle_moments.dart';
import '../ui3d/hud/battle_view.dart';
import 'store/full_version_window.dart';
import 'start/removed_mission_dialog.dart';
import 'start/campaign_common.dart';
import 'start/campaign_screen.dart';
import 'start/start_flow.dart';
import '../ui3d/render/air_bases_view.dart';
import '../ui3d/render/building_eras.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../ui3d/codex/codex_window.dart';
import '../ui3d/widgets/map_still.dart';
import '../providers/scenario_providers.dart';
import '../widgets/explored_area.dart';
import '../widgets/unified_action_panel.dart';
import '../widgets/map_controller.dart';
import '../widgets/map_description.dart';
import '../ui3d/hud/action_panel_3d.dart';
import '../ui3d/hud/border_prompt.dart';
import '../ui3d/hud/gather_panel_3d.dart';
import '../services/blueprint/blueprint_runner.dart';
import '../ui3d/blueprint/blueprint_card.dart';
import '../ui3d/blueprint/blueprint_dock.dart';
import '../ui3d/blueprint/blueprint_ui.dart';
import '../ui3d/hud/combat_3d.dart' show Clash, CombatPreview;
import '../ui3d/hud/nuclear_launch_dialog.dart';
import '../ui3d/hud/diplomacy_3d.dart';
import '../ui3d/hud/era_gift.dart';
import '../ui3d/hud/rank_widgets.dart';
import '../ui3d/hud/era_help.dart';
import '../ui3d/hud/era_moment.dart';
import '../ui3d/hud/game_hud_3d.dart';
import '../ui3d/hud/game_end_view.dart';
import '../ui3d/hud/hud_style.dart';
import '../ui3d/hud/stats_3d.dart';
import '../ui3d/hud/victory_hint.dart';
import '../ui3d/hud/tech_tree_3d.dart';
import '../services/research_news.dart';
import '../ui3d/hud/selection_bar.dart';
import '../ui3d/hud/troop_panel_3d.dart';
import '../ui3d/hud/air_flights_overlay.dart';
import '../ui3d/hud/round_report.dart';
import '../ui3d/hud/weather_report.dart';
import '../ui3d/render/city_zones.dart';
import '../ui3d/hud/reach_legend.dart';
import '../ui3d/render/defense_view.dart';
import '../ui3d/render/event_marks.dart';
import '../ui3d/render/land_signs.dart';
import '../ui3d/render/territory_view.dart';
import '../ui3d/render/scene_painter.dart' show OwnerColors;
import '../ui3d/troops/gather.dart';
import '../ui3d/troops/troop.dart';
import '../ui3d/render/scene_painter.dart' show PlacementGhost;
import '../services/save_game_service.dart';
import '../services/developer_mode.dart';
import '../services/recording/auto_saver.dart';
import '../services/recording/recording_save.dart';
import '../services/recording/recording_session.dart';
import '../services/auto_harvest/auto_harvest_messages.dart';
import '../services/auto_harvest/auto_harvest_provider.dart';
import '../services/auto_upgrade/auto_upgrade_provider.dart';
import '../ui3d/hud/autopilot_hub.dart';
import '../services/autopilot/settler_provider.dart';
import '../services/autopilot/settler_runner.dart';
import '../widgets/settler_chip.dart';
import '../services/autopilot/hub_provider.dart';
import '../services/autopilot/autopilot_areas.dart';
import '../services/autopilot/research_provider.dart';
import '../services/autopilot/architect_provider.dart';
import '../services/autopilot/training_provider.dart';
import '../services/autopilot/repair_provider.dart';
import '../services/autopilot/rotation_provider.dart';
import '../services/autopilot/combat_provider.dart';
import '../services/autopilot/combat_runner.dart';
import '../ui3d/hud/cyber_panel.dart';
import '../ui3d/hud/plan_panel.dart';
import '../ui3d/hud/mode_chip.dart';
import '../ui3d/hud/part_news.dart';
import '../ui3d/hud/part_stamp.dart';
import '../ui3d/hud/round_digest_sheet.dart';
import '../services/autopilot/round_digest.dart';
import '../services/autopilot/mode_provider.dart';
import '../services/autopilot/hub_settings.dart' show ControlMode;
import '../services/autopilot/architect_sites.dart';
import '../services/auto_harvest/auto_harvest_save.dart';
import '../l10n/engine_labels.dart';
import '../services/auto_harvest/auto_travel_service.dart';
import '../services/auto_harvest/send_build.dart';
import '../services/wall_chain.dart';
import 'start/game_setup_screen.dart';
import '../ui3d/hud/send_build_sheet.dart';
import '../ui3d/hud/tile_strip_3d.dart';
import '../widgets/auto_explore_button.dart';
import '../widgets/auto_harvest_toggle.dart';
import '../widgets/travel_button.dart';
import '../widgets/capital_confirm.dart';
import '../ui3d/hud/capital_panel.dart';
import '../ui3d/hud/give_up.dart';
import '../widgets/demolish_confirm.dart';
import '../widgets/ai_level_label.dart';
import '../services/auto_harvest/auto_harvest_runner.dart';
import '../services/auto_harvest/march_service.dart';
import '../ui3d/army/army_overview.dart';
import '../ui3d/army/army_reminders.dart';
import '../ui3d/army/army_sheet.dart';
import '../ui3d/army/march_cards.dart';
import '../utils/unit_names.dart';
import 'package:game_core/game_core.dart';
import '../ui3d/hud/territory_layer.dart';
import '../ui3d/hud/world_overview.dart';
import '../ui3d/hud/hud_nav.dart';
import '../ui3d/hud/save_load_3d.dart';
import '../widgets/explore_marks.dart';
import '../widgets/founding_go_button.dart';
import '../widgets/founding_view.dart';
import '../ui_scene/map_render_input.dart';
import '../ui_scene/map_renderer.dart';
import '../ui_scene/map_style.dart';
import '../ui_scene/realistic/scene_support.dart' show SceneCrashed;
import '../l10n/engine_texts.dart';
import '../l10n/player_names.dart';
import '../ui3d/hud/allies.dart';
import '../ui3d/hud/arrival_news.dart';
import '../services/computer_players.dart';

part 'game_screen_army.dart';
part 'game_screen_gather.dart';
part 'game_screen_give_up.dart';

/// The name [playerId] is shown by (its id only if it has none).
String playerName(GameState state, String playerId) => playerNameIn(state, playerId);

class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> with WidgetsBindingObserver {
  late final MusicDirector _music = ref.read(musicProvider);

  /// The game shown is a great battle of the campaign: it has its own music.
  static bool _greatBattle(GameState state) {
    final scenario = state.scenario;
    return scenario?.objectives != null && ObjectiveLibrary.of(scenario!.id).battle != null;
  }

  // Create a controller
  final GameMapController _gameMapController = GameMapController();

  /// The end of the game is on the screen: only the map stays below it, the own borders in gold.
  bool _ending = false;

  /// The game that entered was over already (a load): its end is shown without the show.
  bool _loadedFinished = false;

  /// What the player has seen (for the mini map).
  final ExploredArea _explored = ExploredArea();

  /// 3D: the building a pressed or hovered build button would put down.
  final ValueNotifier<PlacementGhost?> _ghost = ValueNotifier(null);

  /// The digest and the hand-back round of the full mode that were shown already.
  RoundDigest? _shownDigest;
  int? _shownBack;

  /// 3D: the blueprint mode and what the map shows of blueprints.
  late final BlueprintUi _blueprint = BlueprintUi(
    runner: () => ref.read(blueprintProvider),
    cityPlan: CityPlanAccess(jobs: _cityJobs, take: _takeCityJob),
  )
    ..onMessage = _say
    // An autosave taken while drawing still holds what "X" threw away: written anew.
    ..onStaleSave = (() => unawaited(_autoSaver.tick(force: true)))
    ..onSwitch = (id) {
      // The selection follows first: the mode ends when another unit is selected.
      final state = ref.read(gameStateProvider);
      final unit = GameState.unitById(state.units, id);
      if (unit == null) return;
      _blueprint.done();
      ref.read(gameControllerProvider).selectUnit(id);
      _lookAtSelected(unit.position);
      _blueprint.open(id, ref.read(gameStateProvider));
    };

  /// The city plan's jobs with a place, for the blueprint mode.
  List<CityJob> _cityJobs() {
    final runner = ref.read(architectAutopilotProvider);
    return [
      for (final e in runner.plans.entries)
        for (final j in e.value)
          if (j.site case final site?) (cityId: e.key, jobId: j.id, type: j.type, site: site),
    ];
  }

  /// Takes a job out of the city plan; the result puts it back.
  VoidCallback _takeCityJob(CityJob job) {
    final runner = ref.read(architectAutopilotProvider);
    final old = runner.jobsOf(job.cityId).where((j) => j.id == job.jobId).firstOrNull;
    if (old?.unitId case final id?) ref.read(autoHarvestProvider).dropOrder(id);
    final at = runner.indexOf(job.cityId, job.jobId);
    runner.remove(job.cityId, job.jobId);
    return () {
      if (old != null) runner.putBack(job.cityId, old, at);
    };
  }

  /// The blueprints (kept for [dispose]).
  BlueprintRunner? _blueprints;

  /// Where the 3D HUD's panels cover the map (the map keeps targets clear).
  final ValueNotifier<List<Rect>> _mapCover = ValueNotifier(const []);
  final BlockedAreas _mapBlocked = BlockedAreas();
  final ValueNotifier<bool> _holdView = ValueNotifier(false);

  /// The game saves itself after every round and when the app goes to the background, with its recording. The player
  /// is told only if that fails, and once for a game.
  late final AutoSaver _autoSaver = AutoSaver(
    read: () => ref.read(gameStateProvider),
    beside: AutoHarvestSave.fingerprint,
    save: (state) async {
      final ok = await SaveGameService.autoSave(state);
      if (!ok && mounted && !_saveFailureTold) {
        _saveFailureTold = true;
        _say(SaveGameService.saveMessage(false, ''));
      }
      return ok;
    },
  );
  Timer? _autoSaveTimer;
  bool _saveFailureTold = false;

  /// After a round: saved once the new round is on the screen.
  void _saveRound() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_autoSaver.tick());
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Kept for [dispose], where `ref` may no longer be used.
  late final StateController<MapJumpTarget?> _mapControllerHolder;

  /// The route of a unit about to be sent ("Send to…" and build), worked
  /// out once per destination.
  final TravelRoutes _draftRoutes = TravelRoutes();

  /// An architect sent to build walks the way of the fewest tiles (its blueprint does), so that is what its draft shows.
  final TravelRoutes _blueprintRoutes = TravelRoutes(plain: true);

  /// 3D: the selected troop, as long as its leading unit stays selected.
  _TroopFocus? _troop;

  /// 3D: the troop attack being looked at before it is given, and the state
  /// it was worked out on.
  TroopAttack? _troopAttack;

  /// 3D: units gathered over several tiles (see [_GatherCommand]), the attack of theirs being looked at with the state it
  /// was worked out on, and the tile a move of theirs asks about.
  _Group? _group;
  TroopAttack? _groupAttack;
  GameState? _groupAttackOn;
  Position? _groupMove;

  /// C5: other troops that join the attack being looked at (by tile and kind).
  final Set<(Position, UnitType)> _joined = {};
  GameState? _troopAttackOn;

  /// 3D: a troop move that asks first (not all can get there, or my other
  /// units stand there).
  _PendingMove? _troopMove;

  /// 3D: the march being prepared (who goes where), before it is given.
  _MarchDraft? _march;

  /// Whether a war question is open (a second tap meanwhile is ignored) and, for the march card, the owners of the last answer of
  /// `AutoTravelService.warOwners` with what it was asked about (the card is built often, the search is not).
  bool _asking = false;
  ({_MarchDraft draft, Object diplomacy, Set<String> owners})? _marchOwners;

  /// 3D: units waiting for the player to tap where they march ("Send to…"
  /// of the army overview, "New target" of a march).
  List<String>? _marchPick;

  /// While "Dam" (or "Sea barrier") waits for its water tile: the unit and
  /// what it builds.
  (String, BuildingType)? _waterPick;

  /// 3D: the march whose panel is set aside while the player plans an attack.
  String? _marchAside;

  /// The single unit selected when its march was set aside (null: a troop).
  String? _marchAsideFor;

  /// 3D: the round report (B3): the game at the end of the player's turn
  /// (compared with the start of the next one), the latest report, earlier
  /// ones (newest first, at most 3) and whether it is open.
  GameState? _reportBase;
  RoundReport? _report;

  /// The flights being shown over the map now, and those of the others' turns that wait for the report to be closed.
  List<AirFlightRecord> _flying = const [], _flightsToShow = const [];
  final List<RoundReport> _earlierReports = [];
  bool _reportOpen = false;

  /// The report closed with its X (by round and player): its chip stays away until it is opened again.
  (int, String)? _reportClosed;

  /// An era reached: the era each player had when last seen (a first sight
  /// or a loaded game is no news), the banner shown for a new one, and
  /// whether the full-screen moment was shown before (the first time only).
  final Map<String, int> _eraKnown = {};
  EraMoment? _eraMoment;

  /// A great battle: the act the player has been shown, the one the open act screen shows, and the flight of the
  /// enemy army (waiting for the player, then on the screen; true: its general fell). A loaded game is no news.
  int? _actSeen;
  final ValueNotifier<BattleView?> _actView = ValueNotifier(null);
  Route<void>? _actRoute;
  Timer? _actTimer;

  /// The next part of a mission waiting to be shown, and its full screen while it is up.
  PartNews? _partDue;
  Timer? _partTimer;
  Route<void>? _partRoute;

  /// The arrivals of a mission whose card was closed or used.
  final Set<String> _toldArrivals = {};

  /// The waiting unit the player asked about (its trigger; null: none).
  String? _askedWaiting;

  /// The waiting unit the last tap on the map was near.
  Position? _nearWaiting;
  bool? _fledDue, _fled;

  /// The place a tapped goal of a great battle points at, marked on the map for a moment.
  Position? _spot;
  Timer? _spotTimer;

  /// How long the map's animations of a move of the player take at most (see [SceneMotion]).
  static const Duration _ownMoveShown = Duration(milliseconds: 1100);

  /// The target the fight verdict is about (the map rings it).
  Position? _focusTarget;

  /// The target whose attack card is open (see [GameHud3D.verdictAt]).
  final ValueNotifier<Position?> _verdictAt = ValueNotifier(null);

  /// A short banner for promotions of the round, and one for research finished in it. Each waits under the player it is
  /// for, so that nobody else is shown it and what comes while it waits is added to it.
  final Map<String, ({String text, Position at})> _promos = {};
  final Map<String, String> _done = {};

  /// The hint about ranks (shown with the first promotion, until "Understood").
  bool _rankTip = false;
  bool _rankTipSeen = true;

  /// The one-time hint where the aircraft are (seen until loaded).
  bool _airTipSeen = true;

  /// Whether "How to win? Open Empire" is still to be shown.
  bool _victoryHint = false;
  bool _eraStampSeen = false;

  /// The first hint of the era chip: shown until "Understood".
  bool _eraCoachOpen = false;

  /// The coming events the player was asked about already (see [_trackEvents]).
  final Set<String> _decisionAsked = {};

  /// 3D: the reach of all own towers is shown (the shield button).
  bool _defenseView = false;

  /// 3D: which of the things that need the player is looked at (-1: none).
  int _needIndex = -1;

  /// With fog of war: the game as the player whose turn it is knows it, and
  /// what that player sees now (worked out once per game state).
  GameState? _knownOf;
  GameState? _knownState;
  Vision? _knownVision;
  final KnownGame _knownGame = KnownGame();

  /// The name signs of the lands the player knows, while the borders and the names are shown (empty: none).
  List<LandSign> _landSigns(GameState gameState) {
    if (!ref.watch(territoryLayerProvider) || !ref.watch(landNamesProvider)) return const [];
    final known = _known(gameState);
    final view = TerritoryView.of(known, gameState.currentPlayerId, seen: _explored.mask, seenStamp: _explored.maskStamp);
    return view == null ? const [] : LandSigns.of(known, gameState.currentPlayerId, view);
  }

  GameState _known(GameState state) {
    if (!state.fogOfWar) return Perception.of(state, state.currentPlayerId); // the game itself, less the units concealed from the player (6.2.2 rule 7)
    if (!identical(_knownOf, state)) {
      _knownState = _knownGame.of(state);
      _knownVision = Vision.of(state, state.currentPlayerId, reveal: true);
      _knownOf = state;
    }
    return _knownState!;
  }

  /// With fog of war: whether the player sees [p] now (null without fog).
  bool Function(Position p)? _inSight(GameState state) {
    if (!state.fogOfWar) return null;
    _known(state);
    return _knownVision!.sees;
  }

  /// An enemy city the player knows of (with fog of war: one it has seen).
  bool _knowsEnemyCity(GameState state) => _known(state)
      .buildings
      .any((b) => b.type == BuildingType.cityCenter && b.ownerID != state.currentPlayerId);

  /// The view goes to the opponents' capital; with fog of war to a city of
  /// theirs the player has seen (a capital first).
  void _jumpToEnemyCity(GameState state) {
    if (!state.fogOfWar) {
      ref.read(gameControllerProvider).jumpToEnemyHeadquarters();
      return;
    }
    final me = state.currentPlayerId;
    final cities = [
      for (final b in _known(state).buildings)
        if (b.type == BuildingType.cityCenter && b.ownerID != me) b,
    ]..sort((a, b) => (state.capitals[a.ownerID] == a.id ? 0 : 1).compareTo(state.capitals[b.ownerID] == b.id ? 0 : 1));
    if (cities.isNotEmpty) _gameMapController.show?.call(cities.first.position);
  }

  /// Shows the player what is being selected at [p] ("next unit", "next need"): see [GameMapController.reveal].
  void _lookAtSelected(Position p) => (_gameMapController.reveal ?? _gameMapController.jumpToPosition)?.call(p);

  /// Which need [_needIndex] showed (it stays found when others go away).
  String? _needKey;

  /// The current player's units when their round began (units not in it are
  /// new), and that round.
  Set<String>? _roundStart;
  (int, String)? _roundKey;

  /// The army overview, worked out once per state, orders and switches.
  ArmyOverview? _overview;
  int? _overviewSig;

  void _update(VoidCallback fn) => setState(fn);

  /// A place below the theme of the 3D interface, so dialogs opened from here
  /// look like it.
  BuildContext? _hudContext;

  BuildContext get _dialogContext {
    final hud = _hudContext;
    return hud != null && hud.mounted ? hud : context;
  }

  /// The map built last and what it was built for.
  Widget? _heldMap;
  Object? _heldFor;

  /// While rounds run on their own: what the held map was made for apart from the round, and the time it stands for
  /// ([mapRedrawInRunsProvider]) while it has not passed.
  Object? _heldView;
  Timer? _heldTimer;

  /// Counts what was changed on this screen itself (see [setState]) or in what the map is made of beside the game.
  int _mapRevision = 0;

  @override
  void setState(VoidCallback fn) {
    _mapRevision++;
    super.setState(fn);
  }

  /// The map. While rounds run on their own ("Run N rounds") it is drawn at most once per round, and at most once in the time
  /// of [mapRedrawInRunsProvider]: the very same widget stays until then, and none of its inputs is worked out in between. What the player does (a selection, a view switched, a jump)
  /// makes it anew; so does the end of the run, a stop, a take-over and the end of the game.
  Widget _mapWhileRounds(GameState gameState, ResolvedSelection selection) {
    final run = ref.watch(modeRunnerProvider).running && !gameState.isGameOver;
    final view = (
      ref.watch(gameGenerationProvider),
      gameState.currentPlayerId,
      gameState.cameraPosition,
      ref.watch(selectionProvider),
      ref.watch(territoryLayerProvider),
      ref.watch(landTintProvider),
      ref.watch(landNamesProvider),
      ref.watch(mapStyleProvider),
      _mapRevision,
      GameHud3D.mapInsetsFor(context, gameState),
    );
    final madeFor = (gameState.turn, view);
    final held = _heldMap;
    final keep = run && held != null && (_heldFor == madeFor || _heldView == view && (_heldTimer?.isActive ?? false));
    final map = keep ? held : _mapOf(_gameMap(gameState, selection), gameState, selection);
    _heldMap = map;
    if (!keep) {
      _heldFor = madeFor;
      _heldView = view;
      _heldTimer?.cancel();
      final stands = ref.read(mapRedrawInRunsProvider);
      // Nothing to do when it has passed: the next change of the round finds the timer over.
      _heldTimer = run && stands > Duration.zero ? Timer(stands, () {}) : null;
    }
    return MapStill(still: run, child: map);
  }

  Position? get _liftChosen {
    final draft = ref.watch(airDraftProvider);
    return draft != null && draft.picking && draft.passengers.isNotEmpty ? draft.liftAt : null;
  }

  /// The map with the flights of aircraft over it. Those of the others' turns wait until the report is closed.
  Widget _mapWithFlights(GameState gameState, ResolvedSelection selection) {
    if (_flightsToShow.isNotEmpty && !_reportUp(gameState) && gameState.isCurrentPlayerHuman) {
      final waiting = _flightsToShow;
      _flightsToShow = const [];
      WidgetsBinding.instance.addPostFrameCallback((_) => _fly(waiting));
    }
    // The colours as on the map: from what the player knows, and once per owner, not in every frame of a flight.
    final colors = {
      for (final owner in {for (final f in _flying) f.owner}) owner: ForeignCard3D.colorOf(_known(gameState), owner),
    };
    return Stack(fit: StackFit.expand, children: [
      _mapWhileRounds(gameState, selection),
      if (_flying.isNotEmpty)
        AirFlightsOverlay(
          key: ObjectKey(_flying),
          flights: _flying,
          me: gameState.currentPlayerId,
          friendly: (owner) => AirBaseView.friendly(gameState, gameState.currentPlayerId, owner),
          colorOf: (owner) => colors[owner]!,
          pointOf: _gameMapController.pointOf,
          onDone: () => setState(() => _flying = const []),
        ),
    ]);
  }

  /// The map in the style the player chose (More > Settings): the classic 3D map
  /// or the realistic one. Both are made from the same description, and
  /// the realistic one shows the classic map if it cannot start.
  Widget _mapOf(MapDescription map, GameState gameState, ResolvedSelection selection) {
    final aiming = ref.watch(airDraftProvider)?.flyers(gameState) != null;
    final input = MapRenderInput(
        map: map,
        ghost: _ghost,
        wallPlan: _blueprint.view,
        planInput: _blueprint.input,
        frame: _blueprint.frame,
        covered: _mapCover,
        blocked: _mapBlocked,
        holdView: _holdView,
        // (while an order of aircraft waits for its target only its reach is drawn, not that of the selection; the
        // defence view stays as the player set it)
        defense: DefenseView.of(_known(gameState), gameState.currentPlayerId,
            selected: aiming ? null : selection.selectedBuilding,
            all: _defenseView,
            unit: aiming ? null : selection.selectedUnit,
            tile: aiming ? null : selection.selectedTilePosition,
            moves: map.validMovePositions),
        cityZones: CityZoneView.of(gameState, gameState.currentPlayerId,
            unit: selection.selectedUnit, building: selection.selectedBuilding, pickFor: _sitePick(gameState)),
        // The borders of the land the player knows: its perceived buildings, where it has been.
        ending: _ending,
        territory: ref.watch(territoryLayerProvider) || _ending
            ? TerritoryView.of(_known(gameState), gameState.currentPlayerId, seen: _explored.mask, seenStamp: _explored.maskStamp)
            : null,
        landTint: ref.watch(landTintProvider),
        landNames: ref.watch(landNamesProvider),
        landSigns: _landSigns(gameState),
        onLandTint: () => ref.read(landTintProvider.notifier).update((on) => !on),
        onLandNames: () => ref.read(landNamesProvider.notifier).update((on) => !on),
        // (a gold ring also round the tile an airlift takes its troops from, once one is chosen)
        focusTarget: _liftChosen ?? (selection.selectedUnit == null ? null : _focusTarget),
        attackTargets: _attackTargets(gameState, selection),
        onTroopTap: (at, type) {
          if (!_rallyTapped(at) && !_gatherTap(at) && !_orderGroup(at)) _selectTroop(at, type);
        },
        concealed: {for (final u in map.units) if (u.spec.stealth != null && !StealthRules.isExposed(gameState, u)) u.id},
        passengers: {for (final list in gameState.cargo.values) ...list},
        controlsInsets: GameHud3D.mapInsetsFor(context, gameState),
        showPosition: false,
        factions: ref.read(factionViewProvider),
        onFallback: (reason) {
          if (!mounted) return;
          // A device the map killed keeps the classic one from now on; the player can switch back.
          if (reason is SceneCrashed) ref.read(mapStyleProvider.notifier).choose(MapStyle.classic);
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(context.t('gameScreen:realisticFallback'))));
        });
    // One key per style, so switching builds the other renderer from scratch
    // (and frees the first).
    final style = ref.watch(mapStyleProvider);
    return mapRendererOf(style).build(input, key: ValueKey(style));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    SaveGameService.exploredToSave = _explored;
    RecordingSave.textToSave = () => RecordingSession.chunks;
    SaveGameService.levelSummary = () {
      final computers = ref.read(computerPlayersProvider);
      final state = ref.read(gameStateProvider);
      final labels = {
        for (final id in state.playerManager.playerIds)
          if (!state.isHumanPlayer(id)) computers.levelOf(state, id).label,
      };
      return labels.isEmpty ? '' : (labels.length == 1 ? labels.first : 'Mixed');
    };
    final autoHarvest = ref.read(autoHarvestProvider);
    AutoHarvestSave.ordersToSave = () => autoHarvest.orders;
    AutoHarvestSave.workersToSave = autoHarvest.workersToJson;
    autoHarvest.seen = _explored.contains;
    autoHarvest.onNotices = (notices) {
      if (!mounted) return;
      if (_intoReport(RoundReport.fromNotices(ref.read(gameStateProvider), notices))) return;
      showAutoHarvestNotices(context, notices);
    };
    final autoUpgrade = ref.read(autoUpgradeProvider);
    ref.read(autopilotHubProvider);
    ref.read(architectAutopilotProvider).onNotices = (notices) {
      if (!mounted) return;
      if (_intoReport(RoundReport.fromNotices(ref.read(gameStateProvider), notices))) return;
      showAutoHarvestNotices(context, notices);
    };
    ref.read(trainingAutopilotProvider).onNotices = (notices) {
      if (!mounted) return;
      if (_intoReport(RoundReport.fromNotices(ref.read(gameStateProvider), notices))) return;
      showAutoHarvestNotices(context, notices);
    };
    ref.read(repairAutopilotProvider).onNotices = (notices) {
      if (!mounted) return;
      if (_intoReport(RoundReport.fromNotices(ref.read(gameStateProvider), notices))) return;
      showAutoHarvestNotices(context, notices);
    };
    ref.read(rotationAutopilotProvider).onNotices = (notices) {
      if (!mounted) return;
      if (_intoReport(RoundReport.fromNotices(ref.read(gameStateProvider), notices))) return;
      showAutoHarvestNotices(context, notices);
    };
    ref.read(settlerAutopilotProvider).onNotices = (notices) {
      if (!mounted) return;
      if (_intoReport(RoundReport.fromNotices(ref.read(gameStateProvider), notices))) return;
      showAutoHarvestNotices(context, notices);
    };
    ref.read(researchAutopilotProvider).onNotices = (notices) {
      if (!mounted) return;
      if (_intoReport(RoundReport.fromNotices(ref.read(gameStateProvider), notices))) return;
      showAutoHarvestNotices(context, notices);
    };
    ref.read(rallyProvider)
      ..onDeparture = _announceRallyDeparture
      ..onNotices = (notices) {
        if (!mounted) return;
        if (_intoReport(RoundReport.fromNotices(ref.read(gameStateProvider), notices))) return;
        showAutoHarvestNotices(context, notices);
      };
    AutoHarvestSave.upgradeToSave = () => autoUpgrade.settings;
    autoUpgrade.onNotices = (notices) {
      if (!mounted) return;
      if (_intoReport(RoundReport.fromNotices(ref.read(gameStateProvider), notices))) return;
      showAutoHarvestNotices(context, notices);
    };
  }
  
  @override
  void initState() {
    super.initState();
    _mapControllerHolder = ref.read(mapJumpTargetProvider.notifier);
    _music.enterGame(this, battle: _greatBattle(ref.read(gameStateProvider)));
    WidgetsBinding.instance.addObserver(this);
    _autoSaveTimer = Timer.periodic(const Duration(minutes: 15), (_) => _autoSaver.tick());
    _blueprint.addListener(_onBlueprint);
    // A row still being drawn belongs to the save.
    final blueprints = ref.read(blueprintProvider);
    _blueprints = blueprints;
    blueprints.beforeSave = _blueprint.beforeSave;
    ref.read(blueprintProvider).onNotices = (notices) {
      if (!mounted) return;
      final entries = RoundReport.fromPlanNotices(ref.read(gameStateProvider),
          [for (final n in notices) (unitId: n.unitId, text: n.text, warning: n.warning)]);
      if (_intoReport(entries)) return;
      showBlueprintNotices(_dialogContext, notices);
    };
    SettingsService.loadCoachSeen('rank').then((seen) => _rankTipSeen = seen);
    SettingsService.loadCoachSeen('air').then((seen) {
      if (mounted) setState(() => _airTipSeen = seen);
    });
    SettingsService.loadCoachSeen('victory').then((seen) {
      if (!seen && mounted) setState(() => _victoryHint = true);
    });
    SettingsService.loadEraCoachSeen().then((seen) {
      if (!seen && mounted) setState(() => _eraCoachOpen = true);
    });
    SettingsService.loadEraStampSeen().then((seen) => _eraStampSeen = _eraStampSeen || seen);
    
    // Schedule a callback after the first frame to provide the controller to the provider
    // and initialize the game
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(mapJumpTargetProvider.notifier).state = _gameMapController;
      
      // Without a running game, ask how the new one should be.
      if (ref.read(gameControllerProvider).getAllPlayerIds().isEmpty) {
        _newGame(cancellable: false);
      } else {
        // The game was started or loaded before this screen was opened, so neither its states nor its generation were
        // heard here: begin its recording (and take over what a loaded game brought) now. The orders and autopilots
        // outlive the screen and begin again for this game, after its blueprints are in place (a loaded save's
        // architects give up their trip for them).
        final state = ref.read(gameStateProvider);
        _endPicks();
        _onNewGame(state);
        _automationOnGameChanged(null, state);
      }
    });
  }

  /// Orders and autopilots on a change of the game ([before] null: a game this screen has not seen before).
  void _automationOnGameChanged(GameState? before, GameState next) {
    autoHarvestOnGameChanged(ref.read(autoHarvestProvider), before, next);
    autoUpgradeOnGameChanged(ref.read(autoUpgradeProvider), before, next);
    autopilotHubOnGameChanged(
        ref.read(autopilotHubProvider),
        before == null ||
            next.turn < before.turn ||
            next.map.seed != before.map.seed ||
            next.playerManager.playerIds.length != before.playerManager.playerIds.length);
    autopilotAreasOnGameChanged(ref, before, next);
  }

  /// What belongs to one game begins again: the picture of what was seen (a loaded game brings what it had seen), the
  /// recording (a loaded game brings the recording it was saved with, an empty one for an old save) and the autosaver.
  /// Called for every game that enters (the game generation went up) and for a game that was there before the screen opened.
  /// Ends every tile choice (another player is at the screen, another game is on it).
  void _endPicks() {
    ref.read(rallyPickProvider.notifier).state = null;
    ref.read(travelPickProvider.notifier).state = null;
    ref.read(buildSitePickProvider.notifier).state = null;
    ref.read(sendBuildDraftProvider.notifier).state = null;
    ref.read(planSitePickProvider.notifier).state = null;
    ref.read(airDraftProvider.notifier).state = null;
    _marchPick = null;
    _waterPick = null;
  }

  void _onNewGame(GameState game) {
    _toldArrivals.clear();
    // (a loaded game says again what still holds, as its arrivals do)
    _missionNotices.clear();
    if (game.scenario?.objectives case final progress? when progress.verdict == null) {
      final view = ObjectiveView(game, progress, game.turn);
      _missionNotices.addAll([for (final n in missionNotices(game.scenario!.id)) if (n.when.holds(view)) n.id]);
    }
    _askedWaiting = null;
    // The report of the game before is gone with it.
    _reportOpen = false;
    _reportClosed = null;
    _report = null;
    _flying = _flightsToShow = const [];
    _earlierReports.clear();
    _promos.clear();
    _done.clear();
    _actSeen = BattleView.of(game)?.act;
    _dropBattleNews();
    _dropPartNews();
    final loadedRecording = RecordingSave.pending;
    RecordingSave.pending = null;
    _autoSaver.reset();
    _saveFailureTold = false;
    if (!DeveloperMode.instance.value) {
      RecordingSession.stop();
    } else if (!game.isGameOver) {
      RecordingSession.start(game, previous: loadedRecording);
    }
    _explored.clear();
    // Another game: there is no give-up of this one to take back.
    ref.read(giveUpUndoProvider.notifier).state = null;
    SaveGameService.enterGame(game);
    final saved = SaveGameService.pendingExplored;
    SaveGameService.pendingExplored = null;
    if (saved != null) _explored.restore(saved);
    _explored.restoreViewed(SaveGameService.pendingViewed);
    SaveGameService.pendingViewed = null;
    // The blueprints of this game replace the ones before, at once (a loaded game's show before its first change), and
    // what was being drawn for the game before is dropped.
    _blueprint.discard();
    ref.read(blueprintProvider).enterGame(ref.read(gameGenerationProvider), AutoHarvestSave.takeBlueprint());
    _seeNow(game);
    _loadedFinished = game.isGameOver;
    // A finished game shows its end at once.
    if (game.isGameOver) _showGameOverSoon();
  }

  /// After this frame: the screen must be there, and a load must have said that it is one.
  void _showGameOverSoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = ref.read(gameStateProvider);
      if (mounted && state.isGameOver) _showGameOver(state);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Remembers what the current player has seen. Another player starts the picture again (a new game does, see [_onNewGame]).
  void _trackExplored(GameState? before, GameState next) {
    if (before != null && next.currentPlayerId != before.currentPlayerId) _explored.clear();
    _seeNow(next);
  }

  void _seeNow(GameState game) {
    _explored.see(game, game.currentPlayerId);
    // Without fog of war the display shows the whole world, not only what was explored.
    _explored.showWorld(game);
  }

  /// Asks for the rivals, the start distance and the zoom, then starts the game.
  Future<void> _newGame({bool cancellable = true}) async {
    // From the menu (a game is running): the same setup screen as on the start screen, saying that the running game ends
    // ("Back" returns to it). Without a game nothing can be gone back to: the screen that must be answered.
    final choice = await GameSetupScreen.ask(_dialogContext, Scenario.free,
        runningRound: cancellable && !ref.read(gameStateProvider).isGameOver ? ref.read(gameStateProvider).turn : null,
        cancellable: cancellable);
    if (choice == null || !mounted) return;
    final setup = choice.setup;
    if (!ref.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: setup, drawn: choice.drawn, endless: choice.endless, leaderName: leaderNameOf)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t(choice.drawn == null ? 'start:scenarioNotStarted' : 'editor:notStarted'))));
      // Without a game there is nothing to go back to: ask again.
      if (!cancellable) return _newGame(cancellable: false);
      return;
    }
    final state = ref.read(gameStateProvider);
    final mine = state.units.where((u) => u.ownerID == state.currentPlayerId).firstOrNull;
    _gameMapController.setZoom?.call(1.0); // the close view, as a game opened from the start screen has it
    if (mine != null) _gameMapController.jumpToPosition?.call(mine.position);
  }
  
  @override
  void dispose() {
    _music.leaveGame(this);
    _verdictAt.dispose();
    _actTimer?.cancel();
    _partTimer?.cancel();
    _spotTimer?.cancel();
    _actView.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _autoSaveTimer?.cancel();
    _autoSaver.close();
    _heldTimer?.cancel();
    // Clean up: the provider only after this frame (it must not change while the tree is torn down),
    // and only if no newer game screen has taken it over.
    final holder = _mapControllerHolder, mine = _gameMapController;
    Future.microtask(() {
      if (holder.mounted && identical(holder.state, mine)) holder.state = null;
    });
    // This screen's `ref` must not be asked any more.
    SaveGameService.levelSummary = null;
    _ghost.dispose();
    if (_blueprints?.beforeSave == _blueprint.beforeSave) _blueprints!.beforeSave = null;
    _blueprint.dispose();
    _mapCover.dispose();
    _holdView.dispose();
    super.dispose();
  }

  /// Loads the last autosave (or Quick Save) in place of the game on the screen; a running one is asked about and kept.
  Future<void> _loadLastAutosave() async {
    // The newest save the game made by itself or the Quick Save.
    final latest = await SaveGameService.latestAutoOrQuickSave();
    if (latest != null) {
      if (!mounted) return;
      final title = context.t('gameScreen:loadAutosaveTitle');
      final (state: gameState, :stayed) =
          await loadInPlace(_dialogContext, latest['key'], () => _keepRunningGame(title));
      // (left for the main menu while the save was read: nothing of it may wait for the next game)
      if (!mounted) return SaveGameService.dropLoaded();
      if (stayed) return;
      if (gameState != null) {
        // Update the game state - use prefixed provider
        ref.read(gameStateProvider.notifier).loadGameState(gameState);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.t('gameScreen:loaded', args: {'name': latest['name']}))),
          );
        }
      } else if (mounted && SaveGameService.lastLoadProblem != LoadProblem.needsFullVersion) {
        if (SaveGameService.lastLoadProblem == LoadProblem.removedMission) {
          await RemovedMissionDialog.showInGame(_dialogContext, ref);
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(SaveGameService.loadMessage(context.t('gameScreen:loadFailed')))),
        );
      }
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('gameScreen:noAutosave'))),
      );
    }
  }

  /// Before a save takes the place of a running game: asks, then keeps that game as an autosave. False: stay with it
  /// (the player said so, or it could not be saved). A finished game is let go without a question.
  Future<bool> _keepRunningGame(String title) async {
    if (ref.read(gameStateProvider).isGameOver) return true;
    if (!await _askToGo(title, context.t('gameScreen:loadAutosaveText'), context.t('gameScreen:load'))) return false;
    if (!mounted) return false;
    // (a round that ran meanwhile may have ended the game: there is nothing left to keep)
    if (ref.read(gameStateProvider).isGameOver) return true;
    final saved = await _autoSaver.tick(force: true);
    if (!saved && mounted) _say(SaveGameService.saveMessage(false, ''));
    return saved && mounted;
  }

  /// The question before the running game is left or replaced: [go] does it, "Stay" (the default) does not.
  Future<bool> _askToGo(String title, String text, String go) async =>
      await showDialog<bool>(
        context: _dialogContext,
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            OutlinedButton(autofocus: true, onPressed: () => Navigator.pop(dialogContext, false), child: Text(dialogContext.t('gameScreen:stay'))),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(go)),
          ],
        ),
      ) ??
      false;

  /// What Back does before it closes things as Esc does: nothing while rounds are running (no way past them), and a
  /// blueprint being drawn is left as by its "X" (Esc would start building).
  bool _backFirst() {
    if (ref.read(turnRunningProvider) || ref.read(modeRunnerProvider).running) return true;
    if (!_blueprint.planning) return false;
    unawaited(leaveBlueprint(_dialogContext, _blueprint));
    return true;
  }

  /// The question or the save of [_leaveToMenu] is under way.
  bool _leaving = false;

  Future<void> _leaveToMenu() async {
    if (_leaving) return;
    _leaving = true;
    try {
      await _askAndLeave();
    } finally {
      _leaving = false;
    }
  }

  /// Back to the start screen. A running game asks first and is then saved (an autosave) so nothing is lost; a
  /// finished one is just left.
  Future<void> _askAndLeave() async {
    // A finished game is left without a question: there is nothing left to play.
    if (ref.read(gameStateProvider).isGameOver) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }
    final leave = await _askToGo(context.t('gameScreen:leaveTitle'), context.t('gameScreen:leaveText'), context.t('gameScreen:mainMenu'));
    if (!leave || !mounted) return;
    await _autoSaver.tick(force: true);
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The app goes to the background (it may be closed there): save now.
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      // A row still being drawn belongs to the save.
      _blueprint.keepRow();
      _autoSaver.tick();
    }
  }

  void _onBlueprint() {
    if (mounted) setState(() {});
  }

  // A message when one of my researches has finished
  void _announceFinishedResearch(GameState before, GameState after) {
    // Research finishes when a round ends. Loading or starting a game also
    // changes the research, but that is not news.
    if (after.turn != before.turn + 1) return;
    // The computer player plays: the digest tells what finished.
    if (ref.read(modeRunnerProvider).quiet) return;
    // The 3D game tells it in the round report.
    if (_report?.turn == after.turn) return;
    final me = after.currentPlayerId;
    final done = after
        .researchOf(me)
        .completed
        .difference(before.researchOf(me).completed);
    for (final id in done) {
      final tech = TechTree.standard.byId(id);
      if (tech == null) continue;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          duration: const Duration(seconds: 6),
          backgroundColor: Colors.green.shade700,
          content: Text(context.t('gameScreen:researchComplete', args: {'name': tech.nameIn(context), 'description': tech.descriptionIn(context)})),
          action: SnackBarAction(
            label: context.t('gameScreen:tree'),
            textColor: Colors.white,
            onPressed: _showResearchDialog,
          ),
        ));
    }
  }

  // The Empire: it opens on "Victory", which is what the hint on the map points to.
  void _showEmpire() {
    _victoryHintSeen();
    Stats3D.show(context);
  }

  /// The hint is shown until the Empire was opened once (or the hint closed).
  void _victoryHintSeen() {
    if (!_victoryHint) return;
    SettingsService.saveCoachSeen('victory');
    setState(() => _victoryHint = false);
  }

  // The diplomacy screen
  void _showDiplomacy() {
    Diplomacy3D.show(context);
  }

  // The research tree screen
  void _showResearchDialog() {
    TechTree3D.show(context);
  }

  // Quick switch to next player
  void _switchToNextPlayer() {
    ref.read(gameControllerProvider).switchToNextPlayer();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.t('gameScreen:nowPlaying', args: {
          'name': playerName(ref.read(gameStateProvider), ref.read(gameStateProvider).currentPlayerId)})),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// The end of the game, shown once; [instant]: without the word and the flight (asked for again, or loaded).
  Future<void> _showGameOver(GameState state, {bool instant = false}) async {
    if (GameEndScreen.showing) return;
    final scenarioId = state.scenario?.id;
    final mission = scenarioId == null ? null : Campaign.byId(scenarioId);
    final verdict = mission == null ? null : state.scenario!.objectives?.verdict;
    // (none of its saves is one to continue with)
    unawaited(SaveGameService.markEnded());
    var next = mission;
    if (verdict != null && verdict.won) {
      SettingsService.saveMissionStars(mission!.id, verdict.stars);
      next = Campaign.after(mission.id);
    }
    final data = GameEndData.of(state);
    final loaded = _loadedFinished;
    // The last mission of a chapter leads on to the next chapter, the last chapter nowhere.
    final chapters = Campaign.chapters;
    final done = verdict != null && verdict.won ? chapters.indexWhere((c) => c.missions.last.id == mission!.id) : -1;
    final nextChapter = done >= 0 && done + 1 < chapters.length ? chapters[done + 1] : null;
    final label = done >= 0
        ? (nextChapter == null ? null : context.t('campaignScreens:nextChapter'))
        : next == null
            ? context.t('gameOver3d:newGame')
            : context.t(next.id == mission?.id ? 'campaign:again' : 'campaign:next');
    setState(() => _ending = true);
    await GameEndScreen.show(
        _dialogContext,
        () => GameEndScreen(
              data: data,
              instant: instant || loaded,
              loadedRound: loaded ? state.turn : null,
              primaryLabel: label,
              onFlight: _flyHome,
              onUndo: ref.read(giveUpUndoProvider) == null ? null : _undoGiveUp,
              onPrimary: (route) async {
                // A locked next chapter is offered over the end screen; "Not now" leaves the player there.
                if (nextChapter != null && !await FullVersionWindow.require(route, (a) => a.chapter(nextChapter.id))) return;
                if (!route.mounted) return;
                _leaveEnd(route,
                    then: nextChapter != null
                        ? () => _openChapter(nextChapter)
                        : next == null
                            ? _newGame
                            : () => _playMission(next!));
              },
              onStats: (route) {
                Stats3D.show(route, tab: StatsTab.timeline, onLeave: () => Navigator.of(route).pop());
              },
              onMenu: (route) =>
                  _leaveEnd(route, then: () => Navigator.of(context).popUntil((r) => r.isFirst)),
            ));
    // (the Results button of the bar may have opened it again already)
    if (mounted && !GameEndScreen.showing) setState(() => _ending = false);
  }

  /// The camera goes home: to the capital, or to where it was.
  void _flyHome(bool animate) {
    if (!mounted) return;
    final state = ref.read(gameStateProvider);
    final at = endPosition(state, endViewer(state));
    ref.read(gameControllerProvider).clearSelection();
    if (at == null) return;
    final fly = _gameMapController.flyToView;
    if (fly == null) {
      _gameMapController.jumpToPosition?.call(at);
      return;
    }
    // Above the middle: the sheet of the end takes the lower part.
    fly(at,
        zoom: 0.55,
        lift: MediaQuery.sizeOf(context).height * 0.12,
        duration: animate ? const Duration(milliseconds: 1700) : null);
  }

  /// Leaves the end screen for another game or the main menu.
  void _leaveEnd(BuildContext route, {required VoidCallback then}) {
    if (!mounted || !route.mounted) return;
    final end = ModalRoute.of(route);
    // The back button may have closed the end meanwhile (its page stays mounted while it fades): then stay, for
    // popping "down to it" would close everything.
    if (end == null || !end.isActive) return;
    Navigator.of(route)
      ..popUntil((r) => r == end)
      ..pop();
    then();
  }

  /// The campaign at the card of [chapter]; a mission chosen there is played.
  Future<void> _openChapter(Chapter chapter) async {
    final mission = await Navigator.of(context)
        .push<Scenario>(campaignRoute(context, (_) => CampaignScreen(showChapter: chapter.id)));
    if (mission != null && mounted) await StartFlow.startMission(context, ref, mission);
  }

  Future<void> _playMission(Scenario mission) async {
    if (!await showMissionBriefing(_dialogContext, mission) || !mounted) return;
    await StartFlow.startMission(context, ref, mission);
  }

  void _endTurn(GameState gameState) {
    if (gameState.isGameOver) {
      _showGameOver(gameState, instant: true);
      return;
    }
    // What is being drawn goes to the architect before the round ends.
    _blueprint.done();
    if (gameState.isCurrentPlayerHuman) _reportBase = gameState;
    _reportOpen = false;
    ref.read(gameControllerProvider).endTurnAsync();
  }

  /// A round of the player begins after their turn ended: the report of what
  /// happened meanwhile. Loading a game or a jump of more than a round gives
  /// none (there is nothing to compare with).
  void _trackReport(GameState? previous, GameState next) {
    final base = _reportBase;
    if (base == null || !next.isCurrentPlayerHuman) return;
    _reportBase = null;
    if (next.currentPlayerId != base.currentPlayerId || next.turn != base.turn + 1) return;
    // With fog of war: only what the player saw before and sees now.
    final me = next.currentPlayerId;
    final seen = Perception.of(next, me);
    final flown = AirFlightsOverlay.news(base, next, me);
    final raw = RoundReport.between(Perception.of(base, me), seen, me, visible: _explored.contains, flights: flown);
    // The research screen marks what is new because of what was just finished.
    ref.read(researchNewsProvider.notifier).record(base, next, me);
    _flightsToShow = [
      for (final f in flown)
        if (f.owner != me) f,
    ];
    final report = RoundReport(raw.turn, raw.player, [
      // An empty city in reach of an enemy: the first thing to see.
      for (final n in ArmyOverview.emptyCities(seen, visible: _explored.contains))
        ReportEntry(ReportSection.needsYou, Icons.location_city, HudStyle.bad, n.title, at: n.focus, needs: true),
      ...raw.entries,
      if (_onlyDefends(me)) ...RoundReport.notRetakenNews(base, next, me),
    ]);
    if (_report case final old?) {
      _earlierReports.insert(0, old);
      if (_earlierReports.length > 3) _earlierReports.removeLast();
    }
    _report = report;
    _reportClosed = null;
    _reportOpen = report.urgent;
  }

  /// Opens the round report, also one that was closed (inside a `setState`).
  void _openReport() {
    _reportOpen = true;
    _reportClosed = null;
  }

  /// The X of the round report (Esc and back count as it).
  void _closeReport() {
    final state = ref.read(gameStateProvider);
    setState(() {
      _reportOpen = false;
      _reportClosed = (state.turn, state.currentPlayerId);
    });
  }

  /// Whether the Combat AI is playing for [player] and only defends.
  bool _onlyDefends(String player) {
    final combat = ref.read(combatAutopilotProvider);
    return !combat.paused && combat.stanceFor(player) == CombatStance.defend;
  }

  /// A new era of the player: the first time the whole screen, later a banner
  /// (with a link to the round report). Shown only; nothing is changed.
  void _trackEra(GameState? previous, GameState next) {
    if (!next.isCurrentPlayerHuman) return;
    final me = next.currentPlayerId;
    final era = EraRules.eraOf(next, me);
    final sameGame = previous != null && next.turn >= previous.turn && next.turn <= previous.turn + 1;
    // What the player stood in when last seen; the state before is the first sight.
    final known = _eraKnown[me] ?? (sameGame ? EraRules.eraOf(previous, me) : null);
    _eraKnown[me] = era;
    if (known == null || !sameGame || era <= known) return;
    final moment = EraMoment.of(next, me, era);
    // What the new era brings: the technologies that can be started in it now.
    final brought = [
      for (final t in TechTree.standard.technologies)
        if (t.era == era && TechTree3D.statusOf(next, me, t) == TechStatus.available) t,
    ];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_eraStampSeen) {
        _eraStampSeen = true;
        SettingsService.saveEraStampSeen();
        showGeneralDialog<void>(
          context: _dialogContext,
          barrierDismissible: true,
          barrierLabel: context.t('gameScreen:skip'),
          barrierColor: Colors.transparent,
          transitionDuration: const Duration(milliseconds: 150),
          pageBuilder: (dialogContext, _, _) =>
              EraStamp(
                  moment: moment,
                  brought: brought,
                  onSee: () {
                    Navigator.of(dialogContext).maybePop();
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _showResearchDialog();
                    });
                  },
                  onDone: () {
                    Navigator.of(dialogContext).maybePop();
                    // The gift waits behind the stamp: choose now, or later.
                    if (ref.read(gameStateProvider).researchOf(me).giftsPending > 0) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) EraGiftDialog.show(_dialogContext);
                      });
                    }
                  }),
        );
      } else {
        setState(() => _eraMoment = moment);
      }
    });
  }

  /// A great battle moves on: a new act is shown full screen, a broken army as a message on the map. Both wait until
  /// the player is to move (after the enemy's turn, not in the middle of it), after a move of their own until the map
  /// has shown it, and until rounds that run on their own stop. Shown only; nothing is changed.
  void _trackBattle(GameState? previous, GameState next) {
    final battle = BattleView.of(next);
    if (battle == null) {
      _actSeen = null;
      _dropBattleNews();
      return;
    }
    final before = previous?.scenario?.id == battle.id ? BattleView.of(previous) : null;
    _actSeen ??= before?.act ?? battle.act;
    if (battle.progress.verdict != null) {
      // The end of the game says it all.
      _actSeen = battle.act;
      _dropBattleNews();
      return;
    }
    if (before != null && !before.broken && battle.broken) _fledDue = battle.generalFell;
    if (_fledDue == null && battle.act <= _actSeen!) return;
    final side = battle.progress.side;
    final ownMove = previous != null && previous.currentPlayerId == side && next.currentPlayerId == side && previous.turn == next.turn;
    _actTimer?.cancel();
    if (ownMove) {
      _actTimer = Timer(_ownMoveShown, _showBattleNews);
    } else {
      _actTimer = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => _showBattleNews());
    }
  }

  /// Shows what waits of a great battle, if this is the moment: the flight of the army and the latest act (one act
  /// screen only, a later act takes its place).
  void _showBattleNews() {
    if (!mounted || (_actTimer?.isActive ?? false)) return;
    final battle = BattleView.of(ref.read(gameStateProvider));
    if (battle == null || battle.progress.verdict != null || battle.state.currentPlayerId != battle.progress.side) return;
    if (ref.read(modeRunnerProvider).running) return;
    if (_fledDue case final fled?) {
      _fledDue = null;
      setState(() => _fled = fled);
    }
    if (battle.act <= (_actSeen ?? battle.act)) return;
    _actSeen = battle.act;
    _actView.value = battle;
    if (_actRoute != null) return;
    final route = RawDialogRoute<void>(
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (dialogContext, _, _) => ValueListenableBuilder<BattleView?>(
        valueListenable: _actView,
        builder: (context, view, _) =>
            view == null ? const SizedBox() : ActStamp(battle: view, onDone: () => Navigator.of(dialogContext).maybePop()),
      ),
    );
    _actRoute = route;
    Navigator.of(_dialogContext, rootNavigator: true).push(route).whenComplete(() {
      if (identical(_actRoute, route)) _actRoute = null;
    });
  }

  /// Forgets what waits and takes down what is shown (another game, the end of this one).
  void _dropBattleNews() {
    _actTimer?.cancel();
    _actTimer = null;
    _fledDue = _fled = null;
    _spotTimer?.cancel();
    _spot = null;
    final route = _actRoute;
    _actRoute = null;
    if (route != null && route.isActive) route.navigator?.removeRoute(route);
  }

  /// A mission in parts moves on: a full screen says what was done and what is to do now. Like a new act it waits for
  /// the player's turn and, after a move of their own, until the map has shown it; and it waits for whatever else is
  /// on the screen, so that two are never shown at once.
  void _trackPart(GameState? previous, GameState next) {
    final progress = next.scenario?.objectives;
    if (progress == null || progress.verdict != null || previous?.scenario?.id != next.scenario?.id) {
      _dropPartNews();
      return;
    }
    var news = PartNews.between(previous, next, known: _known(next));
    if (news == null) return;
    // (one not shown yet is told together with the new one)
    if (_partDue case final waiting? when waiting.mission == news.mission) news = news.after(waiting);
    _partDue = news;
    final side = progress.side;
    final ownMove = previous!.currentPlayerId == side && next.currentPlayerId == side && previous.turn == next.turn;
    _waitForPart(ownMove ? _ownMoveShown : const Duration(milliseconds: 50));
  }

  void _waitForPart(Duration wait) {
    _partTimer?.cancel();
    _partTimer = Timer(wait, _showPartNews);
  }

  void _showPartNews() {
    final news = _partDue;
    if (!mounted || news == null || _partRoute != null) return;
    final state = ref.read(gameStateProvider);
    final progress = state.scenario?.objectives;
    if (progress == null || progress.verdict != null) return;
    final free = state.currentPlayerId == progress.side &&
        !ref.read(modeRunnerProvider).running &&
        _eraMoment == null &&
        !_noticeUp(state) &&
        !_reportUp(state) &&
        (ModalRoute.of(context)?.isCurrent ?? true);
    if (!free) return _waitForPart(const Duration(milliseconds: 500));
    _partDue = null;
    final route = RawDialogRoute<void>(
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (dialogContext, _, _) => PartStamp(
        news: news,
        onDone: () => Navigator.of(dialogContext).maybePop(),
        onShow: news.place == null
            ? null
            : () {
                Navigator.of(dialogContext).maybePop();
                _showGoal(news.place!);
              },
      ),
    );
    _partRoute = route;
    Navigator.of(_dialogContext, rootNavigator: true).push(route).whenComplete(() {
      if (identical(_partRoute, route)) _partRoute = null;
      if (mounted && _partDue != null) _waitForPart(const Duration(milliseconds: 50));
    });
  }

  void _dropPartNews() {
    _partTimer?.cancel();
    _partTimer = null;
    _partDue = null;
    final route = _partRoute;
    _partRoute = null;
    if (route != null && route.isActive) route.navigator?.removeRoute(route);
  }

  /// A goal of a great battle was tapped: the map goes there and marks the place for a moment.
  void _showGoal(Position p) {
    (_gameMapController.show ?? _gameMapController.jumpToPosition)?.call(p);
    _spotTimer?.cancel();
    setState(() => _spot = p);
    _spotTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) setState(() => _spot = null);
    });
  }

  /// Where the enemy general of a great battle stands, as far as the player knows.
  Position? _generalAt(GameState state) {
    final battle = BattleView.of(state);
    final ids = battle?.progress.tags[battle.battle.general];
    if (ids == null) return null;
    return _known(state).units.where((u) => ids.contains(u.id)).firstOrNull?.position;
  }

  /// How many entries the round report of this round has (null: no report; a round with only weather news has an empty
  /// one, see [_reportWidget]).
  int? _reportCount(GameState state) =>
      _withGift(state, _report)?.entries.length ??
      (state.isCurrentPlayerHuman && !state.isGameOver && WeatherSection.hasNews(state, state.currentPlayerId) ? 0 : null);

  /// The report with the era gift that waits for a choice as a line that needs
  /// the player (the gift can be settled after the report was made).
  RoundReport? _withGift(GameState state, RoundReport? r) {
    if (r == null || r.turn != state.turn || !state.isCurrentPlayerHuman || state.isGameOver) return null;
    final gifts = state.researchOf(state.currentPlayerId).giftsPending;
    if (gifts == 0 || r.entries.any((e) => e.act == 'gift')) return r;
    return r.plus([
      ReportEntry(ReportSection.needsYou, Icons.card_giftcard, HudStyle.gold,
          context.t('gameScreen:eraGiftWaiting', count: gifts),
          needs: true, actLabel: context.t('gameScreen:choose'), act: 'gift'),
    ]);
  }

  /// Units of the player promoted in the round just played: a short banner.
  void _trackPromotions(GameState? previous, GameState next) {
    if (previous == null || !next.isCurrentPlayerHuman || next.turn != previous.turn + 1) return;
    // The computer player plays: its digest tells about promotions.
    if (ref.read(modeRunnerProvider).quiet) return;
    final me = next.currentPlayerId;
    final fresh = [
      for (final p in VeteranRules.promotionsOf(next, previous.turn))
        if (p.owner == me) p,
    ];
    if (fresh.isEmpty) return;
    final vets = fresh.where((p) => p.rank == UnitRank.veteran).length;
    final elites = fresh.where((p) => p.rank == UnitRank.elite).length;
    final text = [
      if (vets > 0) context.t('gameScreen:toVeteran', args: {'count': vets}),
      if (elites > 0) context.t('gameScreen:toElite', args: {'count': elites}),
    ].join(', ');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {
          final held = _promos[me]?.text;
          _promos[me] = (text: held == null ? text : '$held, $text', at: Position(x: fresh.first.x, y: fresh.first.y));
          if (!_rankTipSeen) _rankTip = true;
        });
      }
    });
  }

  /// Research finished while the others played: a short banner (an era
  /// reached has its own moment).
  void _trackResearchDone(GameState? previous, GameState next) {
    if (previous == null || !next.isCurrentPlayerHuman || next.turn != previous.turn + 1) return;
    final me = next.currentPlayerId;
    if (EraRules.eraOf(next, me) > EraRules.eraOf(previous, me)) return;
    if (ref.read(modeRunnerProvider).quiet) return;
    final done = next.researchOf(me).completed.difference(previous.researchOf(me).completed);
    final names = [for (final id in done) if (TechTree.standard.byId(id) case final t?) t.nameIn(context)];
    if (names.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _done[me] = [?_done[me], names.join(', ')].join(', '));
    });
  }

  /// Whether the round report lies open over the screen.
  bool _reportUp(GameState state) =>
      _reportOpen && (_report?.turn == state.turn || WeatherSection.hasNews(state, state.currentPlayerId));

  /// Whether a notice of promotions or research stands under the top bar.
  bool _noticeUp(GameState state) =>
      state.isCurrentPlayerHuman &&
      !_reportUp(state) &&
      (_promos.containsKey(state.currentPlayerId) || _done.containsKey(state.currentPlayerId));

  /// The mission's own cards (see `Notice`) that came up and are still to be read, the oldest first.
  final List<String> _missionNotices = [];

  /// A card comes up when what it tells begins to hold; rounds that run on their own stop for it.
  void _trackNotices(GameState? previous, GameState next) {
    final progress = next.scenario?.objectives;
    final before = previous?.scenario?.objectives;
    if (progress == null || before == null || previous!.scenario!.id != next.scenario!.id || progress.verdict != null) {
      _missionNotices.clear();
      return;
    }
    final was = ObjectiveView(previous, before, previous.turn), now = ObjectiveView(next, progress, next.turn);
    for (final notice in missionNotices(next.scenario!.id)) {
      if (_missionNotices.contains(notice.id) || notice.when.holds(was) || !notice.when.holds(now)) continue;
      _missionNotices.add(notice.id);
      if (ref.read(modeRunnerProvider).running) ref.read(modeRunnerProvider).stopAfterRound();
    }
  }

  Widget? _missionBanner(GameState state) {
    final progress = state.scenario?.objectives;
    if (progress == null || _missionNotices.isEmpty || state.currentPlayerId != progress.side) return null;
    if (_reportUp(state) || ref.read(modeRunnerProvider).running) return null;
    final id = state.scenario!.id;
    // What a card tells must still be so; the newest one stands in front.
    final view = ObjectiveView(state, progress, state.turn);
    final notices = missionNotices(id);
    final notice = [
      for (final queued in _missionNotices.reversed)
        ...notices.where((n) => n.id == queued && n.when.holds(view)),
    ].firstOrNull;
    if (notice == null) return null;
    void told() => setState(() => _missionNotices.remove(notice.id));
    // A card about a group none of which may be lost: the app words it, and shows one of them where it stands now.
    final quota = GroupQuota.of(view).where((q) => q.tag == quotaOfNotice(notice)).firstOrNull;
    final at = quota?.units.firstOrNull?.position ?? notice.at;
    return NoticeBanner(
      key: ValueKey('notice-${notice.id}'),
      leading: const Icon(Icons.warning_amber, color: HudStyle.gold, size: 32),
      title: context.t('campaign:$id.title'),
      text: quota == null
          ? context.t('campaign:$id.notice.${notice.id}')
          : context.t('campaign:quotaLast', args: {'name': quota.nameIn(context, id), 'n': quota.left}),
      stay: const Duration(days: 1),
      onClose: told,
      showLabel: context.t('campaign:showOnMap'),
      onShow: at == null
          ? null
          : () {
              _showGoal(at);
              told();
            },
    );
  }

  /// A new notice ends rounds that run on their own: it is read before the units are there.
  void _trackArrivals(GameState? previous, GameState next) {
    final runner = ref.read(modeRunnerProvider);
    if (previous == null || !runner.running || previous.scenario?.id != next.scenario?.id) return;
    final before = {for (final c in Coming.of(previous)) c.trigger};
    if (Coming.of(next).any((c) => !before.contains(c.trigger))) runner.stopAfterRound();
  }

  /// What is on its way and was not told yet, at a moment that may tell it (none otherwise).
  List<Coming> _arrivalNews(GameState state) {
    final progress = state.scenario?.objectives;
    if (progress == null || progress.verdict != null || state.currentPlayerId != progress.side) return const [];
    // The word that an army fled stands in the middle of the screen: the card comes after it.
    if (_reportUp(state) || _fled != null || ref.read(modeRunnerProvider).running) return const [];
    final coming = Coming.of(state);
    // What has arrived is forgotten.
    _toldArrivals.removeWhere((id) => !coming.any((c) => c.trigger == id));
    return [for (final c in coming) if (!_toldArrivals.contains(c.trigger)) c];
  }

  /// The card of those: one for all of them, a line for each kind.
  Widget? _arrivalBanner(GameState state) {
    final news = _arrivalNews(state);
    if (news.isEmpty) return null;
    // A line for each kind and number of rounds: nothing is marked as told that was not said.
    final lines = [
      for (final kind in ArrivalKind.values)
        for (final rounds in {for (final c in news) if (c.kind == kind) c.rounds})
          context.t('campaign:arrive.${kind.name}', count: rounds, args: {'count': rounds}),
      // What a mission has to say with an arrival (`campaign:<mission>.arrival.<trigger>`).
      for (final trigger in {for (final c in news) c.trigger})
        if (context.t('campaign:${state.scenario!.id}.arrival.$trigger', fallback: '') case final text when text.isNotEmpty) text,
    ];
    void told() => setState(() => _toldArrivals.addAll([for (final c in news) c.trigger]));
    return NoticeBanner(
      key: ValueKey('arrivals-${news.map((c) => c.trigger).join(',')}'),
      leading: const Icon(Icons.groups, color: HudStyle.gold, size: 32),
      title: context.t('campaign:arrive.title'),
      text: lines.join('\n'),
      // It stays until it is closed or used.
      stay: const Duration(days: 1),
      onClose: told,
      showLabel: context.t('campaign:showOnMap'),
      onShow: () {
        _showGoal(news.first.place);
        told();
      },
    );
  }

  /// What waited and is handed over now: the tile it stands on, in the player's colour, is marked for a moment. A game
  /// that is loaded hands nothing over.
  void _trackWaiting(GameState? previous, GameState next) {
    if (_askedWaiting != null &&
        previous != null &&
        (previous.turn != next.turn || previous.currentPlayerId != next.currentPlayerId)) {
      _askedWaiting = null;
    }
    final progress = next.scenario?.objectives;
    if (previous == null || progress == null || previous.scenario?.id != next.scenario?.id || progress.verdict != null) return;
    final still = {for (final w in WaitingUnit.of(next)) w.id};
    final gone = WaitingUnit.of(previous).where((w) => !still.contains(w.id)).firstOrNull;
    if (gone == null) return;
    // It may have appeared beside its tile, where that was taken.
    final old = {for (final u in previous.units) u.id};
    final made = [
      for (final u in next.units)
        if (!old.contains(u.id) && u.ownerID == progress.side && u.type == gone.type) u.position,
    ]..sort((a, b) => a.manhattanDistance(gone.place).compareTo(b.manhattanDistance(gone.place)));
    final at = made.firstOrNull ?? gone.place;
    final game = ref.read(gameGenerationProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ref.read(gameGenerationProvider) != game) return;
      _spotTimer?.cancel();
      setState(() => _spot = at);
      _spotTimer = Timer(const Duration(milliseconds: 2500), () {
        if (mounted) setState(() => _spot = null);
      });
    });
  }

  /// A tap on a waiting unit's tile asks about it. With a unit or troop selected the tap is their order (the caller
  /// sees to that); whatever else was selected makes way for the card.
  bool _waitingTapped(Position at) {
    final state = ref.read(gameStateProvider);
    final hit = state.units.any((u) => u.position == at) || state.buildings.any((b) => b.position == at)
        ? null
        : WaitingUnit.of(state).where((w) => w.place == at).firstOrNull;
    if (hit != null) ref.read(gameControllerProvider).clearSelection();
    setState(() => _askedWaiting = hit?.id);
    return hit != null;
  }

  /// The card of the waiting unit asked about: its name, that it waits and the goal it is needed for. No commands.
  Widget? _waitingCard(GameState state) {
    final asked = _askedWaiting;
    final progress = state.scenario?.objectives;
    if (asked == null || progress == null || state.currentPlayerId != progress.side) return null;
    // Not over the round report, not while rounds run, and gone as soon as something else is chosen.
    final selection = ref.read(selectionProvider);
    if (_troop != null ||
        selection.unitId != null ||
        selection.buildingId != null ||
        selection.tile != null ||
        ref.read(modeRunnerProvider).running ||
        _reportUp(state)) {
      return null;
    }
    final id = state.scenario?.id;
    final unit = WaitingUnit.of(state, nameOf: (mission, trigger) => context.t('campaign:$mission.waiting.$trigger', fallback: ''))
        .where((w) => w.id == asked)
        .firstOrNull;
    if (unit == null || id == null) return null;
    final goal = unit.goal;
    return NoticeBanner(
      key: ValueKey('waiting-$asked'),
      leading: const Icon(Icons.hourglass_empty, color: HudStyle.text, size: 30),
      title: unit.name.isEmpty ? unit.type.nameIn(context) : unit.name,
      text: [
        context.t('campaign:waitingHere'),
        if (goal != null)
          context.t('campaign:$id.goal.$goal')
        else if (unit.byRound case final round?)
          context.t('campaign:waitingByRound', args: {'round': round}),
      ].join('\n'),
      stay: const Duration(days: 1),
      onClose: () => setState(() => _askedWaiting = null),
    );
  }

  /// A tap on the mark of units on their way brings their card back.
  bool _arrivalTapped(Position at) {
    final state = ref.read(gameStateProvider);
    final side = state.scenario?.objectives?.side;
    // What stands there is what the tap is for.
    if (state.units.any((u) => u.position == at && u.ownerID == side) ||
        state.buildings.any((b) => b.position == at && b.ownerID == side)) {
      return false;
    }
    final triggers = [for (final c in Coming.of(state)) if (c.place == at) c.trigger];
    if (triggers.isEmpty || !_toldArrivals.any(triggers.contains)) return false;
    // (a building or tile chosen before makes way for the card, as for any other tap)
    ref.read(gameControllerProvider).clearSelection();
    // (an open card of a waiting unit would stand in front of this one)
    setState(() {
      _askedWaiting = null;
      _toldArrivals.removeAll(triggers);
    });
    return true;
  }

  /// The banner of a new era under the top bar.
  Widget? _eraBanner(GameState state) {
    // What was asked about comes first: it is the answer to a tap.
    if (_eraMoment == null) {
      if (_waitingCard(state) case final card?) return card;
    }
    final moment = _eraMoment;
    // A notice waits while the round report is open, so it does not lie over it; it comes once the report is closed.
    // (one card at a time: what the mission says comes before what is on its way)
    if (moment == null && state.isCurrentPlayerHuman && !_noticeUp(state)) return _missionBanner(state) ?? _arrivalBanner(state);
    final me = state.currentPlayerId;
    final promo = _promos[me];
    final done = _done[me];
    // Units on their way are told once the other notices are through: none of them is lost.
    if (moment == null && promo == null && done == null) return _missionBanner(state) ?? _arrivalBanner(state);
    if (moment == null && promo != null && state.isCurrentPlayerHuman) {
      final hasReport = _report != null && _report!.turn == state.turn && !_reportOpen && !_report!.isEmpty;
      return NoticeBanner(
        key: ValueKey('promo-${state.turn}'),
        leading: const RankMark(UnitRank.elite, size: 34),
        title: context.t('gameScreen:promotions'),
        text: promo.text,
        onClose: () => setState(() => _promos.remove(me)),
        onShow: () {
          _gameMapController.jumpToPosition?.call(promo.at);
          setState(() => _promos.remove(me));
        },
        onReport: hasReport
            ? () => setState(() {
                  _promos.remove(me);
                  _openReport();
                })
            : null,
      );
    }
    if (moment == null && done != null && state.isCurrentPlayerHuman) {
      final hasReport = _report != null && _report!.turn == state.turn && !_reportOpen && !_report!.isEmpty;
      return NoticeBanner(
        key: ValueKey('done-${state.turn}'),
        leading: const Icon(Icons.science, color: HudStyle.gold, size: 32),
        title: context.t('gameScreen:researchCompleteTitle'),
        text: done,
        onClose: () => setState(() => _done.remove(me)),
        onReport: hasReport
            ? () => setState(() {
                  _done.remove(me);
                  _openReport();
                })
            : null,
      );
    }
    if (moment == null || !state.isCurrentPlayerHuman) return null;
    final hasReport = _report != null && _report!.turn == state.turn && !_reportOpen && !_report!.isEmpty;
    return EraBanner(
      key: ValueKey('eraBanner-${moment.era}-${moment.round}'),
      moment: moment,
      onClose: () => setState(() => _eraMoment = null),
      onGift: state.researchOf(state.currentPlayerId).giftsPending > 0
          ? () {
              setState(() => _eraMoment = null);
              EraGiftDialog.show(_dialogContext);
            }
          : null,
      onReport: hasReport
          ? () => setState(() {
                _eraMoment = null;
                _openReport();
              })
          : null,
    );
  }

  /// Events: a find shows its dialog, a coming drought asks for a decision.
  void _trackEvents(GameState? previous, GameState next) {
    if (!next.eventFrequency.isOn || previous == null || !next.isCurrentPlayerHuman) return;
    final me = next.currentPlayerId;
    if (next.events.log.length > previous.events.log.length ||
        (next.events.log.isNotEmpty && next.events.log.last != (previous.events.log.lastOrNull))) {
      final fresh = previous.events.log.isEmpty
          ? next.events.log
          : next.events.log.skipWhile((e) => e != previous.events.log.last).skip(1).toList();
      for (final e in fresh) {
        if (e.kind == EventKind.find && e.phase == 'found' && e.player == me) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) showFindDialog(_dialogContext, ref.read(gameStateProvider), me, e);
          });
        }
      }
    }
    final due = EventRules.pendingDecision(next, me);
    if (due != null && _decisionAsked.add(due.keyFor(me))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _decide(due);
      });
    }
  }

  /// The decision window of a coming drought.
  Future<void> _decide(EventForecast f) async {
    final state = ref.read(gameStateProvider);
    final me = state.currentPlayerId;
    final choice = await showDroughtDecision(_dialogContext, state, me, f);
    if (!mounted || choice == null) return;
    if (choice == 'build') {
      final city = state.buildings.where((b) => b.ownerID == me && b.type == BuildingType.cityCenter).fold<Building?>(
          null, (best, b) => best == null || b.level > best.level ? b : best);
      if (city != null) _buildHint(BuildingType.granary, city.position);
      return;
    }
    final r = ref.read(gameControllerProvider).dispatch(ChooseEventOption(me, f.keyFor(me), choice));
    if (!r.ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('gameScreen:choiceNotPossible'))));
    }
  }

  /// "Build" in the weather report: shows the city and says how.
  void _buildHint(BuildingType type, Position at) {
    _gameMapController.jumpToPosition?.call(at);
    final name = type.nameIn(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.t('gameScreen:takeArchitect', args: {'name': name}))));
  }

  /// The round report on the HUD: open as a panel (wide screen), else the
  /// count chips; on a phone a tap opens it as a half sheet. Null when there
  /// is none for this round.
  Widget? _reportWidget(GameState state) {
    var report = _withGift(state, _report) ?? _report;
    if ((report == null || report.turn != state.turn) &&
        state.isCurrentPlayerHuman &&
        !state.isGameOver &&
        WeatherSection.hasNews(state, state.currentPlayerId)) {
      // Weather news (events) in a round without a report: an empty one carries it.
      report = RoundReport(state.turn, state.currentPlayerId, const []);
    }
    if (report == null || report.turn != state.turn || !state.isCurrentPlayerHuman || state.isGameOver) return null;
    final phone = MediaQuery.sizeOf(context).width < 720;
    void lookAt(Position p) => _gameMapController.jumpToPosition?.call(p);
    if (_reportOpen) {
      // Opaque, under the top bar; on a phone it ends well above End turn.
      return HudPanel(
        key: ValueKey(phone ? 'roundReportSheet' : 'roundReport'),
        padding: EdgeInsets.fromLTRB(phone ? 14 : 12, 6, 6, 6),
        color: const Color(0xFA131A24),
        child: SizedBox(
          width: phone ? MediaQuery.sizeOf(context).width - 16 : 420,
          child: RoundReportView(
            report: report,
            earlier: _earlierReports,
            big: phone,
            weatherCount: WeatherSection.count(state, state.currentPlayerId),
            weather: WeatherSection.hasNews(state, state.currentPlayerId)
                ? WeatherSection(
                    state: state,
                    me: state.currentPlayerId,
                    font: phone ? 13.5 : 12.5,
                    onLookAt: (p) {
                      setState(() => _reportOpen = false);
                      lookAt(p);
                    },
                    onBuild: _buildHint,
                    onDecide: () {
                      final due = EventRules.pendingDecision(state, state.currentPlayerId);
                      if (due != null) _decide(due);
                    },
                  )
                : null,
            onLookAt: (p) {
              // Folds to its chips, so the place is not under the panel.
              setState(() => _reportOpen = false);
              lookAt(p);
            },
            onClose: _closeReport,
            onResearch: () {
              setState(() => _reportOpen = false);
              _showResearchDialog();
            },
            onAct: (e) {
              if (e.act == 'gift') EraGiftDialog.show(_dialogContext);
            },
          ),
        ),
      );
    }
    // Closed with its X: no chip for this round, "More" still opens it.
    if (_reportClosed == (state.turn, state.currentPlayerId)) return null;
    void open() => setState(_openReport);
    // In large text the two icons of the chip itself give their room to the counts (no word breaks in a narrow chip).
    final roomy = MediaQuery.textScalerOf(context).scale(10) <= 13;
    // A phone held sideways, with little room left beside the mission goals: icons and numbers instead of words.
    final size = MediaQuery.sizeOf(context);
    final low = size.width > size.height && size.height < 560;

    return Material(
      key: const ValueKey('roundReportChip'),
      color: const Color(0xF2131A24),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22), side: const BorderSide(color: Color(0x73E3C27E))),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: open,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: LayoutBuilder(builder: (context, room) {
              // (320 with the chip's own padding) Then the words give way, and the two icons of the chip itself too.
              // (large text needs more width for the same words)
              final short = low && room.maxWidth < (roomy ? 300 : 340);
              final icons = roomy && !short;
              return Row(mainAxisSize: MainAxisSize.min, children: [
                if (icons) ...[
                  const Icon(Icons.history, size: 18, color: HudStyle.gold),
                  const SizedBox(width: 6),
                ],
                Flexible(
                    child: ReportChips(
                        report: report!, weather: WeatherSection.count(state, state.currentPlayerId), short: short)),
                if (icons) ...[
                  const SizedBox(width: 2),
                  const Icon(Icons.expand_more, size: 20, color: HudStyle.muted),
                ],
              ]);
            }),
          ),
        ),
      ),
    );
  }

  /// News of standing orders: into the report of this round while it is
  /// shown (3D), else as a snack bar. Returns true when it went into the report.
  bool _intoReport(List<ReportEntry> entries) {
    final state = ref.read(gameStateProvider);
    final report = _report;
    if (report == null || report.turn != state.turn || !state.isCurrentPlayerHuman) return false;
    if (entries.isEmpty) return true;
    final next = report.plus(entries);
    if (mounted) {
      setState(() {
        _report = next;
        if (entries.any((e) => e.needs && e.color == HudStyle.bad)) _openReport();
      });
    }
    return true;
  }

  /// The game as it looks with the 3D map: the map fills the screen and the
  /// panels float over it (see [GameHud3D]).
  Widget _build3d(GameState gameState, ResolvedSelection selection) {
    final controller = ref.read(gameControllerProvider);
    final plans = ref.watch(blueprintProvider);
    _focusStart(gameState);
    _blueprint.sync(gameState, selection.selectedUnitId);
    final planSheet = _blueprint.dock();
    final orphanPanel = gameState.isCurrentPlayerHuman && !gameState.isGameOver
        ? _blueprint.orphanPanel(gameState,
            nothingSelected: selection.selectedUnit == null && selection.selectedBuilding == null && selection.selectedTilePosition == null)
        : null;
    final enemyCity = _knowsEnemyCity(gameState);
    final group = _activeGroup(gameState, selection);
    final troop = group == null ? _activeTroop(gameState, selection) : null;
    final army = gameState.isCurrentPlayerHuman ? _armyOverview(gameState) : null;
    // While a tile is chosen on the map only the bar that says so stands on it; after a first choice that still has to be
    // confirmed (what to build there, the march) its sheet does, without the preview and the report.
    final pickBar = planSheet == null ? _pickBar(gameState, selection) : null;
    final choosing = planSheet != null || pickBar != null || ref.watch(sendBuildDraftProvider) != null || _march != null;
    _holdView.value = choosing;
    return Theme(
      data: HudStyle.theme(Theme.of(context), screen: MediaQuery.sizeOf(context)),
      child: Scaffold(
        backgroundColor: const Color(0xFF0B1016),
        body: Builder(builder: (hudContext) {
          _hudContext = hudContext;
          return GameHud3D(
            gameState: gameState,
            bare: _ending,
            selection: selection,
            map: _mapWithFlights(gameState, selection),
            picking: pickBar != null,
            verdictAt: _verdictAt,
            moreMenu: _moreMenu(gameState, enemyCity, army?.needs.length ?? 0),
            modeChip: _blueprint.planning ? null : const ModeChip(),
            showCombatOdds: troop == null && group == null && !choosing,
            needs: army?.needs.length ?? 0,
            onNeeds: _openArmyOverview,
            cover: _mapCover,
            blocked: _mapBlocked,
            onNextNeed: _nextNeed,
            // While a blueprint is drawn or a tile is chosen nothing else lies over the map.
            banner: planSheet == null && !choosing ? _armyBanner(gameState) : null,
            report: choosing ? null : _reportWidget(gameState),
            reportOpen: _reportOpen,
            eraBanner: choosing ? null : _eraBanner(gameState),
            onMastery: () => TechTree3D.show(_dialogContext, tab: TechTreeTab.mastery),
            onGift: () => EraGiftDialog.show(_dialogContext),
            reportCount: _reportCount(gameState),
            // (a tip would lie over the buttons of a notice: it comes once that is gone)
            // (the first-promotion tip also waits for the round report to be closed; it is not seen until then)
            coach: choosing || (_eraMoment == null && (_noticeUp(gameState) || _arrivalNews(gameState).isNotEmpty || _missionBanner(gameState) != null || _waitingCard(gameState) != null))
                ? null
                : _rankTip && gameState.isCurrentPlayerHuman
                ? _reportUp(gameState)
                    ? null
                    : CoachCard(
                    title: context.t('gameScreen:firstPromotion'),
                    text: context.t('gameScreen:promotionCoach', args: {
                      'veteran': VeteranRules.veteranXp,
                      'elite': VeteranRules.eliteXp,
                    }),
                    onUnderstood: () {
                      SettingsService.saveCoachSeen('rank');
                      setState(() {
                        _rankTip = false;
                        _rankTipSeen = true;
                      });
                    })
                : !_airTipSeen && gameState.isCurrentPlayerHuman && !_reportUp(gameState) && _hasParked(gameState)
                ? CoachCard(
                    title: context.t('air:hintTitle'),
                    text: context.t('air:hint'),
                    onUnderstood: () {
                      SettingsService.saveCoachSeen('air');
                      setState(() => _airTipSeen = true);
                    })
                : _eraCoachOpen && gameState.isCurrentPlayerHuman
                ? EraCoach(
                    era: EraRules.eraOf(gameState, gameState.currentPlayerId),
                    onUnderstood: () {
                      SettingsService.saveEraCoachSeen(true);
                      setState(() => _eraCoachOpen = false);
                    })
                : _victoryHint && gameState.isCurrentPlayerHuman && !gameState.isGameOver && gameState.turn > 1
                ? VictoryHint(onOpen: _showEmpire, onClose: _victoryHintSeen)
                : null,
            pinned: orphanPanel != null,
            actions: planSheet ??
                pickBar ??
                _sendBuildSheet(gameState) ??
                orphanPanel ??
                _marchCard(gameState) ??
                _groupPanel(gameState, selection) ??
                _troopPanel(gameState, troop) ??
                _unitMarchPanel(gameState, troop == null ? selection.selectedUnit : null) ??
                _withTileStrip(gameState, selection, ActionPanel3D(
              gameState: gameState,
              known: _known(gameState),
              selection: selection,
              details: _actionPanel(_known(gameState), selection),
              hangar: _hangar(gameState, selection),
              onFoundCity: () => _foundCity(selection.selectedUnit?.position),
              onHarvest: () => controller.harvestResource(),
              onBuild: (type) => controller.buildSelected(type),
              onTrain: (type) => controller.trainUnitGeneric(type),
              onUpgrade: () => controller.upgradeBuilding(),
                  onUpgradeUnit: (id) => controller.dispatch(UpgradeUnit(gameState.currentPlayerId, id)),
              onUpgradeAll: () => _upgradeWallRow(gameState, selection),
              onRepairWall: () => controller.repairWall(),
              onLayMine: () => controller.layMine(),
              onPickWater: (type) => _startWaterPick(selection.selectedUnit, type),
              onDemolish: () => _demolish(gameState, selection),
              aiLevelOf: (id) => AiLevelLabel.of(ref, gameState, id),
              onClose: controller.clearSelection,
              onPickSpot: (type) => _pickSpot(selection.selectedUnit, type),
              onMoveCapital: () => _moveCapital(gameState, selection.selectedBuilding),
              onCyber: () => CyberWindow.show(_dialogContext),
              onPlan: selection.selectedBuilding is CityCenter && selection.selectedBuilding!.ownerID == gameState.currentPlayerId
                  ? () => PlanWindow.show(_dialogContext, selection.selectedBuilding!.id)
                  : null,
              onAutoRepair: (on) {
                final b = selection.selectedBuilding;
                if (b != null) controller.dispatch(SetAutoRepair(gameState.currentPlayerId, b.id, on));
              },
              preview: _ghost,
              buildNote: _settlerNote(gameState, selection.selectedUnit),
              foundNote: _settlerFoundNote(selection.selectedUnit),
              addAll: _addAllCount(gameState, selection),
              onAddAll: _addAll,
              quietTiles: selection.selectedUnitId != null && plans.has(selection.selectedUnitId!),
              unitTitle: _architectName(gameState, selection.selectedUnit, plans) ?? _missionName(gameState, selection.selectedUnit),
              topBanner: _rallyBanner(gameState, selection.selectedUnit),
              buildingExtra: _rallyRow(gameState, selection.selectedBuilding),
              // (the running blueprint; "Blueprint" itself is a button of the bar, see [_blueprintButtons])
              card: _blueprintCard(gameState, selection.selectedUnit, plans),
              infoCard: _blueprintCard(gameState, selection.selectedUnit, plans, info: true),
              infoExtra: _blueprintSteps(gameState, selection.selectedUnit, plans),
              travelButtonsExtra: _blueprintButtons(gameState, selection.selectedUnit, plans).isEmpty
                  ? 0
                  : _blueprintButtonExtra(context),
              trailExtra: _autoHarvestToggle(gameState, selection.selectedUnit),
              // (only while it is under way: an idle unit has no trip to tell of, and no "Stop" in its bar)
              travelStatus: _travels(gameState, selection.selectedUnit) &&
                      ref.watch(autoHarvestProvider).orderOf(selection.selectedUnit!.id)?.destination != null
                  ? TravelButton(
                      key: ValueKey('travel-${selection.selectedUnit!.id}'),
                      gameState: gameState,
                      unit: selection.selectedUnit!)
                  : null,
              statusWaits: _travelAsks(gameState, selection.selectedUnit),
              travelButtons: [
                ..._blueprintButtons(gameState, selection.selectedUnit, plans),
                if (_travels(gameState, selection.selectedUnit)) TravelBarButtons(unit: selection.selectedUnit!),
              ],
              extra: _autoHarvestToggle(gameState, selection.selectedUnit),
            )),
            onTarget: (p) => WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted || _focusTarget == p) return;
              setState(() => _focusTarget = p);
              // The card of an attack covers part of the map: the unit and its target come out from under it.
              if (p != null) _gameMapController.keepClear?.call(p);
            }),
            onAttack: (at) {
              if (selection.selectedUnit?.spec.nuclearBlast ?? false) {
                _offerNuclearLaunch(at);
                return;
              }
              final id = selection.selectedUnitId;
              if (id != null) controller.attackTarget(id, at);
            },
            onEndTurn: () => _endTurn(gameState),
            turnBusy: ref.watch(turnRunningProvider),
            onJumpToFirstCity: controller.jumpToFirstCity,
            onDefenseView: _toggleDefenseView,
            defenseView: _defenseView,
            // Not beside a card (the blueprint's stands without a selection), and not over the strip of a run.
            legend: orphanPanel != null || ref.watch(modeRunnerProvider).running ? null : _reachLegend(gameState, selection),
            onJumpToSettler: controller.jumpToFirstSettler,
            onResearch: _showResearchDialog,
            onDiplomacy: _showDiplomacy,
            onStats: _showEmpire,
            // A mission shows its goals there; other games the countdowns of captured capitals.
            missionPanel: Campaign.byId(gameState.scenario?.id ?? '') != null
                ? MissionPanel(
                    state: gameState, known: _known(gameState), game: ref.watch(gameGenerationProvider), onLookAt: _showGoal)
                : gameState.isCurrentPlayerHuman && CapitalPanel.claimsOf(gameState, gameState.currentPlayerId).isNotEmpty
                    ? CapitalPanel(
                        state: gameState,
                        me: gameState.currentPlayerId,
                        onLookAt: (p) => _gameMapController.jumpToPosition?.call(p),
                        onOptions: SurrenderRules.canGiveUp(gameState, gameState.currentPlayerId) ? _giveUpOptions : null)
                    : null,
            notice: _fled == null ? null : FleeMessage(generalFell: _fled!, onClose: () => setState(() => _fled = null)),
            calm: ref.watch(modeRunnerProvider).quiet,
            autoplay: const AutoplayStrip(),
            onSwitchPlayer: _switchToNextPlayer,
            onClearSelection: controller.clearSelection,
            onCancelPick: () => _cancelPick(troop != null),
            deciding: _troopAttack != null || _troopMove != null || _groupAttack != null || _groupMove != null || _march != null,
            onCloseOverlay: _closeOverlay,
            onBack: _backFirst,
            onLeave: Navigator.of(context).canPop() ? _leaveToMenu : null,
            onFoundCity: _foundCityByKey,
            onWorldMap: _openWorldMap,
            onArmy: _openArmyOverview,
            hasOrder: (id) =>
                ref.read(autoHarvestProvider).hasOrder(id) ||
                ref.read(autoHarvestProvider).isWaitingAtRally(id) ||
                plans.has(id),
            onPanMap: (delta) => _gameMapController.panBy?.call(delta),
            onZoomMap: (factor) => _gameMapController.zoomBy?.call(factor),
            onFocusUnit: (unit) {
              controller.selectUnit(unit.id);
              _lookAtSelected(unit.position);
            },
            onLookAt: (p) => _gameMapController.jumpToPosition?.call(p),
          );
        }),
      ),
    );
  }

  /// Esc: ends what the player is in the middle of choosing, or takes back an
  /// order that still asks. False when there is nothing of the kind.
  /// [hasTroop]: the card of a selected troop is on the screen.
  bool _cancelPick(bool hasTroop) {
    if (_blueprint.planning) {
      _blueprint.done();
      return true;
    }
    if (_waterPick != null) {
      setState(() => _waterPick = null);
      return true;
    }
    if (_marchPick != null) {
      setState(() => _marchPick = null);
      return true;
    }
    if (ref.read(planSitePickProvider) != null) {
      ref.read(planSitePickProvider.notifier).state = null;
      return true;
    }
    if (ref.read(rallyPickProvider) != null) {
      ref.read(rallyPickProvider.notifier).state = null;
      return true;
    }
    if (ref.read(airDraftProvider) != null) {
      ref.read(airDraftProvider.notifier).state = null;
      return true;
    }
    if (ref.read(sendBuildDraftProvider) != null || ref.read(travelPickProvider) != null) {
      ref.read(sendBuildDraftProvider.notifier).state = null;
      ref.read(travelPickProvider.notifier).state = null;
      ref.read(buildSitePickProvider.notifier).state = null;
      _draftRoutes.clear();
      _blueprintRoutes.clear();
      return true;
    }
    if (_march != null) {
      setState(() => _march = null);
      _draftRoutes.clear();
      _blueprintRoutes.clear();
      return true;
    }
    if (_groupAttack != null || _groupMove != null) {
      setState(() {
        _groupAttack = null;
        _groupMove = null;
      });
      return true;
    }
    if (hasTroop && (_troopAttack != null || _troopMove != null)) {
      setState(() {
        _troopAttack = null;
        _troopMove = null;
      });
      return true;
    }
    return false;
  }

  /// Esc: closes the round report, the map's own popover or the strip of what
  /// needs the player. False when none of them is open.
  bool _closeOverlay() {
    if (_reportOpen && _reportWidget(ref.read(gameStateProvider)) != null) {
      _closeReport();
      return true;
    }
    if (_gameMapController.closeOverlay?.call() ?? false) return true;
    if (_needIndex >= 0) {
      setState(() {
        _needIndex = -1;
        _needKey = null;
      });
      return true;
    }
    return false;
  }

  /// What the looks of the defence view mean, while nothing is chosen (a card
  /// says it for what is).
  Widget? _reachLegend(GameState gameState, ResolvedSelection selection) {
    if (!_defenseView ||
        selection.selectedUnit != null ||
        selection.selectedBuilding != null ||
        selection.selectedTilePosition != null) {
      return null;
    }
    final areas = DefenseView.allAreas(_known(gameState), gameState.currentPlayerId);
    return areas.isEmpty ? null : ReachLegend(areas: areas, fog: gameState.fogOfWar);
  }

  void _toggleDefenseView() {
    final gameState = ref.read(gameStateProvider);
    setState(() => _defenseView = !_defenseView);
    final n = DefenseView.ownSources(gameState, gameState.currentPlayerId);
    _say(_defenseView
        ? (n == 0 ? context.t('gameScreen:defenceNoTowers') : context.t('gameScreen:defenceReach', count: n))
        : context.t('gameScreen:defenceOff'));
  }

  /// What the More window needs (the entries of the old menu and the things
  /// that used to be round buttons).
  MoreMenuData _moreMenu(GameState gameState, bool enemyCity, int needs) {
    final reportCount = _reportCount(gameState);
    final me = gameState.currentPlayerId;
    return MoreMenuData(
      onAction: (key) => _menuAction(key),
      canLeaveToMenu: Navigator.of(context).canPop(),
      beforeLoad: () => _keepRunningGame(context.t('gameScreen:loadSaveTitle')),
      over: gameState.isGameOver,
      hasCity: gameState.buildings.any((b) => b.ownerID == me && b.type == BuildingType.cityCenter),
      // (the units "Find settler" picks from; never an AI's on its turn)
      hasSettler: gameState.isCurrentPlayerHuman && gameState.currentPlayerUnits.any((u) => u.type == UnitType.settler),
      onWorldMap: () {
        final now = ref.read(gameStateProvider);
        WorldOverview.show(_dialogContext, now, _known(now), _explored,
            factions: ref.read(factionViewProvider), onJump: (p) {
          // Near enough to see the place: far out a jump would not move an endless world.
          final controller = ref.read(gameMapControllerProvider);
          controller?.setZoom?.call(1.0);
          controller?.jumpToPosition?.call(p);
        });
      },
      onJumpToFirstCity: ref.read(gameControllerProvider).jumpToFirstCity,
      onJumpToSettler: ref.read(gameControllerProvider).jumpToFirstSettler,
      onJumpToEnemyHQ: enemyCity ? () => _jumpToEnemyCity(gameState) : null,
      onReport: reportCount == null ? null : () => setState(() => _reportOpen ? _reportOpen = false : _openReport()),
      reportCount: reportCount,
      onNeeds: _openArmyOverview,
      needs: needs,
      onGiveUp: gameState.isCurrentPlayerHuman && SurrenderRules.canGiveUp(gameState, me) ? _giveUp : null,
    );
  }

  /// Runs an entry of the More window (by its key).
  Future<void> _menuAction(String value) async {
        switch (value) {
          case 'autosave':
            // Use the new SaveGameService for autosaving
            final success = await SaveGameService.saveGame(
              ref.read(gameStateProvider),
              name: 'Quick Save'
            );
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(SaveGameService.saveMessage(success, context.t('gameScreen:gameQuickSaved')))),
              );
            }
            break;
          case 'load_autosave':
            await _loadLastAutosave();
            break;
          case 'switch_player':
            _switchToNextPlayer();
            break;
          case 'map_style':
            ref.read(mapStyleProvider.notifier).toggle();
            break;
          case 'new_game':
            _newGame();
            break;
          case 'research':
            _showResearchDialog();
            break;
          case 'main_menu':
            _leaveToMenu();
            break;
          case 'statistics':
            _showEmpire();
            break;
          case 'diplomacy':
            _showDiplomacy();
            break;
          case 'autopilot':
            AutopilotHub.show(context);
            break;
          case 'how_to_play':
            _howToPlay();
            break;
        }
  }

  /// The encyclopedia on its start pages.
  void _howToPlay() => CodexWindow.open(_dialogContext, state: ref.read(gameStateProvider));

  /// Where the settler autopilot takes the current player's settlers, for the map.
  List<SettlerSite> _settlerSites(GameState state) {
    final settlers = ref.watch(settlerAutopilotProvider);
    return [
      for (final u in state.units)
        // (the kind first: most units are no settlers, and telling owners apart takes longer)
        if (u.type == UnitType.settler && u.ownerID == state.currentPlayerId)
          if (settlers.goalOf(u) case final goal?)
            SettlerSite(
                goal,
                switch (SettlerRunner.numberOf(state, u)) {
                  final n? => context.t('settlerAutopilot:mapSiteNumbered', args: {'number': n}),
                  null => context.t('settlerAutopilot:mapSite'),
                }),
    ];
  }

  // ---- rally points ----------------------------------------------------------------

  final _rallyRoutes = TravelRoutes();

  /// The own buildings of the current, human player with a rally point, and the one being picked, as flags: one per tile,
  /// with the names of the buildings that share it.
  List<RallyFlag> _rallyFlags(GameState state) {
    if (!state.isCurrentPlayerHuman) return const [];
    final names = <Position, List<String>>{};
    final points = ref.read(rallyProvider).points;
    // (no flag without a point or one being picked, and there are thousands of buildings)
    if (points.isEmpty && ref.read(rallyPickProvider) == null) return const [];
    for (final b in state.buildings) {
      if (b.ownerID != state.currentPlayerId) continue;
      final at = points[b.id];
      if (at != null) (names[at] ??= []).add(rallyName(context, state, b));
    }
    final pick = ref.read(rallyPickProvider);
    final mine = pick != null && state.buildings.any((b) => b.id == pick.buildingId && b.ownerID == state.currentPlayerId);
    final draft = mine ? pick.at : null;
    if (draft != null) names.putIfAbsent(draft, () => []);
    return [for (final e in names.entries) RallyFlag(e.key, e.value.toSet().join(' · '))];
  }

  /// The way from the selected (or picking) building to its point (or the chosen tile).
  List<Position> _rallyPath(GameState state, ResolvedSelection selection) {
    final pick = ref.read(rallyPickProvider);
    final building = pick == null ? selection.selectedBuilding : state.buildings.where((b) => b.id == pick.buildingId).firstOrNull;
    if (building == null || building.ownerID != state.currentPlayerId) return const [];
    final goal = pick?.at ?? ref.read(rallyProvider).pointOf(building.id);
    final known = _known(state);
    final probe = RallyRunner.probeFor(known, building);
    if (goal == null || probe == null) return const [];
    final route = AutoTravelService.plannedRoute(known, probe, goal, _rallyRoutes);
    return route == null ? const [] : [probe.position, ...route.tiles];
  }

  /// While a rally point is picked: the tapped tile is the choice (or the player hears why it cannot be).
  bool _rallyTapped(Position position) {
    final pick = ref.read(rallyPickProvider);
    if (pick == null) return false;
    final state = ref.read(gameStateProvider);
    final building = state.buildings.where((b) => b.id == pick.buildingId).firstOrNull;
    if (building == null || building.ownerID != state.currentPlayerId) {
      ref.read(rallyPickProvider.notifier).state = null;
      return false;
    }
    final refused = RallyRunner.check(_known(state), building, position);
    if (refused != null) {
      _say(rallyRefusalText(context, refused));
      return true;
    }
    ref.read(rallyPickProvider.notifier).state = pick.copyWith(at: position);
    return true;
  }

  /// The bar of the tile choice the player is in the middle of (null: none). In the order in which a tap on the map asks
  /// them, so that the bar speaks of what the tap will do.
  Widget? _pickBar(GameState state, ResolvedSelection selection) {
    final rally = _rallyPickCard(state);
    if (rally != null) return rally;
    final plan = ref.watch(planSitePickProvider);
    if (plan != null) {
      return MapPickBar(
          icon: Icons.location_city_rounded,
          text: context.t('planPanel:tapCityTile', args: {'name': plan.type.nameIn(context)}),
          onCancel: () => ref.read(planSitePickProvider.notifier).state = null);
    }
    // (another unit selected ends it: that is noticed here, before the bar is shown)
    final water = _waterPick;
    if (water != null && _waterPickTargets(state, selection) != null) {
      return MapPickBar(
          icon: Icons.water_rounded,
          text: context.t('gameScreenArmy:tapWaterTile', args: {
            'what': water.$2 == BuildingType.dam ? context.t('gameScreenArmy:dam') : context.t('gameScreenArmy:seaBarrier')
          }),
          onCancel: () => setState(() => _waterPick = null));
    }
    final march = _marchPick;
    if (march != null) {
      return MapPickBar(
          icon: Icons.east,
          text: context.t('gameScreenArmy:tapWhere', count: march.length),
          onCancel: () => setState(() => _marchPick = null));
    }
    if (_airPickBar(state) case final bar?) return bar;
    // "Send to…" (after a first tap of a builder its sheet asks what to build instead).
    final picked = ref.watch(travelPickProvider);
    final unit = picked == null || ref.watch(sendBuildDraftProvider) != null ? null : GameState.unitById(state.units, picked);
    if (unit == null || unit.ownerID != state.currentPlayerId || !state.isCurrentPlayerHuman) return null;
    final site = _sitePick(state);
    return MapPickBar(
        icon: Icons.touch_app,
        text: site != null
            ? context.t('gameScreen:tapCityTile', args: {'name': site.nameIn(context)})
            : context.t('travelButton:tapDestination', args: {'name': unitNameIn(context, state, unit)}),
        onCancel: () {
          ref.read(travelPickProvider.notifier).state = null;
          ref.read(buildSitePickProvider.notifier).state = null;
        });
  }

  /// What the map marks red: the targets of an air strike that waits, else what the selected unit could attack.
  Set<Position> _attackTargets(GameState state, ResolvedSelection selection) {
    if (_group case final group? when selection.selectedUnitId == group.leadId) {
      return CombatPreview.targetsOfAll(state, _groupUnits(state, group)).toSet();
    }
    final draft = ref.read(airDraftProvider);
    if (draft != null && draft.order == AirOrder.attack && draft.flyers(state) != null) {
      return draft.targets(_known(state)).toSet();
    }
    return selection.selectedUnit == null ? const {} : CombatPreview.targets(state, selection.selectedUnit!);
  }

  /// Shows [flights] over the map; not at all where motion is to be reduced.
  void _fly(List<AirFlightRecord> flights) {
    if (flights.isEmpty || !mounted || MediaQuery.disableAnimationsOf(context)) return;
    setState(() => _flying = flights);
  }

  /// While an order of aircraft waits for its target, and then for the confirm button: the bar says what to tap; a
  /// relocation confirms in it, a flight in its preview card.
  Widget? _airPickBar(GameState state) {
    final draft = ref.watch(airDraftProvider);
    if (draft == null || draft.flyers(state) == null || !state.isCurrentPlayerHuman) return null;
    void close() => ref.read(airDraftProvider.notifier).state = null;
    void send() {
      final command = draft.command(_known(ref.read(gameStateProvider)));
      close();
      if (command == null) return;
      final flown = ref.read(gameStateProvider).events.airFlights;
      final r = ref.read(gameControllerProvider).dispatch(command);
      if (!r.ok && r.error != null) _say(actionErrorText(r.error!));
      _fly(AirFlightsOverlay.since(flown, ref.read(gameStateProvider).events.airFlights, ref.read(gameStateProvider).turn));
    }

    if (draft.picking) return _airLiftBar(_known(state), draft, close);
    final chosen = draft.target != null;
    final relocates = draft.order == AirOrder.relocate;
    if (chosen && !relocates) {
      return AirPreviewCard(
          known: _known(state),
          draft: draft,
          onConfirm: send,
          onClose: close,
          onEscorts: (count) => ref.read(airDraftProvider.notifier).state = draft.withEscorts(count));
    }
    final String text;
    if (chosen) {
      text = context.t(
          AirBases.airfieldAt(state, draft.playerId, draft.target!) != null
              ? 'air:relocateToAirfield'
              : 'air:relocateToCarrier',
          count: draft.unitIds.length);
    } else if (relocates) {
      text = context.t(draft.targets(state).isEmpty ? 'air:noBase' : 'air:pickBase');
    } else if (draft.order == AirOrder.jump) {
      text = context.t('air:pickLanding', args: {'radius': draft.radius(state)});
    } else if (draft.order == AirOrder.airlift) {
      text = context.t('air:pickDrop');
    } else {
      final none = draft.order == AirOrder.attack && draft.targets(_known(state)).isEmpty;
      text = context.t(none ? 'air:noTarget' : 'air:pickTile');
    }
    return MapPickBar(
        icon: Icons.flight,
        text: text,
        confirm: chosen ? context.t('air:confirm.${draft.order.name}') : null,
        onConfirm: chosen ? send : null,
        onCancel: close,
        cross: true);
  }

  /// The first step of an airlift: whom to take. The units of the tapped tile stand in the bar to be chosen.
  Widget _airLiftBar(GameState known, AirDraft draft, VoidCallback close) {
    final liftable = draft.liftable(known);
    final seats = draft.seats(known);
    void set(AirDraft next) => ref.read(airDraftProvider.notifier).state = next;
    final here = draft.liftAt == null ? const <Unit>[] : [for (final u in liftable) if (u.position == draft.liftAt) u];
    return AirLiftBar(
        here: here,
        chosen: draft.passengers,
        seats: seats,
        none: liftable.isEmpty,
        onToggle: (id) => set(draft.withPassengers(draft.passengers.contains(id)
            ? [for (final p in draft.passengers) if (p != id) p]
            : [...draft.passengers, id])),
        onNext: draft.passengers.isEmpty ? null : () => set(draft.withAllAboard()),
        onCancel: close);
  }

  /// A tap on the map while an order of aircraft waits: a tile it can go to becomes its target, any other says why not
  /// (only ✕ closes the order). False when nothing waits.
  bool _airTargetTapped(Position position) {
    final draft = ref.read(airDraftProvider);
    if (draft == null) return false;
    final state = ref.read(gameStateProvider);
    final squad = draft.flyers(state);
    if (squad == null) {
      ref.read(airDraftProvider.notifier).state = null;
      return false;
    }
    final known = _known(state);
    void aim() => ref.read(airDraftProvider.notifier).state = draft.aimedAt(position);
    if (draft.picking) {
      // One unit there is taken (or put back) at once; of several the player chooses in the bar.
      final here = [for (final u in draft.liftable(known)) if (u.position == position) u.id];
      var taken = draft.passengers;
      if (taken.isNotEmpty && !here.any(taken.contains)) {
        // (they stand on one tile: another tile starts anew)
        taken = const [];
      }
      if (here.length == 1) taken = taken.contains(here.first) ? const [] : here;
      if (here.isNotEmpty) ref.read(airDraftProvider.notifier).state = draft.lookingAt(position).withPassengers(taken);
    } else if (draft.order != AirOrder.relocate) {
      final result = draft.preview(known, position)?.$1;
      if (result == null) return true;
      if (result.ok) {
        aim();
      } else if (result.error != null) {
        _say(actionErrorText(result.error!));
      }
    } else if (draft.targets(state).contains(position)) {
      aim();
    } else if (position != draft.base && AirBases.hasBaseAt(state, draft.playerId, position)) {
      // An own base that cannot take them says why.
      final full = AirBases.freeSeatsAt(state, draft.playerId, position) < squad.length;
      final error = full
          ? (AirBases.airfieldAt(state, draft.playerId, position) != null
              ? ActionError.airfieldFull
              : ActionError.carrierFull)
          : squad.map((u) => AirOrders.cannotRelocate(state, u, position)).nonNulls.firstOrNull;
      if (error != null) _say(actionErrorText(error));
    }
    return true;
  }

  /// The aircraft of the selected base, for its card (null: the selection is no own base or aircraft on one).
  Widget Function(VoidCallback showTiles)? _hangar(GameState state, ResolvedSelection selection) {
    if (!state.isCurrentPlayerHuman) return null;
    final me = state.currentPlayerId;
    final building = selection.selectedBuilding, unit = selection.selectedUnit;
    Position? base;
    if (unit != null) {
      if (unit.ownerID == me && (unit.spec.hangar > 0 || AirBases.isBased(unit))) base = unit.position;
    } else if (building != null && building.ownerID == me && building.type == BuildingType.airfield) {
      base = building.position;
    }
    if (base == null || !AirBases.hasBaseAt(state, me, base)) return null;
    final at = base;
    final trains = building != null &&
        unit == null &&
        AirBases.freeSeatsAt(state, me, at) > 0;
    final carrier = AirBases.carrierAt(state, me, at);
    return (showTiles) => HangarSection(
      key: ValueKey('hangar-$at'),
      state: state,
      base: at,
      onBuild: trains ? showTiles : null,
      initialType: unit != null && AirBases.isBased(unit) ? unit.type : null,
      exploring: {
        for (final u in AirBases.aircraftAt(state, me, at))
          if (ref.read(autoHarvestProvider).orderOf(u.id)?.isExplore ?? false) u.id,
      },
      onOrder: (order, ids) {
        ref.read(airDraftProvider.notifier).state =
            AirDraft(playerId: me, order: order, unitIds: ids, base: at);
      },
      onUnit: ref.read(gameControllerProvider).selectUnit,
      // (also without moves left: the way then begins next round)
      onMove: carrier == null
          ? null
          : () {
              ref.read(gameControllerProvider).selectUnit(carrier.id);
              ref.read(travelPickProvider.notifier).state = carrier.id;
            },
    );
  }

  static bool _hasParked(GameState state) => state.units.any((u) =>
      u.ownerID == state.currentPlayerId && AirBases.isBased(u) && AirBases.hasBaseAt(state, u.ownerID, u.position));

  Widget? _rallyPickCard(GameState state) {
    final pick = ref.watch(rallyPickProvider);
    if (pick == null) return null;
    final building = state.buildings.where((b) => b.id == pick.buildingId).firstOrNull;
    if (building == null || !state.isCurrentPlayerHuman || building.ownerID != state.currentPlayerId) return null;
    int? turns;
    final known = _known(state);
    final probe = RallyRunner.probeFor(known, building);
    if (pick.at != null && probe != null) turns = AutoTravelService.plannedRoute(known, probe, pick.at!, _rallyRoutes)?.turns;
    return RallyPickCard(state: state, building: building, pick: pick, turns: turns);
  }

  Widget? _rallyRow(GameState state, Building? building) =>
      building != null &&
              state.isCurrentPlayerHuman &&
              building.ownerID == state.currentPlayerId &&
              RallyRunner.offers(building)
          ? RallyButton(key: ValueKey('rally-${building.id}'), state: state, building: building)
          : null;

  Widget? _rallyBanner(GameState state, Unit? unit) => unit != null &&
          unit.ownerID == state.currentPlayerId &&
          ref.watch(autoHarvestProvider).isWaitingAtRally(unit.id)
      ? RallyWaitingBanner(unit: unit)
      : null;

  /// The chips of a tile with a rally point or with waiting units: to the building of the point, and "Release all".
  List<TileStripItem> _rallyChips(GameState state, Position at) {
    if (!state.isCurrentPlayerHuman) return const [];
    final harvest = ref.read(autoHarvestProvider);
    final points = ref.read(rallyProvider).points;
    final building = state.buildings
        .where((b) => b.ownerID == state.currentPlayerId && points[b.id] == at && b.position != at)
        .firstOrNull;
    final waiting = [
      for (final u in state.units)
        if (u.ownerID == state.currentPlayerId && u.position == at && harvest.isWaitingAtRally(u.id)) u.id,
    ];
    return [
      if (waiting.length > 1)
        TileStripItem(
          key: const ValueKey('strip-releaseAll'),
          icon: const Icon(Icons.outlined_flag_rounded, color: HudStyle.gold),
          label: context.t('rally:releaseAll', args: {'count': waiting.length}),
          onTap: () => harvest.endRally(waiting),
        ),
      if (building != null)
        TileStripItem(
          key: const ValueKey('strip-rally'),
          icon: const Icon(Icons.flag_rounded, color: HudStyle.gold),
          label: context.t('rally:title'),
          onTap: () {
            setState(() => _troop = null);
            ref.read(gameControllerProvider).selectBuilding(building.id);
            _lookAtSelected(building.position);
          },
        ),
    ];
  }

  /// New units set off for their rally points: a short note with "Keep here".
  void _announceRallyDeparture(RallyDeparture d) {
    if (!mounted) return;
    final when = d.turns == null ? '' : context.t('rally:when', args: {'turns': context.t('rally:turns', count: d.turns!)});
    final text = d.unitIds.length == 1 && d.type != null
        ? context.t('rally:trainedOne', args: {'name': d.type!.nameIn(context), 'when': when})
        : context.t('rally:trainedMany', args: {'count': d.unitIds.length});
    final harvest = ref.read(autoHarvestProvider);
    ScaffoldMessenger.maybeOf(_dialogContext)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 4),
        content: Text(text),
        action: SnackBarAction(label: context.t('rally:keepHere'), onPressed: () => harvest.endRally(d.unitIds)),
      ));
  }

  /// "Next turn" on "Found city" for a settler the autopilot has brought to its site.
  String? _settlerFoundNote(Unit? unit) {
    if (unit == null || unit.type != UnitType.settler) return null;
    final settlers = ref.watch(settlerAutopilotProvider);
    return settlers.isLookingAfter(unit) && settlers.goalOf(unit) == unit.position
        ? context.t('settlerAutopilot:nextTurnFound')
        : null;
  }

  /// Instead of "use Send to…" on a settler the autopilot walks: that would take it away from it.
  String? _settlerNote(GameState state, Unit? unit) {
    if (unit == null || unit.type != UnitType.settler) return null;
    final settlers = ref.watch(settlerAutopilotProvider);
    if (!settlers.isLookingAfter(unit) || unit.ownerID != state.currentPlayerId) return null;
    return context.t(settlers.goalOf(unit) == unit.position ? 'settlerAutopilot:panelNoteArrived' : 'settlerAutopilot:panelNote');
  }

  /// What the map shows and where its taps go.
  /// The units and buildings the map shows, mine and the others'.
  final _ownUnits = _Filtered<Unit>((u, me) => u.ownerID == me);
  final _ownBuildings = _Filtered<Building>((b, me) => b.ownerID == me);
  final _enemyUnits = _Filtered<Unit>((u, me) => u.ownerID != me);
  final _enemyBuildings = _Filtered<Building>((b, me) => b.ownerID != me);

  /// The names on the map: the places the mission names and the cities the player knows of.
  List<PlaceSign> _signs(GameState state) {
    final places = PlaceSigns.of(state, (mission, place) => context.t('campaign:$mission.place.$place', fallback: ''),
        explored: _explored.contains);
    return [...places, ...PlaceSigns.cities(state, _known(state).buildings, state.currentPlayerId, places: places)];
  }

  /// While "Send to…" asks where to: the own ships [unit] can walk to and board in this turn, lit like the land it reaches.
  List<Position> _shipsToBoard(GameState state, Unit unit) {
    if (ref.watch(travelPickProvider) != unit.id || _sitePick(state) != null || !unit.canAct) return const [];
    final known = _known(state);
    // Only ships near enough to be boarded this turn are asked for a way: the screen asks at every rebuild, and a search
    // for a ship across the sea floods the map.
    final near = MovementRules.maxReach(state, unit) + 1;
    return [
      for (final ship in state.units)
        if (ship.isNaval &&
            unit.position.manhattanDistance(ship.position) <= near &&
            ship.ownerID == unit.ownerID &&
            NavalRules.capacity(ship.type) > 0 &&
            AutoTravelService.hasRoom(state, ship) &&
            AutoTravelService.check(state, unit, ship.position) == null &&
            AutoTravelService.boardingTurns(known, unit, ship) == 0)
          ship.position,
    ];
  }

  /// A tap, with a passenger selected, on a tile it cannot step off to: the player hears why. A tap on an own unit or
  /// building stays what it was.
  bool _noteLanding(Position position) {
    final state = ref.read(gameStateProvider);
    final unit = ref.read(resolvedSelectionProvider).selectedUnit;
    if (unit == null || unit.ownerID != state.currentPlayerId || !state.isEmbarked(unit.id)) return false;
    if (MovementRules.validMoves(state, unit).contains(position)) return false;
    if (state.units.any((u) => u.position == position && u.ownerID == unit.ownerID) ||
        state.buildings.any((b) => b.position == position && b.ownerID == unit.ownerID)) {
      return false;
    }
    var error = NavalRules.disembark(state, unit.ownerID, unit.id, position).error;
    // For a unit that drops farther than the next tile, "not next to it" would be wrong: it is out of range.
    if (unit.spec.dropRange > 1 && (error == null || error == ActionError.notAdjacent)) error = ActionError.outOfRange;
    if (error == null) return false;
    _say(actionErrorText(error));
    return true;
  }

  MapDescription _gameMap(GameState gameState, ResolvedSelection selection) {
    // While a water tile is picked, those tiles are lit instead of the moves.
    final water = _waterPickTargets(gameState, selection);
    // (an order whose aircraft are gone, or of another player, lights nothing)
    final draft = ref.watch(airDraftProvider);
    final order = draft?.flyers(gameState) == null ? null : draft;
    final moves = (order == null
            ? null
            : switch (order.order) {
                AirOrder.relocate => order.targets(gameState),
                AirOrder.airlift when order.picking => order.targets(_known(gameState)),
                AirOrder.jump when order.target != null => order.landing(_known(gameState), order.target!),
                _ => const <Position>[],
              }) ??
        water ??
        (selection.selectedUnit != null
            ? [...MovementRules.validMoves(gameState, selection.selectedUnit!), ..._shipsToBoard(gameState, selection.selectedUnit!)]
            : <Position>[]);
    final (ownUnits, ownBases) =
        AirBaseView.split(gameState, _ownUnits.of(gameState.units, gameState.currentPlayerId), own: true);
    final (enemyUnits, enemyBases) =
        AirBaseView.split(gameState, _enemyUnits.of(_known(gameState).units, gameState.currentPlayerId), own: false);
    return MapDescription(
      patrolAreas: AirBaseView.patrolAreas(_known(gameState), gameState.currentPlayerId),
      airBases: order?.order == AirOrder.relocate
          ? AirBaseView.seats(
              gameState, [...ownBases, ...enemyBases], order!.flyers(gameState)!, context.t('air:full'))
          : [...ownBases, ...enemyBases],
      flight: order != null && order.radius(gameState) > 0 ? (order.base, order.radius(gameState)) : null,
      eras: BuildingEras.current = BuildingEras.of(gameState),
      controller: _gameMapController,
      map: gameState.map,
      units: ownUnits,
      buildings: _ownBuildings.of(gameState.buildings, gameState.currentPlayerId),
      cameraPosition: gameState.cameraPosition,
      explored: _explored,
      rallyFlags: _rallyFlags(gameState),
      arrivals: Coming.of(gameState),
      goalAreas: PartNews.goalAreas(gameState),
      signs: _signs(gameState),
      unitName: (type, units) => nameOfUnits(context, gameState, type, units, count: units.length),
      named: WaitingUnit.named(gameState,
          (mission, tag, count) => context.t('campaign:$mission.unit.$tag', count: count, fallback: '')),
      waiting: WaitingUnit.of(gameState, nameOf: (mission, trigger) => context.t('campaign:$mission.waiting.$trigger', fallback: '')),
      rallyPath: _rallyPath(gameState, selection),
      airAim: order?.order == AirOrder.attack ? null : order?.target,
      travelDestinations: [
        // (the target of an air strike carries a flag besides the red crosshair; others have the light crosshair)
        if (order?.order == AirOrder.attack) ?order?.target,
        for (final e in ref.read(autoHarvestProvider).orders.entries)
          // (a way to a rally point ends at the rally flag)
          if (e.value.isTravel && !e.value.rally && gameState.units.any((u) => u.id == e.key && u.ownerID == gameState.currentPlayerId))
            e.value.destination!,
        if (_draftRoute(gameState) case final route?) route.goal,
        if (_marchDraftRoute(gameState) case final route?) route.goal,
      ],
      // The planned way of the selected unit when it is travelling, or of
      // the unit about to be sent.
      travelRoutes: [
        if (_draftRoute(gameState) case final route?)
          route
        else if (_marchDraftRoute(gameState) case final route?)
          route
        else if (selection.selectedUnit case final unit? when unit.ownerID == gameState.currentPlayerId)
          ?ref.read(autoHarvestProvider).travelRoute(gameState, unit) ??
              ref.read(settlerAutopilotProvider).routeOf(gameState, unit),
      ],
      selectedUnitId: selection.selectedUnitId,
      picksTile: ref.watch(travelPickProvider) != null ||
          ref.watch(sendBuildDraftProvider) != null ||
          order != null,
      boards: _boards,
      gathers: _gathers,
      onTapAt: _noteBlockedShip,
      selectedBuildingId: selection.selectedBuildingId,
      // A selected troop's tile is outlined: the whole troop, not one figure.
      selectedTilePosition: _troop?.at ?? (_group != null ? selection.selectedUnit?.position : selection.selectedTilePosition),
      gather: _gatherMarks(gameState, selection),
      // Wenn eine Einheit ausgewählt ist, übergebe die gültigen Bewegungspositionen
      // (a group moves as a whole: the single moves of its lead would say nothing)
      validMovePositions: _group != null ? const [] : moves,
      founding: FoundingView.of(gameState, _known(gameState), selection.selectedUnit, reach: moves),
      exploreMarks: ExploreMark.of(gameState, ref.read(autoHarvestProvider)),
      settlerSites: _settlerSites(gameState),
      eventMarks: EventMarks.withBattle(EventMarks.of(gameState, gameState.currentPlayerId),
          general: _generalAt(gameState), spot: _spot),
      territoryOn: ref.watch(territoryLayerProvider),
      onTerritory: () => ref.read(territoryLayerProvider.notifier).update((on) => !on),
      onOverview: _openWorldMap,
      mines: gameState
          .visibleMines(gameState.currentPlayerId)
          .keys
          .map(GameState.mineKeyPosition)
          .toList(),
      onNearWaiting: (place) => _nearWaiting = place,
      onTileTap: (position) {
        final near = _nearWaiting;
        _nearWaiting = null;
        if (_airTargetTapped(position)) return;
        if (_rallyTapped(position)) return;
        if (_planSiteTapped(position)) return;
        if (_orphanTapped(position)) return;
        if (_buildOnPickedWater(position)) return;
        if (_pickMarchTarget(position)) return;
        if (_sendPickedUnitTo(position)) return;
        if (_gatherTap(position) || _orderGroup(position)) return;
        if (_offerNuclearLaunch(position)) return;
        if (_crossBorderTapped(position)) return;
        if (_orderTroop(position)) return;
        if (_keepTroopOnMiss(position)) return;
        if (_openVerdict(position)) return;
        // With something selected the tap is for it (a move, a strike).
        if (selection.selectedUnit == null && _troop == null && _arrivalTapped(position)) return;
        if (selection.selectedUnit == null && _troop == null && _waitingTapped(near ?? position)) return;
        if (_noteLanding(position)) return;
        ref.read(gameControllerProvider).selectTile(position);
      },
      onUnitTap: (unitId) {
        final at = GameState.unitById(gameState.units, unitId)?.position;
        if (at != null && (_airTargetTapped(at) || _rallyTapped(at))) return;
        if (at != null && (_buildOnPickedWater(at) || _pickMarchTarget(at) || _sendPickedUnitTo(at))) return;
        if (at != null && (_gatherTap(at) || _orderGroup(at))) return;
        if (at != null && _openVerdict(at)) return;
        ref.read(gameControllerProvider).selectUnit(unitId);
      },
      onBuildingTap: (buildingId) {
        final at = gameState.buildings.where((b) => b.id == buildingId).firstOrNull?.position;
        if (at != null && (_airTargetTapped(at) || _rallyTapped(at))) return;
        if (at != null && (_buildOnPickedWater(at) || _pickMarchTarget(at) || _sendPickedUnitTo(at))) return;
        if (at != null && (_gatherTap(at) || _orderGroup(at))) return;
        if (at != null && _openVerdict(at)) return;
        ref.read(gameControllerProvider).selectBuilding(buildingId);
      },
      // Everything that belongs to another player is drawn as an opponent
      // With fog of war: only what the player sees now, and the buildings it
      // remembers (faded where it does not see now).
      enemyUnits: enemyUnits,
      enemyBuildings: _enemyBuildings.of(_known(gameState).buildings, gameState.currentPlayerId),
      inSight: _inSight(gameState),
    );
  }

  /// A tap on something the selected unit can attack opens the card of that attack; only the card's button attacks
  /// (a tap twice on the same target keeps the card).
  bool _openVerdict(Position position) {
    final state = ref.read(gameStateProvider);
    final unit = ref.read(resolvedSelectionProvider).selectedUnit;
    if (unit == null || unit.ownerID != state.currentPlayerId || unit.spec.nuclearBlast) return false;
    if (!CombatPreview.targets(state, unit).contains(position)) return false;
    // (a march that still asks is taken back: the card would not show beside it)
    if (_march != null) {
      setState(() => _march = null);
      _draftRoutes.clear();
      _blueprintRoutes.clear();
    }
    _verdictAt.value = position;
    return true;
  }

  bool _offerNuclearLaunch(Position target) {
    final unit = ref.read(resolvedSelectionProvider).selectedUnit;
    final state = ref.read(gameStateProvider);
    if (unit == null || !unit.spec.nuclearBlast ||
        unit.ownerID != state.currentPlayerId ||
        !CombatRules.canAttack(state, unit, target)) {
      return false;
    }
    _confirmNuclearLaunch(state, unit, target);
    return true;
  }

  Future<void> _confirmNuclearLaunch(GameState state, Unit unit, Position target) async {
    final confirmed = await NuclearLaunchDialog.show(_dialogContext, target);
    if (!mounted || !confirmed) return;
    final current = ref.read(gameStateProvider);
    if (current.currentPlayerId != unit.ownerID || current.turn != state.turn) return;
    final ok = ref.read(gameControllerProvider).attackTarget(unit.id, target);
    if (ok) _say(context.t('gameScreen:nuclearLaunched'));
  }

  // Troops (3D) ---------------------------------------------------------------

  /// The selected troop, if its leading unit is still the selected one in the
  /// same turn (any other selection, a new turn or another player ends it).
  Troop? _activeTroop(GameState state, ResolvedSelection selection) {
    final focus = _troop;
    if (focus == null) return null;
    final troop = Troop.of(state, focus.at, focus.type, state.currentPlayerId);
    final valid = selection.selectedUnitId == focus.leadId &&
        focus.turn == state.turn &&
        focus.player == state.currentPlayerId &&
        troop.size > 1 &&
        troop.units.any((u) => u.id == focus.leadId);
    if (!valid) {
      // Forgotten for good: selecting the same unit later is not the troop.
      // (Read first in build, so the fields can be cleared here directly.)
      _troop = null;
      _troopAttack = null;
      _troopMove = null;
      _marchAside = null;
      _marchAsideFor = null;
      return null;
    }
    return troop;
  }

  /// Selects all my units of [type] on [at] (the map asks for it). Tapping
  /// the selected troop again keeps how many go.
  void _selectTroop(Position at, UnitType type) {
    // (picked from a list or the map: that is the selection, not a group that happens to share its lead)
    if (_group != null) setState(_dropGroup);
    final state = ref.read(gameStateProvider);
    final troop = Troop.of(state, at, type, state.currentPlayerId);
    final controller = ref.read(gameControllerProvider);
    final lead = troop.lead;
    // Aircraft on their base have no troop card: one of them is selected, and the base's hangar shows.
    if (lead == null ||
        troop.size == 1 ||
        !lead.isCombatUnit ||
        lead.spec.nuclearBlast ||
        AirBaseView.parked(state).contains(lead.id)) {
      // One unit (or only units on board a ship): select it as before.
      // Workers are given their orders one by one: the first that can still
      // act is selected, the strip over the panel steps on to the others.
      final one = lead ?? state.units.where((u) => u.position == at && u.type == type).firstOrNull;
      if (_troop != null || _march != null || _marchAside != null) {
        setState(() {
          _troop = null;
          _march = null;
          _marchAside = null;
          _marchAsideFor = null;
        });
      }
      if (one != null) controller.selectUnit(one.id);
      return;
    }
    final same = _troop;
    final keep = same != null && same.at == at && same.type == type ? same.count : null;
    setState(() {
      _troop = _TroopFocus(at, type, lead.id, keep, state.turn, state.currentPlayerId);
      _troopAttack = null;
      _troopMove = null;
      _march = null;
      if (same == null || same.at != at || same.type != type) {
        _marchAside = null;
        _marchAsideFor = null;
      }
    });
    controller.selectUnit(lead.id);
  }

  /// [panel] with the strip of my other things on the selected tile over
  /// it (the city, the other kinds of units, the next one of the selected
  /// kind), or [panel] alone when there is nothing else there.
  Widget _withTileStrip(GameState state, ResolvedSelection selection, Widget panel) {
    final items = tileStripItems(
      state,
      selection,
      onUnit: (id) => ref.read(gameControllerProvider).selectUnit(id),
      onBuilding: (id) => ref.read(gameControllerProvider).selectBuilding(id),
      onKind: _selectTroop,
      context: context,
    );
    final at = selection.selectedUnit?.position ?? selection.selectedBuilding?.position;
    // Sideways on a phone the aircraft of a base need the height the chips would take.
    // (only where it is this tight: elsewhere the chips stay, they are the way to the others on the tile)
    final low = MediaQuery.sizeOf(context).height < 360 &&
        MediaQuery.textScalerOf(context).scale(10) > 15 &&
        _hangar(state, selection) != null;
    final all = low ? <TileStripItem>[] : [...items, if (at != null) ..._rallyChips(state, at)];
    if (all.isNotEmpty) return PanelWithStrip(strip: TileStrip3D(items: all), panel: panel);
    return PanelWithStrip(strip: firstCityHint(state, selection), panel: panel);
  }

  /// Every wall of the row the selected wall belongs to goes up one level.
  void _upgradeWallRow(GameState state, ResolvedSelection selection) {
    final wall = selection.selectedBuilding;
    if (wall == null) return;
    final controller = ref.read(gameControllerProvider);
    final chain = WallChain.of(state, state.currentPlayerId, wall);
    final done = chain.upgradeAll(state.currentPlayerId, controller.dispatch);
    if (done > 0) {
      _say(context.t('gameScreen:wallsUpgraded', count: done));
    }
  }

  /// The settler founds a city at [at]; the new city is selected at once, so
  /// what to do next (train units) is right there.
  void _foundCity(Position? at) {
    final controller = ref.read(gameControllerProvider);
    if (!controller.foundCity() || at == null) return;
    final city = ref.read(gameStateProvider).getBuildingAt(at);
    if (city != null && city.type == BuildingType.cityCenter) controller.selectBuilding(city.id);
  }

  /// B: founds a city with the selected settler, as the panel's button does.
  void _foundCityByKey() {
    final state = ref.read(gameStateProvider);
    final unit = ref.read(resolvedSelectionProvider).selectedUnit;
    if (!state.isCurrentPlayerHuman || ref.read(turnRunningProvider)) return;
    if (unit is! SettlerCapable || unit!.ownerID != state.currentPlayerId) return;
    _foundCity(unit.position);
  }

  void _openWorldMap() {
    final now = ref.read(gameStateProvider);
    WorldOverview.show(_dialogContext, now, _known(now), _explored,
            factions: ref.read(factionViewProvider), onJump: (p) {
          // Near enough to see the place: far out a jump would not move an endless world.
          final controller = ref.read(gameMapControllerProvider);
          controller?.setZoom?.call(1.0);
          controller?.jumpToPosition?.call(p);
        });
  }

  /// The game (map and player) whose start the camera was taken to.
  String? _startFocused;

  /// At the start of a new game the camera goes to the player's settler and
  /// selects it (instead of an unexplored, dark map), once per game.
  void _focusStart(GameState s) {
    final key = '${s.map.seed}/${s.currentPlayerId}';
    if (_startFocused == key || s.turn != 1 || !s.isCurrentPlayerHuman || s.isGameOver) return;
    final me = s.currentPlayerId;
    _startFocused = key;
    if (s.buildings.any((b) => b.ownerID == me && b.type == BuildingType.cityCenter)) return;
    if (!s.units.any((u) => u.ownerID == me && u.type == UnitType.settler)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(gameControllerProvider).jumpToFirstSettler();
    });
  }

  /// Keeps the troop on [at] selected after an order (its lead may have
  /// changed), or ends it when nothing of it is left there.
  void _refocusTroop(Position at, UnitType type, int? count) {
    if (_group != null) setState(_dropGroup);
    final state = ref.read(gameStateProvider);
    final troop = Troop.of(state, at, type, state.currentPlayerId);
    final lead = troop.lead;
    final controller = ref.read(gameControllerProvider);
    setState(() {
      _troopAttack = null;
      _troopMove = null;
      _troop = lead == null ? null : _TroopFocus(at, type, lead.id, count, state.turn, state.currentPlayerId);
    });
    if (lead == null) {
      controller.clearSelection();
    } else {
      controller.selectUnit(lead.id);
    }
  }

  /// A tap on the map while a troop is selected: a target the troop can
  /// attack shows what the attack would do; a tile it can go to moves it
  /// there (asking first when not all can get there or my other units stand
  /// there). False when the tap is not an order for the troop.
  bool _orderTroop(Position position) {
    final state = ref.read(gameStateProvider);
    final troop = _activeTroop(state, ref.read(resolvedSelectionProvider));
    final focus = _troop;
    if (troop == null || focus == null || position == focus.at) return false;
    final chosen = troop.walkers(focus.count);
    if (chosen.isEmpty) return false;
    if (chosen.any((u) => CombatRules.canAttack(state, u, position))) {
      setState(() {
        _troopMove = null;
        _joined.clear();
        _troopAttack = TroopAttack.plan(state, chosen, position);
        _troopAttackOn = state;
      });
      // The target in the middle of the view, above the card.
      _gameMapController.jumpToPosition?.call(position);
      return true;
    }
    var movers = TroopMove.movers(state, chosen, position);
    final carrier = TroopMove.carrierAt(state, chosen, position);
    // A ship farther off: they walk there and board (those there is room for), and the card says how long that takes.
    int? rounds;
    if (carrier != null && carrier.isNaval && movers.isEmpty && _boards(position)) {
      movers = chosen.take(TroopMove.room(state, carrier)).toList();
      final known = _known(state);
      rounds = 1;
      for (final unit in movers) {
        final n = AutoTravelService.boardingTurns(known, unit, carrier) ?? 1;
        if (n > rounds!) rounds = n;
      }
    }
    // Beyond this turn's reach: a march there.
    if (movers.isEmpty) return _offerMarch(state, troop, chosen, position);
    final me = state.currentPlayerId;
    final others = Troop.allAt(state, position, me);
    final building = state.buildings.where((b) => b.position == position && b.ownerID == me).firstOrNull;
    // A large troop next to the enemy: a slip of the finger would cost much.
    final exposed = movers.length >= 10 && _nextToEnemy(_known(state), position);
    if (carrier != null || movers.length < chosen.length || others.isNotEmpty || building != null || exposed) {
      setState(() {
        _troopAttack = null;
        _troopMove = _PendingMove(position, movers.length, chosen.length, others,
            building: building?.type.nameIn(context), exposed: exposed,
            carrier: carrier, rounds: rounds);
      });
      return true;
    }
    _moveTroop(position);
    return true;
  }

  /// Whether the selected troop can be sent to board an own ship on [at] farther off than it moves: with a free place, and land
  /// beside it the troop has a way to. A troop with no move left is sent nowhere. Asked at a tap, so the way is searched only then.
  bool _boards(Position at) {
    final state = ref.read(gameStateProvider);
    final troop = _activeTroop(state, ref.read(resolvedSelectionProvider));
    final lead = troop?.walkers(_troop?.count).firstOrNull;
    if (lead == null || lead.position.manhattanDistance(at) <= 1) return false;
    final ship = AutoTravelService.shipAt(state, lead, at);
    return ship != null && TroopMove.room(state, ship) > 0 && AutoTravelService.boardingTile(_known(state), lead, ship) != null;
  }

  /// A tap, with a troop that could move selected, on an own ship it cannot board: the tap selects as always, and the player hears
  /// why nobody boards.
  void _noteBlockedShip(Position at) {
    final state = ref.read(gameStateProvider);
    final troop = _activeTroop(state, ref.read(resolvedSelectionProvider));
    final lead = troop?.walkers(_troop?.count).firstOrNull;
    if (lead == null) return;
    final ship = AutoTravelService.shipAt(state, lead, at);
    if (ship == null) return;
    if (TroopMove.room(state, ship) <= 0) {
      _troopNotice(context.t('gameScreen:shipFull'));
    } else if (AutoTravelService.boardingTile(_known(state), lead, ship) == null) {
      _troopNotice(context.t('gameScreen:shipOutOfReach'));
    }
  }

  /// Whether the sent [unit] waits for the player (an enemy, or an attack too risky).
  bool _travelAsks(GameState state, Unit? unit) {
    if (unit == null || !_travels(state, unit)) return false;
    final runner = ref.read(autoHarvestProvider);
    if (runner.orderOf(unit.id)?.destination == null) return false;
    return runner.travelRisky(state, unit) || runner.travelWaitsFor(state, unit) != null;
  }

  /// Whether an opponent at war with me stands on a tile next to [p].
  static bool _nextToEnemy(GameState state, Position p) {
    final me = state.currentPlayerId;
    bool near(Position q) => (q.x - p.x).abs() <= 1 && (q.y - p.y).abs() <= 1;
    return state.units.any((u) => u.ownerID != me && near(u.position) && DiplomacyRules.atWar(state, me, u.ownerID)) ||
        state.buildings.any((b) => b.ownerID != me && near(b.position) && DiplomacyRules.atWar(state, me, b.ownerID));
  }

  /// Moves the chosen units of the troop to [to]. A part sent away leaves
  /// the rest selected where they stand; the whole troop stays selected
  /// where it went.
  int _moveTroop(Position to) {
    final state = ref.read(gameStateProvider);
    final focus = _troop;
    final troop = _activeTroop(state, ref.read(resolvedSelectionProvider));
    if (focus == null || troop == null) return 0;
    final chosen = troop.walkers(focus.count);
    final controller = ref.read(gameControllerProvider);
    final carrier = TroopMove.carrierAt(state, chosen, to);
    final movers = TroopMove.movers(state, chosen, to);
    if (carrier != null && carrier.isNaval && movers.isEmpty && focus.at.manhattanDistance(to) > 1) {
      return _sendTroopAboard(state, focus, chosen, carrier);
    }
    final moved = TroopMove.execute(state, movers, to, controller.dispatch);
    final left = Troop.of(ref.read(gameStateProvider), focus.at, focus.type, state.currentPlayerId);
    if (left.ready.isNotEmpty && moved < troop.ready.length) {
      _refocusTroop(focus.at, focus.type, null);
    } else {
      _refocusTroop(to, focus.type, null);
    }
    final taken = _capturedAt(state, ref.read(gameStateProvider), to);
    if (carrier != null && moved > 0 && ref.read(gameStateProvider).isEmbarked(movers.first.id)) {
      final stay = chosen.length - moved;
      _troopNotice([
        context.t('gameScreen:boarded', count: moved, args: {'troops': nameOfUnits(context, state, focus.type, chosen, count: moved)}),
        if (stay > 0) context.t(carrier.isNaval ? 'gameScreen:stayAshore' : 'gameScreen:stayBehind', count: stay, args: {'carrier': carrier.type.nameIn(context)}),
      ].join(' '));
    } else if (moved == 0) {
      _troopNotice(context.t('gameScreen:outOfReach', args: {'troops': nameOfUnits(context, state, focus.type, chosen, count: chosen.length)}));
    } else if (taken != null) {
      _troopNotice(context.t('gameScreen:troopsCaptured', args: {
        'moved': moved, 'troops': nameOfUnits(context, state, focus.type, chosen, count: moved), 'place': taken}), good: true);
    } else {
      _troopNotice(context.t('gameScreen:troopsMoved', args: {'moved': moved, 'troops': nameOfUnits(context, state, focus.type, chosen, count: moved)}));
    }
    return moved;
  }

  /// Sends as many of [chosen] to [ship] as it has places, to board it when they get there.
  int _sendTroopAboard(GameState state, _TroopFocus focus, List<Unit> chosen, Unit ship) {
    final runner = ref.read(autoHarvestProvider);
    var boarded = 0, heading = 0;
    var turns = 0;
    for (final unit in chosen.take(TroopMove.room(state, ship))) {
      if (runner.setTravel(unit.id, ship.position) != null) continue;
      final now = ref.read(gameStateProvider);
      final there = GameState.unitById(now.units, unit.id);
      if (there == null) continue;
      if (now.isEmbarked(unit.id)) {
        boarded++;
      } else if (runner.hasOrder(unit.id)) {
        heading++;
        final left = runner.travelTurns(now, there) ?? 0;
        if (left > turns) turns = left;
      }
    }
    _refocusTroop(focus.at, focus.type, null);
    final sent = boarded + heading;
    final stay = chosen.length - sent;
    // One notice for the stack, over those of the single units.
    ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
    _troopNotice([
      if (boarded > 0)
        context.t('gameScreen:boarded', count: boarded, args: {'troops': nameOfUnits(context, state, focus.type, chosen, count: boarded)}),
      if (heading > 0)
        context.t('gameScreen:headingAboard', count: heading, args: {
          'troops': nameOfUnits(context, state, focus.type, chosen, count: heading),
          'turns': context.t('gameScreen:turns', count: turns < 1 ? 1 : turns),
        }),
      if (sent == 0) context.t('gameScreen:shipOutOfReach'),
      if (sent > 0 && stay > 0)
        context.t('gameScreen:stayAshore', count: stay, args: {'carrier': ship.type.nameIn(context)}),
    ].join(' '));
    return sent;
  }

  /// "Computer's city" when walking onto [at] took an enemy city, else null.
  static String? _capturedAt(GameState before, GameState after, Position at) {
    final me = before.currentPlayerId;
    final was = before.buildings
        .where((b) => b.position == at && b.type == BuildingType.cityCenter && b.ownerID != me)
        .firstOrNull;
    if (was == null) return null;
    final now = after.buildings.where((b) => b.id == was.id).firstOrNull;
    if (now == null || now.ownerID != me) return null;
    final owner = playerNameIn(before, was.ownerID, orElse: tr('gameScreenExtra:theEnemy'));
    return tr('gameScreenExtra:cityOf', args: {'owner': owner});
  }

  /// Gives the attack that is shown. If the game changed since it was worked
  /// out, it is worked out again: given at once when the outcome is the
  /// same, shown again when not.
  /// The attack of the selected troop on [target] with the troops that join
  /// it (C5): the troop's units first, then each joining troop's units that
  /// reach the target, one after the other.
  TroopAttack _jointPlan(GameState state, _TroopFocus focus, Position target) {
    final troop = Troop.of(state, focus.at, focus.type, state.currentPlayerId);
    final units = [...troop.chosen(focus.count)];
    final ids = {for (final u in units) u.id};
    for (final t in TroopAttack.helpers(state, target, ids)) {
      if (!_joined.contains((t.at, t.type))) continue;
      units.addAll(TroopAttack.reaching(state, t, target, ids));
    }
    return TroopAttack.plan(state, units, target);
  }

  void _confirmTroopAttack() {
    var plan = _troopAttack;
    final focus = _troop;
    if (plan == null || focus == null) return;
    final state = ref.read(gameStateProvider);
    if (!identical(state, _troopAttackOn)) {
      final again = _jointPlan(state, focus, plan.target);
      if (!again.sameOutcome(plan)) {
        setState(() {
          _troopAttack = again;
          _troopAttackOn = state;
        });
        _troopNotice(context.t('gameScreen:situationChanged'));
        return;
      }
      plan = again;
    }
    final selected = ref.read(resolvedSelectionProvider).selectedUnit?.id;
    final done = plan.execute(ref.read(gameControllerProvider).dispatch);
    // The combat card is made from the same two states (see GameHud3D).
    final card = Clash.between(state, ref.read(gameStateProvider), selected);
    _refocusTroop(focus.at, focus.type, focus.count);
    if (done < plan.attackers.length) {
      _troopNotice(context.t('gameScreen:attackStopped', args: {'done': done, 'total': plan.attackers.length}));
    } else if (card != null && plan.toldBy(card)) {
      // The card says it all: the note would only cover the top bar. A screen reader still hears it.
      SemanticsService.sendAnnouncement(View.of(context), plan.summary, Directionality.of(context));
    } else {
      _troopNotice(plan.summary);
    }
  }

  /// A short note about a troop. It appears where every notice of the 3D map
  /// does (under the top bar, see [HudStyle.notices]), so it never covers the
  /// panel, the END TURN button or the next tile to tap.
  void _troopNotice(String text, {bool good = false}) => ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 3),
        content: Text(text, style: good ? const TextStyle(color: HudStyle.good, fontWeight: FontWeight.w600) : null)));

  /// A tap that is no order while a troop is selected: on an empty tile the
  /// troop stays selected and the player hears why nothing happened (a near
  /// miss on a crowded front should not lose the troop).
  bool _keepTroopOnMiss(Position position) {
    final state = ref.read(gameStateProvider);
    final troop = _activeTroop(state, ref.read(resolvedSelectionProvider));
    // A troop that has acted is let go by a tap anywhere.
    if (troop == null || position == troop.at || troop.walkers(null).isEmpty) return false;
    final occupied = state.units.any((u) => u.position == position) ||
        state.buildings.any((b) => b.position == position);
    if (occupied) return false;
    _troopNotice(context.t('gameScreen:outOfReach',
        args: {'troops': nameOfUnits(context, ref.read(gameStateProvider), troop.type, troop.units, count: troop.size)}));
    return true;
  }

  /// "2 Archers from (−4, 19)" for each troop that could join, and whether it does.
  /// How far a helper stands from the attacking troop, in words.
  static String _away(Position a, Position b) => switch ((a.x - b.x).abs() + (a.y - b.y).abs()) {
        0 => tr('gameScreenExtra:sameTile'),
        1 => tr('gameScreenExtra:nextTile'),
        final d => tr('gameScreenExtra:tilesAway', args: {'count': d}),
      };

  List<(String, bool)> _helperRows(GameState state, _TroopFocus focus, Position target) {
    final troop = Troop.of(state, focus.at, focus.type, state.currentPlayerId);
    final ids = {for (final u in troop.chosen(focus.count)) u.id};
    return [
      for (final t in TroopAttack.helpers(state, target, ids))
        if (TroopAttack.reaching(state, t, target, ids).length case final n)
          (tr('gameScreenExtra:troopAway', args: {'count': n, 'name': t.type.nameIn(context, count: n), 'away': _away(t.at, focus.at)}),
              _joined.contains((t.at, t.type))),
    ];
  }

  /// The troop's panel, or what its attack or move would do while one is
  /// looked at.
  Widget? _troopPanel(GameState state, Troop? troop) {
    final focus = _troop;
    if (troop == null || focus == null) return null;
    final plan = _troopAttack;
    if (plan != null) {
      final defender = plan.defender;
      return TroopAttackCard(
        key: ValueKey('troop-attack-${plan.target}'),
        attack: plan,
        type: troop.type,
        defenderName: defender == null ? context.t('gameScreen:target') : playerNameIn(state, defender),
        defenderColor: defender == null ? HudStyle.bad : _ownerColors(state).of(defender, own: false),
        onConfirm: _confirmTroopAttack,
        onCancel: () => setState(() => _troopAttack = null),
        helpers: _helperRows(state, focus, plan.target),
        onHelper: (i) {
          final list = TroopAttack.helpers(state, plan.target, {for (final u in troop.chosen(focus.count)) u.id});
          if (i >= list.length) return;
          final key = (list[i].at, list[i].type);
          setState(() {
            _joined.contains(key) ? _joined.remove(key) : _joined.add(key);
            _troopAttack = _jointPlan(state, focus, plan.target);
            _troopAttackOn = state;
          });
        },
      );
    }
    final move = _troopMove;
    if (move != null) {
      return TroopMoveCard(
        key: ValueKey('troop-move-${move.to}'),
        type: troop.type,
        kind: nameOfUnits(context, state, troop.type, troop.units, count: move.movers),
        movers: move.movers,
        chosen: move.chosen,
        there: [for (final t in move.there) (nameOfUnits(context, state, t.type, t.units, count: t.size), t.size)],
        building: move.building,
        exposed: move.exposed,
        carrier: move.carrier,
        rounds: move.rounds,
        onMove: () => _moveTroop(move.to),
        onSelectThere: move.there.isEmpty ? null : () => _selectTroop(move.to, move.there.first.type),
        onCancel: () => setState(() => _troopMove = null),
      );
    }
    if (_marchPanel(state, troop) case final marching?) return marching;
    final chips = _rallyChips(state, focus.at);
    final targets = _troopTargets(state, troop, focus);
    final card = TroopPanel3D(
      key: ValueKey('troop-${focus.at}-${focus.type}'),
      status: _attackStatus(state, troop),
      onStop: _attackStop(state, troop),
      targets: targets.length,
      onTargets: targets.isEmpty ? null : () => _orderTroop(targets.first),
      troop: troop,
      kind: nameOfUnits(context, state, troop.type, troop.units, count: troop.size),
      count: focus.count,
      onCount: (count) => setState(() => _troop = focus.withCount(count)),
      onSingle: () => setState(() => _troop = null),
      onClose: () {
        setState(() => _troop = null);
        ref.read(gameControllerProvider).clearSelection();
      },
      addAll: _addAllCount(state, ref.read(resolvedSelectionProvider)),
      onAddAll: _addAll,
      mastery: _masteryOf(state, troop.type),
      lacksBoth: ResearchTree.lacksBoth(state, state.currentPlayerId),
      onMastery: () => TechTree3D.show(_dialogContext, tab: TechTreeTab.mastery),
    );
    return chips.isEmpty ? card : PanelWithStrip(strip: TileStrip3D(items: chips), panel: card);
  }

  /// The units of the troop under an attack order.
  List<Unit> _attackersOf(Troop troop) {
    final runner = ref.watch(autoHarvestProvider);
    return [for (final u in troop.units) if (runner.orderOf(u.id)?.assault ?? false) u];
  }

  /// The attacker the troop's status shows: one that waits, if any. "Stop" goes for its attack.
  Unit _shownAttacker(GameState state, List<Unit> attackers) {
    final runner = ref.read(autoHarvestProvider);
    return attackers.where((u) => runner.travelRisky(state, u) || runner.travelWaitsFor(state, u) != null).firstOrNull ??
        attackers.first;
  }

  /// The attack order of the troop: the chip of one of its attackers (one that waits, if any). "Go anyway" goes for all who
  /// attack that building. Null: none attacks.
  Widget? _attackStatus(GameState state, Troop troop) {
    final attackers = _attackersOf(troop);
    if (attackers.isEmpty) return null;
    final shown = _shownAttacker(state, attackers);
    return TravelButton(key: ValueKey('travel-${shown.id}'), gameState: state, unit: shown);
  }

  /// "Stop" of the troop's attack: for all who attack that building. Null: none attacks.
  VoidCallback? _attackStop(GameState state, Troop troop) {
    final attackers = _attackersOf(troop);
    if (attackers.isEmpty) return null;
    final shown = _shownAttacker(state, attackers);
    return () => ref.read(autoHarvestProvider).stopTravel(shown.id);
  }

  /// What the chosen units of the troop can attack now, the nearest first.
  List<Position> _troopTargets(GameState state, Troop troop, _TroopFocus focus) =>
      CombatPreview.targetsOfAll(state, troop.chosen(focus.count)).toList()
        ..sort((a, b) => a.manhattanDistance(focus.at).compareTo(b.manhattanDistance(focus.at)));

  /// The mastery of the line [type] belongs to (null: no line, or not a 3D game).
  MasteryStatus? _masteryOf(GameState state, UnitType type) {
    final line = MasteryRules.lineOf(type);
    if (line == null || !state.isCurrentPlayerHuman) return null;
    return MasteryRules.status(state, state.currentPlayerId, line);
  }

  OwnerColors _ownerColors(GameState state) => OwnerColors.of({
        for (final u in state.units)
          if (u.ownerID != state.currentPlayerId) u.ownerID,
        for (final b in state.buildings)
          if (b.ownerID != state.currentPlayerId) b.ownerID,
      });

  /// Whether the blueprint card has room for the steps; else they stand under "Info".
  bool _stepsFit(BuildContext context) =>
      MediaQuery.sizeOf(context).height / (MediaQuery.textScalerOf(context).scale(10) / 10) >= 600;

  /// The running blueprint of [unit] over the bar (null: it has none).
  Widget? _blueprintCard(GameState state, Unit? unit, BlueprintRunner blueprints, {bool info = false}) {
    if (unit == null || !BlueprintCard.offeredFor(state, unit) || !blueprints.has(unit.id)) return null;
    final size = MediaQuery.sizeOf(context);
    return _blueprint.cardFor(state, unit,
        stopped: ref.watch(autopilotHubProvider).settings.paused,
        onResumeAll: _resumeAll,
        row: size.height < 500,
        // Sideways the steps stand beside the buttons while "Info" is open.
        strip: size.height < 500 ? info : _stepsFit(context));
  }

  /// The steps under "Info", where the card has no room for them.
  Widget? _blueprintSteps(GameState state, Unit? unit, BlueprintRunner blueprints) {
    if (unit == null || !BlueprintCard.offeredFor(state, unit) || !blueprints.has(unit.id)) return null;
    if (MediaQuery.sizeOf(context).height < 500 || _stepsFit(context)) return null;
    return _blueprint.stepsFor(state, unit);
  }

  /// "Blueprint" in the bar, while the architect has none.
  List<Widget> _blueprintButtons(GameState state, Unit? unit, BlueprintRunner blueprints) {
    if (unit == null || !BlueprintCard.offeredFor(state, unit) || blueprints.has(unit.id)) return const [];
    return [
      BarButton(
          key: const ValueKey('openBlueprint'),
          icon: Icons.edit_location_alt_outlined,
          label: context.t('blueprint:open'),
          whole: true,
          onTap: () => _blueprint.open(unit.id, state)),
    ];
  }

  /// How much wider "Blueprint" is than a usual button of the bar.
  double _blueprintButtonExtra(BuildContext context) =>
      BarButton.wholeWidthOf(context, context.t('blueprint:open')) - BarButton.widthOf(context);

  /// Whether "Send to…" is offered for [unit].
  bool _travels(GameState state, Unit? unit) => unit != null && TravelButton.offeredFor(state, unit);

  /// The standing orders for [unit] (the auto-harvest switch, auto-explore),
  /// if any is offered for it. ("Send to…" stands in the bar.)
  Widget? _autoHarvestToggle(GameState gameState, Unit? unit) {
    if (unit == null) return null;
    final harvest = AutoHarvestToggle.offeredFor(gameState, unit);
    final explore = AutoExploreButton.offeredFor(gameState, unit);
    // (no "go to the nearest site" while the autopilot does just that: it would take the settler from it)
    final site = FoundingGoButton.offeredFor(gameState, _known(gameState), unit) &&
        !ref.watch(settlerAutopilotProvider).isLookingAfter(unit);
    final settle = SettlerChip.offeredFor(gameState, ref.watch(settlerAutopilotProvider), unit);
    if (!harvest && !explore && !site && !settle) return null;
    return Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (settle) SettlerStatusLine(key: ValueKey('settler-status-${unit.id}'), gameState: gameState, unit: unit),
      if (settle) SettlerChip(key: ValueKey('settler-chip-${unit.id}'), gameState: gameState, unit: unit),
      if (site)
        FoundingGoButton(
            key: ValueKey('founding-go-${unit.id}'), gameState: gameState, known: _known(gameState), unit: unit),
      if (explore) AutoExploreButton(key: ValueKey('auto-explore-${unit.id}'), gameState: gameState, unit: unit),
      if (harvest) AutoHarvestToggle(key: ValueKey('auto-harvest-${unit.id}'), gameState: gameState, unit: unit),
    ]);
  }

  /// The city building whose city tile is picked now ("Only in a city ·
  /// pick a spot"), while "Send to…" waits for that unit's destination.
  BuildingType? _sitePick(GameState state) {
    final plan = ref.read(planSitePickProvider);
    if (plan != null) return plan.type;
    final pick = ref.read(buildSitePickProvider);
    if (pick == null || ref.read(travelPickProvider) != pick.$1) return null;
    return pick.$2;
  }

  /// "Make capital" for [city], once the player has confirmed it.
  Future<void> _moveCapital(GameState state, Building? city) async {
    if (city is! CityCenter) return;
    if (!await CapitalConfirm.ask(_dialogContext, state, city) || !mounted) return;
    final r = ref.read(gameControllerProvider).dispatch(MoveCapital(state.currentPlayerId, city.id));
    if (r.ok) _say(context.t('gameScreen:isYourCapital', args: {'name': CityArea.of(r.state).nameOf(city.id)}));
  }

  /// A tap on a grey tile of an orphaned blueprint (nothing else on it) asks what happens to it.
  bool _orphanTapped(Position position) {
    final state = ref.read(gameStateProvider);
    if (state.units.any((u) => u.position == position) || state.getBuildingAt(position) != null) return false;
    final orphan = _blueprint.orphanAt(state, position);
    if (orphan == null) return false;
    ref.read(gameControllerProvider).clearSelection();
    _blueprint.showOrphan(orphan);
    return true;
  }

  /// The name a mission gives [unit], or its kind's.
  String? _missionName(GameState state, Unit? unit) =>
      unit == null ? null : nameOfUnits(context, state, unit.type, [unit]);

  /// "Architect 2" for one of the player's architects (null: not one).
  String? _architectName(GameState state, Unit? unit, BlueprintRunner blueprints) =>
      unit != null && unit.type == UnitType.architect && unit.ownerID == state.currentPlayerId
          ? context.t('blueprint:architectName', args: {'n': blueprints.numberOf(unit)})
          : null;

  /// "Stop all" is taken back from the blueprint's card.
  void _resumeAll() {
    final hub = ref.read(autopilotHubProvider);
    hub.update(hub.settings.withPaused(false));
    final blueprints = ref.read(blueprintProvider);
    for (final id in blueprints.plans.keys.toList()) {
      blueprints.runNow(id);
    }
  }

  /// While the place of a planned building is picked: a tap on a free city
  /// tile puts the line there (or says why not). False when nothing is picked.
  bool _planSiteTapped(Position position) {
    final pick = ref.read(planSitePickProvider);
    if (pick == null) return false;
    final state = ref.read(gameStateProvider);
    final runner = ref.read(architectAutopilotProvider);
    if (!ArchitectSites.allowed(state, state.currentPlayerId, pick.type, position)) {
      _say(context.t('gameScreen:cannotGoThere', args: {'name': pick.type.nameIn(context)}));
      return true;
    }
    ref.read(planSitePickProvider.notifier).state = null;
    if (pick.jobId != null) {
      runner.setSite(pick.cityId, pick.jobId!, position);
    } else {
      runner.add(pick.cityId, pick.type, site: position);
    }
    _say(context.t('gameScreen:planned', args: {'name': pick.type.nameIn(context), 'x': position.x, 'y': position.y}));
    PlanWindow.show(_dialogContext, pick.cityId);
    return true;
  }

  void _startWaterPick(Unit? unit, BuildingType type) {
    if (unit == null) return;
    setState(() => _waterPick = (unit.id, type));
  }

  /// The tiles to choose from while a water tile is picked; null otherwise.
  /// Another selection, or nothing left to choose, ends the picking.
  List<Position>? _waterPickTargets(GameState state, ResolvedSelection selection) {
    final pick = _waterPick;
    if (pick == null) return null;
    final unit = selection.selectedUnit;
    final targets = unit == null || unit.id != pick.$1 || unit.actionsLeft < EngineeringRules.waterActionCost(pick.$2)
        ? const <Position>[]
        : ActionPanel3D.waterTargets(state, unit);
    if (targets.isEmpty) {
      _waterPick = null;
      return null;
    }
    return targets;
  }

  /// While a water tile is picked: builds there. A tap anywhere else ends
  /// the picking and counts as usual (false).
  bool _buildOnPickedWater(Position position) {
    final pick = _waterPick;
    if (pick == null) return false;
    final state = ref.read(gameStateProvider);
    final unit = GameState.unitById(state.units, pick.$1);
    final hit = unit != null && ActionPanel3D.waterTargets(state, unit).contains(position);
    setState(() => _waterPick = null);
    if (hit) ref.read(gameControllerProvider).buildOnWater(pick.$2, position);
    return hit;
  }

  /// "Only in a city · pick a spot": "Send to…" for the selected unit, with
  /// [type] to be built where the player taps (the free city tiles for it
  /// show on the map).
  void _pickSpot(Unit? unit, BuildingType type) {
    if (unit == null) return;
    ref.read(buildSitePickProvider.notifier).state = (unit.id, type);
    ref.read(travelPickProvider.notifier).state = unit.id;
  }

  /// While "Send to…" waits for a destination: sends the unit to [position]
  /// and says how long it takes (or why not). A unit that can build is not
  /// sent yet: the player first chooses what it builds there. While that is
  /// chosen, a tap moves the destination. False when nothing waits.
  bool _sendPickedUnitTo(Position position) {
    final state = ref.read(gameStateProvider);
    final draftCtl = ref.read(sendBuildDraftProvider.notifier);
    final draft = draftCtl.state;
    final pickCtl = ref.read(travelPickProvider.notifier);
    final picked = pickCtl.state;
    final unitId = draft?.unitId ?? picked;
    final unit = unitId == null ? null : GameState.unitById(state.units, unitId);
    if (unit != null) {
      // A way over land of a player at peace: the war question first, nothing is declared without a yes; with the war declared the order
      // goes on as it always does (the tap is taken again, the unit is still waiting for its destination).
      final owners = _travelOwners(state, unit, position);
      if (owners.isNotEmpty) {
        unawaited(_travelOverBorder(state, unit, position, owners, () => _sendPickedUnitTo(position)));
        return true;
      }
    }
    // (onto an own ship a builder boards too: there is nothing to build there)
    final boarding = unit != null && !AutoTravelService.canStandOn(state, unit, position) && AutoTravelService.shipAt(state, unit, position) != null;
    if (unit != null && boarding) {
      final refused = AutoTravelService.check(state, unit, position);
      if (refused != null) {
        // The destination is still waited for (and an open "what to build" sheet stays).
        _say(TravelButton.refusalText(unitNameIn(context, ref.read(gameStateProvider), unit), refused));
        return true;
      }
      ref.read(buildSitePickProvider.notifier).state = null;
      draftCtl.state = null;
      pickCtl.state = null;
      final text = TravelButton.sendTo(ref.read(autoHarvestProvider), state, unit.id, position);
      if (text != null) _say(text);
      return true;
    }
    if (unit != null && (draft != null || SendBuild.isBuilder(state, unit))) {
      final refused = AutoTravelService.check(state, unit, position);
      if (refused != null) {
        if (draft != null && position == draft.destination) return true;
        _say(TravelButton.refusalText(unitNameIn(context, ref.read(gameStateProvider), unit), refused));
        // A wrong first tap keeps waiting for the destination.
        return true;
      }
      final siteFor = _sitePick(state);
      ref.read(buildSitePickProvider.notifier).state = null;
      pickCtl.state = null;
      final options = SendBuild.options(state, unit, position);
      // The building chosen before (or of the trip being changed, or the one
      // a city tile was picked for) stays chosen where it can be built.
      final before = draft != null ? draft.build : siteFor ?? ref.read(autoHarvestProvider).orderOf(unit.id)?.build;
      final build = draft != null || before != null
          ? SendBuild.keep(unit, before, options)
          : SendBuild.preselect(unit, options);
      draftCtl.state = SendBuildDraft(unit.id, position, build);
      ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
      return true;
    }
    final text = TravelButton.sendPicked(
        ref.read(autoHarvestProvider), ref.read(travelPickProvider.notifier), ref.read(gameStateProvider), position);
    if (text == null) return false;
    _say(text);
    return true;
  }

  void _say(String text) => ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(text)));

  /// The unit about to be sent and its draft, while both are valid.
  (SendBuildDraft, Unit)? _draft(GameState state) {
    final draft = ref.read(sendBuildDraftProvider);
    if (draft == null) return null;
    final unit = GameState.unitById(state.units, draft.unitId);
    if (unit == null || unit.ownerID != state.currentPlayerId || !state.isHumanPlayer(unit.ownerID)) return null;
    return (draft, unit);
  }

  /// The way the unit about to be sent would walk (null: none).
  TravelRoute? _draftRoute(GameState state) {
    final d = _draft(state);
    if (d == null) return null;
    final blueprint = d.$2.type == UnitType.architect && d.$1.build != null;
    // As the player knows the game: what it cannot see does not bend the line.
    return AutoTravelService.plannedRoute(_known(state), d.$2, d.$1.destination, blueprint ? _blueprintRoutes : _draftRoutes);
  }

  /// "Send to…" for a builder: what to build at the destination, then send.
  Widget? _sendBuildSheet(GameState state) {
    final draft = ref.read(sendBuildDraftProvider);
    if (draft == null) return null;
    final d = _draft(state);
    if (d == null) {
      // The unit is gone or it is no longer the player's turn.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ref.read(sendBuildDraftProvider) == draft) {
          ref.read(sendBuildDraftProvider.notifier).state = null;
        }
      });
      return null;
    }
    final ctl = ref.read(sendBuildDraftProvider.notifier);
    return SendBuildSheet(
      key: ValueKey('sendBuild-${draft.unitId}'),
      state: state,
      known: _known(state),
      draft: draft,
      turns: _draftRoute(state)?.turns,
      preview: _ghost,
      onChoose: (build) => ctl.state = draft.choose(build),
      onCancel: () {
        ctl.state = null;
        _draftRoutes.clear();
        _blueprintRoutes.clear();
      },
      onSend: () {
        ctl.state = null;
        _draftRoutes.clear();
        _blueprintRoutes.clear();
        // "Send to… and build" of an architect is the first step of the blueprint.
        final unit = GameState.unitById(ref.read(gameStateProvider).units, draft.unitId);
        final build = draft.build;
        if (unit != null && unit.type == UnitType.architect && build != null) {
          ref.read(autoHarvestProvider).dropOrder(unit.id);
          final blueprints = ref.read(blueprintProvider);
          blueprints.add(unit.id, build, [draft.destination], first: true);
          blueprints.runNow(unit.id);
          _say(context.t('blueprint:sentFirst', args: {'n': blueprints.numberOf(unit), 'name': build.nameIn(context)}));
          return;
        }
        final text = TravelButton.sendTo(ref.read(autoHarvestProvider), ref.read(gameStateProvider), draft.unitId,
            draft.destination,
            build: draft.build);
        if (text != null) _say(text);
      },
    );
  }

  /// What can be done with the selection (bottom).
  /// The selected architect tears down the building it stands on, once the
  /// player has confirmed it.
  void _demolish(GameState gameState, ResolvedSelection selection) => DemolishConfirm.run(
      _dialogContext, gameState, selection.selectedUnit?.id, () => ref.read(gameControllerProvider).demolish());

  Widget _actionPanel(GameState gameState, ResolvedSelection selection) {
    return ActionPanel(
      gameState: gameState,
      selection: selection,
      embedded: true,
      unitExtra: (unit) => _autoHarvestToggle(gameState, unit),
      onFoundCity: () {
        ref.read(gameControllerProvider).foundCity();
      },
      onBuildingSelect: (buildingType) {
        ref.read(gameControllerProvider)
          .selectBuildingToBuild(buildingType);
      },
      onUnitSelect: (unitType) {
        ref.read(gameControllerProvider)
          .selectUnitToTrain(unitType);
      },
      onBuild: (position) {
        ref.read(gameControllerProvider).buildBuildingAtPosition(position);
      },
      onTrain: (unitType) {
        ref.read(gameControllerProvider).trainUnitGeneric(unitType);
      },
      onHarvest: () {
        ref.read(gameControllerProvider).harvestResource();
      },
      onClearSelection: () {
        ref.read(gameControllerProvider).clearSelection();
      },
      onBuildFarm: () {
        ref.read(gameControllerProvider).buildFarm();
      },
      onBuildLumberCamp: () {
        ref.read(gameControllerProvider).buildLumberCamp();
      },
      onBuildMine: () {
        ref.read(gameControllerProvider).buildMine();
      },
      onBuildBarracks: () {
        ref.read(gameControllerProvider).buildBarracks();
      },
      onBuildDefensiveTower: () {
        ref.read(gameControllerProvider).buildDefensiveTower();
      },
      onBuildWall: () {
        ref.read(gameControllerProvider).buildWall();
      },
      onUpgradeBuilding: () {
        ref.read(gameControllerProvider).upgradeBuilding();
      },
      onBuildSpecial: (type) {
        ref.read(gameControllerProvider).buildSelected(type);
      },
      onLayMine: () => ref.read(gameControllerProvider).layMine(),
      onDemolish: () => _demolish(gameState, selection),
      onBuildOnWater: (type, target) =>
          ref.read(gameControllerProvider).buildOnWater(type, target),
      onExchange: (marketId, from, to, amount) {
        ref.read(gameControllerProvider).exchange(marketId, from, to, amount);
      },
      onStartResearch: (techId) {
        ref.read(gameControllerProvider).startResearch(techId);
      },
      onRepairWall: () {
        ref.read(gameControllerProvider).repairWall();
      },
      onJumpToFirstSettler: () {
        ref.read(gameControllerProvider).jumpToFirstSettler();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameStateProvider);
    final selection = ref.watch(resolvedSelectionProvider);
    // The factions of the scenario for the mini map and the overview (read where the map is built; watched here), and their
    // colours for everything that is coloured by its owner.
    OwnerColors.assigned =
        Allies.colours(gameState, endViewer(gameState), ref.watch(factionViewProvider)?.playerColours ?? const {});
    // The marks of units with an auto-harvest order follow the orders.
    ref.watch(autoHarvestProvider);
    ref.watch(travelPickProvider);
    ref.watch(planSitePickProvider);
    // The computer player's digest of a round, and the hand-back of the full mode.
    ref.listen(modeRunnerProvider, (prev, next) {
      if (!mounted) return;
      // What a great battle held back while rounds ran on their own.
      if (!next.running) WidgetsBinding.instance.addPostFrameCallback((_) => _showBattleNews());
      // (the notifier is the same object before and after: remember what was shown)
      if (next.pending != null && !identical(next.pending, _shownDigest)) {
        _shownDigest = next.pending;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && ref.read(modeRunnerProvider).pending != null) RoundDigestSheet.show(_dialogContext);
        });
      }
      final back = next.handedBackAt;
      if (back != null && back != _shownBack) {
        _shownBack = back;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) HandBackDialog.show(_dialogContext, back);
        });
      }
    });
    ref.watch(buildSitePickProvider);
    ref.watch(sendBuildDraftProvider);
    ref.watch(armyRemindersProvider);
    ref.watch(blueprintProvider);
    ref.watch(autopilotHubProvider);
    ref.watch(rallyProvider);
    ref.watch(rallyPickProvider);
    ref.listen(gameStateProvider.select(_greatBattle), (_, battle) => _music.updateGame(this, battle: battle));
    ref.listen(rallyProvider, (_, _) => _mapRevision++);
    ref.listen(rallyPickProvider, (_, _) => _mapRevision++);
    // What the player picks for the map counts as a change of it, also while rounds run.
    ref.listen(travelPickProvider, (_, _) => _mapRevision++);
    ref.listen(planSitePickProvider, (_, _) => _mapRevision++);
    ref.listen(buildSitePickProvider, (_, _) => _mapRevision++);
    ref.listen(sendBuildDraftProvider, (_, _) => _mapRevision++);
    ref.listen(airDraftProvider, (_, _) => _mapRevision++);
    ref.listen(autoHarvestProvider, (_, _) => _mapRevision++);
    ref.listen(blueprintProvider, (_, _) => _mapRevision++);

    // A game that enters (a start, a load) begins its picture, recording and autosaver again. (It comes after the
    // states of the start, so the screen reads the finished game.)
    ref.listen(selectionProvider, (_, next) {
      if (_askedWaiting != null && (next.unitId != null || next.buildingId != null || next.tile != null)) {
        _askedWaiting = null;
      }
    });
    ref.listen<bool>(turnRunningProvider, (before, running) {
      if (before == true && !running) _saveRound();
    });
    ref.listen<int>(gameGenerationProvider, (_, _) {
      _endPicks();
      _onNewGame(ref.read(gameStateProvider));
    });
    ref.listen<GameState>(gameStateProvider, (previous, next) {
      if (next.isGameOver && !(previous?.isGameOver ?? false)) _showGameOverSoon();
      _trackExplored(previous, next);
      // The rounds recorded so far are packed, so that a long game does not fill the memory with them.
      if (previous != null && next.turn != previous.turn) unawaited(RecordingSession.pack());
      _trackRound(previous, next);
      _trackReport(previous, next);
      _trackEra(previous, next);
      _trackBattle(previous, next);
      _trackPart(previous, next);
      _trackArrivals(previous, next);
      _trackNotices(previous, next);
      _trackWaiting(previous, next);
      _trackPromotions(previous, next);
      _trackResearchDone(previous, next);
      _trackEvents(previous, next);
      if (previous != null) _announceFinishedResearch(previous, next);
      _automationOnGameChanged(previous, next);
      if (previous == null || previous.turn != next.turn || previous.currentPlayerId != next.currentPlayerId) {
        ref.read(rallyPickProvider.notifier).state = null;
        ref.read(airDraftProvider.notifier).state = null;
      }
      // Another player is at the screen: an "Undo" of the one before is not theirs.
      if (previous != null && previous.currentPlayerId != next.currentPlayerId) {
        ScaffoldMessenger.maybeOf(context)?.removeCurrentSnackBar();
        _endPicks();
      }
    });
    return _build3d(gameState, selection);
  }
}

/// The entries of a list that pass [test] for a player, kept while the list and the player are the same: a selection
/// or a window changes neither, and there are thousands of units and buildings. Every call gives a list of its own, as
/// a filter would.
class _Filtered<T> {
  final bool Function(T entry, String player) test;
  List<T>? _from;
  String? _player;
  List<T> _kept = const [];

  _Filtered(this.test);

  List<T> of(List<T> all, String player) {
    if (!identical(all, _from) || player != _player) {
      _from = all;
      _player = player;
      _kept = [
        for (final e in all)
          if (test(e, player)) e,
      ];
    }
    return _kept.toList();
  }
}

/// The troop selected on the 3D map: where it stands, its kind, the unit
/// selected for it (the selection the rest of the screen sees), how many
/// units the next order goes to (null: all that are ready), and the turn
/// and player it was selected in.
class _TroopFocus {
  final Position at;
  final UnitType type;
  final String leadId;
  final int? count;
  final int turn;
  final String player;

  const _TroopFocus(this.at, this.type, this.leadId, this.count, this.turn, this.player);

  _TroopFocus withCount(int? count) => _TroopFocus(at, type, leadId, count, turn, player);
}

/// A troop move waiting for the player's yes.
class _PendingMove {
  final Position to;
  final int movers;
  final int chosen;

  /// My other troops on the destination.
  final List<Troop> there;

  /// My building on the destination (its name), if any.
  final String? building;

  /// A large troop would stand next to the enemy.
  final bool exposed;


  /// The ship or transport the units board there (null: an ordinary move), and the rounds the way to a ship farther off takes.
  final Unit? carrier;
  final int? rounds;

  const _PendingMove(this.to, this.movers, this.chosen, this.there,
      {this.building, this.exposed = false, this.carrier, this.rounds});
}
