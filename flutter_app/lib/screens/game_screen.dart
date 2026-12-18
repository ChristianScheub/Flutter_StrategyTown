import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/game/game_state_notifier.dart' show gameMapControllerProvider;
import '../widgets/mini_map.dart';
import '../widgets/unified_action_panel.dart';
import '../widgets/game_map.dart';
import '../ui3d/hud/action_panel_3d.dart';
import '../ui3d/plan/wall_plan_runner.dart';
import '../ui3d/plan/wall_plan_ui.dart';
import '../ui3d/hud/wall_plan_3d.dart';
import '../ui3d/hud/combat_3d.dart' show CombatPreview;
import '../ui3d/hud/difficulty_3d.dart';
import '../ui3d/hud/diplomacy_3d.dart';
import '../ui3d/hud/era_gift.dart';
import '../ui3d/hud/rank_widgets.dart';
import '../ui3d/hud/era_help.dart';
import '../ui3d/hud/era_moment.dart';
import '../ui3d/hud/game_hud_3d.dart';
import '../ui3d/hud/game_over_3d.dart';
import '../ui3d/hud/hud_style.dart';
import '../ui3d/hud/save_load_3d.dart';
import '../ui3d/hud/stats_3d.dart';
import '../ui3d/hud/tech_tree_3d.dart';
import '../ui3d/hud/troop_panel_3d.dart';
import '../ui3d/hud/round_report.dart';
import '../ui3d/hud/weather_report.dart';
import '../ui3d/render/city_zones.dart';
import '../ui3d/render/defense_view.dart';
import '../ui3d/render/event_marks.dart';
import '../ui3d/render/scene_painter.dart' show OwnerColors;
import '../ui3d/troops/troop.dart';
import '../ui3d/render/scene_painter.dart' show PlacementGhost;
import '../ui3d/widgets/flat_map_view.dart';
import '../ui3d/widgets/game_map_3d.dart';
import '../widgets/resource_panel.dart';
import '../widgets/turn_info_panel.dart';
import '../widgets/save_load_dialog.dart';
import 'diplomacy_screen.dart';
import 'research_screen.dart';
import '../services/save_game_service.dart';
import '../services/recording/auto_saver.dart';
import '../services/recording/recording_save.dart';
import '../services/recording/recording_session.dart';
import '../services/auto_harvest/auto_harvest_messages.dart';
import '../services/auto_harvest/auto_harvest_provider.dart';
import '../services/auto_upgrade/auto_upgrade_provider.dart';
import '../ui3d/hud/autopilot_hub.dart';
import '../services/autopilot/hub_provider.dart';
import '../services/autopilot/autopilot_areas.dart';
import '../services/autopilot/research_provider.dart';
import '../services/autopilot/architect_provider.dart';
import '../services/autopilot/training_provider.dart';
import '../services/autopilot/repair_provider.dart';
import '../services/autopilot/rotation_provider.dart';
import '../ui3d/hud/plan_panel.dart';
import '../ui3d/hud/mode_chip.dart';
import '../ui3d/hud/round_digest_sheet.dart';
import '../services/autopilot/round_digest.dart';
import '../services/autopilot/mode_provider.dart';
import '../services/autopilot/architect_sites.dart';
import '../services/auto_harvest/auto_harvest_save.dart';
import '../services/auto_harvest/auto_travel_service.dart';
import '../services/auto_harvest/send_build.dart';
import '../services/wall_chain.dart';
import 'start/new_game_screen.dart';
import '../widgets/new_game_dialog.dart';
import '../ui3d/hud/send_build_sheet.dart';
import '../ui3d/hud/tile_strip_3d.dart';
import '../widgets/auto_explore_button.dart';
import '../widgets/auto_harvest_toggle.dart';
import '../widgets/travel_button.dart';
import '../widgets/capital_confirm.dart';
import '../widgets/demolish_confirm.dart';
import '../widgets/ai_level_label.dart';
import '../services/settings_service.dart';
import '../services/auto_harvest/auto_harvest_runner.dart';
import '../services/auto_harvest/march_service.dart';
import '../ui3d/army/army_overview.dart';
import '../ui3d/army/army_reminders.dart';
import '../ui3d/army/army_sheet.dart';
import '../ui3d/army/march_cards.dart';
import '../utils/unit_names.dart';
import 'package:game_core/game_core.dart';
import '../utils/amounts.dart';
import '../ui3d/hud/world_overview.dart';
import '../ui3d/hud/first_steps_view.dart';
import '../ui3d/hud/hud_nav.dart';
import '../services/autopilot/hub_settings.dart' show ControlMode;
import '../services/first_steps/first_steps.dart';
import 'start/start_screen.dart' show HowToPlayDialog;
import '../widgets/explore_marks.dart';
import '../widgets/founding_go_button.dart';
import '../widgets/founding_view.dart';

part 'game_screen_army.dart';

/// The extras of a selected unit in the 3D panel: "Send to…" and
/// auto-harvest, and the wall plan of an architect. Both are shown; while no
/// plan runs, "Plan walls" is one button on the right of the same row, a
/// running plan's card goes below. Null when there is neither.
Widget? unitPanelExtras(Widget? travel, Widget? walls) {
  if (travel == null || walls == null) return travel ?? walls;
  if (walls is WallPlanCard && walls.plan == null) {
    return Row(
      key: const ValueKey('unitExtrasRow'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [Expanded(child: travel), const SizedBox(width: 8), walls],
    );
  }
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [travel, const SizedBox(height: 6), walls],
  );
}

/// The name [playerId] is shown by (its id only if it has none).
String playerName(GameState state, String playerId) => state.playerManager.getPlayer(playerId)?.name ?? playerId;

class GameScreen extends ConsumerStatefulWidget {
  /// The setup of a game that was just started from the start screen: the map opens at
  /// the zoom it asked for, on the player's own units.
  final GameSetup? startSetup;

  const GameScreen({super.key, this.startSetup});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> with WidgetsBindingObserver {
  // Create a controller
  final GameMapController _gameMapController = GameMapController();

  /// What the player has seen (for the mini map).
  final ExploredArea _explored = ExploredArea();

  /// 3D: the building a pressed or hovered build button would put down.
  final ValueNotifier<PlacementGhost?> _ghost = ValueNotifier(null);

  /// The digest and the hand-back round of the full mode that were shown already.
  RoundDigest? _shownDigest;
  int? _shownBack;

  /// 3D: the wall plan being laid out and what the map shows of plans.
  final WallPlanUi _walls = WallPlanUi();

  /// Where the 3D HUD's panels cover the map (the map keeps targets clear).
  final ValueNotifier<List<Rect>> _mapCover = ValueNotifier(const []);

  /// The game saves itself every 15 minutes (and when the app goes to the
  /// background), with its recording.
  late final AutoSaver _autoSaver = AutoSaver(
    read: () => ref.read(gameStateProvider),
    save: (state) async {
      final ok = await SaveGameService.autoSave(state);
      if (ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Autosaved'), duration: Duration(seconds: 2)));
      }
      return ok;
    },
  );
  Timer? _autoSaveTimer;

  /// Kept for [dispose], where `ref` may no longer be used.
  late final StateController<GameMapController?> _mapControllerHolder;

  /// The route of a unit about to be sent ("Send to…" and build), worked
  /// out once per destination.
  final TravelRoutes _draftRoutes = TravelRoutes();

  /// 3D: the selected troop, as long as its leading unit stays selected.
  _TroopFocus? _troop;

  /// 3D: the troop attack being looked at before it is given, and the state
  /// it was worked out on.
  TroopAttack? _troopAttack;

  /// C5: other troops that join the attack being looked at (by tile and kind).
  final Set<(Position, UnitType)> _joined = {};
  GameState? _troopAttackOn;

  /// 3D: a troop move that asks first (not all can get there, or my other
  /// units stand there).
  _PendingMove? _troopMove;

  /// 3D: the march being prepared (who goes where), before it is given.
  _MarchDraft? _march;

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
  final List<RoundReport> _earlierReports = [];
  bool _reportOpen = false;

  /// An era reached: the era each player had when last seen (a first sight
  /// or a loaded game is no news), the banner shown for a new one, and
  /// whether the full-screen moment was shown before (the first time only).
  final Map<String, int> _eraKnown = {};
  EraMoment? _eraMoment;

  /// The target the fight verdict is about (the map rings it).
  Position? _focusTarget;

  /// A short banner for promotions of my units (null: none).
  String? _promoText;
  Position? _promoAt;

  /// A short banner for research finished in the round ([_doneText]).
  String? _doneText;

  /// The hint about ranks (shown with the first promotion, until "Understood").
  bool _rankTip = false;
  bool _rankTipSeen = true;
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

  GameState _known(GameState state) {
    if (!state.fogOfWar) return state;
    if (!identical(_knownOf, state)) {
      _knownState = Perception.of(state, state.currentPlayerId);
      _knownVision = Vision.of(state, state.currentPlayerId);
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
    if (cities.isNotEmpty) _gameMapController.jumpToPosition?.call(cities.first.position);
  }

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

  /// The map is drawn in 3D (options menu, remembered; off by default).
  bool _map3d = false;

  /// The view of the 2D map when 3D was switched on: 3D starts there.
  FlatMapView? _map3dStart;

  /// A place below the theme of the 3D interface, so dialogs opened while
  /// the 3D map is on look like it.
  BuildContext? _hudContext;

  BuildContext get _dialogContext {
    final hud = _hudContext;
    return _map3d && hud != null && hud.mounted ? hud : context;
  }

  /// The 2D map, or the 3D map made from it when switched on. The 3D map
  /// shows the 2D map by itself if it fails.
  Widget _withMapMode(GameMap map, GameState gameState, ResolvedSelection selection) => !_map3d
      ? map
      : GameMap3D.fromGameMap(map,
          ghost: _ghost,
          wallPlan: _walls.view,
          planInput: _walls.input,
          frame: _walls.frame,
          covered: _mapCover,
          defense: DefenseView.of(_known(gameState), gameState.currentPlayerId,
              selected: selection.selectedBuilding,
              all: _defenseView,
              unit: selection.selectedUnit,
              moves: map.validMovePositions),
          cityZones: CityZoneView.of(gameState, gameState.currentPlayerId,
              unit: selection.selectedUnit, building: selection.selectedBuilding, pickFor: _sitePick(gameState)),
          focusTarget: selection.selectedUnit == null ? null : _focusTarget,
          attackTargets: selection.selectedUnit == null
              ? const {}
              : CombatPreview.targets(gameState, selection.selectedUnit!),
          onTroopTap: _selectTroop,
          passengers: {for (final list in gameState.cargo.values) ...list},
          start: _map3dStart,
          controlsInsets: GameHud3D.mapInsets,
          showPosition: false,
          onFallback: (_) {
          setState(() => _map3d = false);
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('The 3D map could not be drawn. Showing the 2D map.')));
        });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    SaveGameService.exploredToSave = _explored;
    RecordingSave.textToSave = () => RecordingSession.text;
    SaveGameService.levelSummary = () {
      final notifier = ref.read(gameStateProvider.notifier);
      final state = ref.read(gameStateProvider);
      final labels = {
        for (final id in state.playerManager.playerIds)
          if (!state.isHumanPlayer(id)) AiDifficulty.of(notifier.aiProfileOf(id)).label,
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
    ref.read(researchAutopilotProvider).onNotices = (notices) {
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
    _mapControllerHolder = ref.read(gameMapControllerProvider.notifier);
    WidgetsBinding.instance.addObserver(this);
    _autoSaveTimer = Timer.periodic(const Duration(minutes: 15), (_) => _autoSaver.tick());
    _walls.addListener(_onWalls);
    ref.read(wallPlanProvider).onNotices = (notices) {
      if (!mounted) return;
      final entries = RoundReport.fromPlanNotices(ref.read(gameStateProvider),
          [for (final n in notices) (unitId: n.unitId, text: n.text, warning: n.warning)]);
      if (_intoReport(entries)) return;
      showWallPlanNotices(_dialogContext, notices);
    };
    SettingsService.loadMap3d().then((on) {
      if (on && mounted) setState(() => _map3d = true);
    });
    SettingsService.loadCoachSeen('rank').then((seen) => _rankTipSeen = seen);
    SettingsService.loadEraCoachSeen().then((seen) {
      if (!seen && mounted) setState(() => _eraCoachOpen = true);
    });
    SettingsService.loadEraStampSeen().then((seen) => _eraStampSeen = _eraStampSeen || seen);
    
    // Schedule a callback after the first frame to provide the controller to the provider
    // and initialize the game
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(gameMapControllerProvider.notifier).state = _gameMapController;
      
      // Without a running game, ask how the new one should be.
      if (ref.read(gameControllerProvider).getAllPlayerIds().isEmpty) {
        _newGame(cancellable: false);
      } else {
        // The game was started or loaded before this screen was opened, so no change of it was
        // heard here: start its recording (and take over what a loaded game brought) now.
        final state = ref.read(gameStateProvider);
        _trackExplored(null, state);
        final setup = widget.startSetup;
        if (setup != null) {
          // A game just started from the start screen: open on the player's own units.
          final mine = state.units.where((u) => u.ownerID == state.currentPlayerId).firstOrNull;
          _gameMapController.setZoom?.call(setup.mapSize.initialZoom);
          if (mine != null) _gameMapController.jumpToPosition?.call(mine.position);
          ref.read(firstStepsProvider).startNewGame();
        } else {
          ref.read(firstStepsProvider).loadedGame();
        }
      }
    });
  }

  /// Remembers what the current player has seen. A new game, a loaded game or
  /// another player starts the picture again.
  void _trackExplored(GameState? before, GameState next) {
    final fresh = SaveGameService.pendingExplored != null ||
        before == null ||
        next.turn < before.turn ||
        next.currentPlayerId != before.currentPlayerId ||
        next.playerManager.playerIds.length != before.playerManager.playerIds.length;
    // A loaded game brings the recording it was saved with (an empty one for an old save).
    final loadedRecording = RecordingSave.pending;
    RecordingSave.pending = null;
    final restart = before == null ||
        next.turn < before.turn ||
        next.playerManager.playerIds.length != before.playerManager.playerIds.length ||
        SaveGameService.pendingExplored != null ||
        loadedRecording != null;
    if (restart) _autoSaver.reset();
    if (restart && !next.isGameOver) {
      RecordingSession.start(next, previous: loadedRecording);
    }
    if (fresh) {
      _explored.clear();
      // A loaded game brings what it had seen.
      final saved = SaveGameService.pendingExplored;
      SaveGameService.pendingExplored = null;
      if (saved != null) _explored.restore(saved);
    }
    _explored.see(next, next.currentPlayerId);
  }

  /// Asks for the rivals, the start distance and the zoom, then starts the game.
  Future<void> _newGame({bool cancellable = true}) async {
    final saved = await SettingsService.loadGameSetup();
    if (!mounted) return;
    // From the menu (a game is running): the same setup screen as on the
    // start screen, saying that the running game ends ("Back" returns to it).
    // Without a game nothing can be gone back to: the dialog that must be
    // answered.
    final setup = cancellable
        ? await Navigator.of(context).push<GameSetup>(MaterialPageRoute(
            builder: (_) => NewGameScreen(initial: saved, runningRound: ref.read(gameStateProvider).turn)))
        : await NewGameDialog.show(_dialogContext, saved, cancellable: false);
    if (setup == null || !mounted) return;
    await SettingsService.saveGameSetup(setup);
    ref.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: setup);
    ref.read(firstStepsProvider).startNewGame();
    final state = ref.read(gameStateProvider);
    final mine = state.units.where((u) => u.ownerID == state.currentPlayerId).firstOrNull;
    _gameMapController.setZoom?.call(setup.mapSize.initialZoom);
    if (mine != null) _gameMapController.jumpToPosition?.call(mine.position);
  }
  
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoSaveTimer?.cancel();
    // Clean up: the provider only after this frame (it must not change while the tree is torn down),
    // and only if no newer game screen has taken it over.
    final holder = _mapControllerHolder, mine = _gameMapController;
    Future.microtask(() {
      if (holder.mounted && identical(holder.state, mine)) holder.state = null;
    });
    // This screen's `ref` must not be asked any more.
    SaveGameService.levelSummary = null;
    _ghost.dispose();
    _walls.dispose();
    _mapCover.dispose();
    super.dispose();
  }

  /// Back to the start screen. The game is saved first (an autosave) so nothing is lost, and the
  /// player is asked before leaving a game that is running.
  Future<void> _leaveToMenu() async {
    final leave = await showDialog<bool>(
      context: _dialogContext,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Back to the main menu?'),
        content: const Text('Your game is saved first. You can continue it from the main menu.'),
        actions: [
          OutlinedButton(autofocus: true, onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Stay')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Main menu')),
        ],
      ),
    );
    if (leave != true || !mounted) return;
    await _autoSaver.tick(force: true);
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The app goes to the background (it may be closed there): save now.
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _autoSaver.tick();
    }
  }

  void _onWalls() {
    if (mounted) setState(() {});
  }

  // A message when one of my researches has finished
  void _announceFinishedResearch(GameState before, GameState after) {
    // Research finishes when a round ends. Loading or starting a game also
    // changes the research, but that is not news.
    if (after.turn != before.turn + 1) return;
    // The 3D game tells it in the round report.
    if (_map3d && _report?.turn == after.turn) return;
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
          content: Text('🎓 Research complete: ${tech.name}. ${tech.description}'),
          action: SnackBarAction(
            label: 'TREE',
            textColor: Colors.white,
            onPressed: _showResearchDialog,
          ),
        ));
    }
  }

  // The diplomacy screen
  void _showDiplomacy() {
    if (_map3d) {
      Diplomacy3D.show(context);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
        fullscreenDialog: true, builder: (_) => const DiplomacyScreen()));
  }

  // The research tree screen
  void _showResearchDialog() {
    if (_map3d) {
      TechTree3D.show(context);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => const ResearchScreen()),
    );
  }

  /// The recording of this game: how much there is, saved in the browser's
  /// storage or copied to the clipboard (to keep as a file).
  void _showRecordingDialog() {
    if (RecordingSession.parts == 0) {
      // Nothing yet: say so instead of doing nothing.
      showDialog(
        context: _dialogContext,
        builder: (dialogContext) => AlertDialog(
          key: const ValueKey('recordingEmpty'),
          title: const Text('Recording'),
          content: const Text(
              'Nothing recorded yet. Recording starts with your first command and is saved with every game.'),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close'))],
        ),
      );
      return;
    }
    final text = RecordingSession.text;
    final kb = (text.length / 1024).round();
    final parts = RecordingSession.parts;
    showDialog(
      context: _dialogContext,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Recording'),
        content: Text(
          'Every command of this game so far is recorded (${RecordingSession.entries} entries, $kb KB, '
          '${parts == 1 ? 'one part' : '$parts parts'}, rules version $rulesVersion). '
          'The recording is saved with every saved game and every autosave (every 15 minutes) and comes back '
          'when you load it. A recording can be played again exactly and is data for training. '
          'Copy puts all of it on the clipboard, to keep as a file.',
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              if (mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('Recording copied to the clipboard')));
              }
            },
            child: const Text('Copy'),
          ),
          FilledButton(
            onPressed: () async {
              // Saves the game with its recording (a Quick Save).
              final ok = await SaveGameService.saveGame(ref.read(gameStateProvider), name: 'Quick Save');
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(SaveGameService.saveMessage(ok, 'Game and recording saved'))));
              }
            },
            child: const Text('Save game'),
          ),
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close')),
        ],
      ),
    );
  }

  // Pick how strong the AI opponents play: all of them, or each on its own
  void _showDifficultyDialog() {
    final controller = ref.read(gameControllerProvider);
    final state = ref.read(gameStateProvider);
    final opponents = <DifficultyOpponent>[
      for (final p in state.playerManager.allPlayers)
        if (p.isAI && !state.isEliminated(p.id)) (id: p.id, name: p.name, level: controller.aiDifficultyOf(p.id)),
    ];
    void tell(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    Difficulty3D.show(
      context,
      current: controller.aiDifficulty,
      opponents: opponents,
      onPick: (level) {
        controller.setAiDifficulty(level.name);
        SettingsService.saveAiDifficulty(level.name);
        tell('AI difficulty: ${level.label}');
      },
      onPickOne: (playerId, level) {
        if (controller.setAiDifficultyFor(playerId, level.name)) {
          tell('${state.playerManager.getPlayer(playerId)?.name}: ${level.label}');
        }
      },
    );
  }

  // Show the save dialog
  void _showSaveDialog() {
    if (_map3d) {
      SaveLoad3D.show(context, saving: true);
      return;
    }
    showDialog(
      context: _dialogContext,
      builder: (context) => const SaveLoadDialog(isSaving: true),
    );
  }
  
  // Show the load dialog
  void _showLoadDialog() {
    if (_map3d) {
      SaveLoad3D.show(context, saving: false);
      return;
    }
    showDialog(
      context: _dialogContext,
      builder: (context) => const SaveLoadDialog(isSaving: false),
    );
  }

  // Show multiplayer setup dialog
  void _showMultiplayerSetupDialog() {
    showDialog(
      context: _dialogContext,
      builder: (context) => _MultiplayerSetupDialog(),
    );
  }

  // Show player management dialog
  void _showPlayerManagementDialog() {
    showDialog(
      context: _dialogContext,
      builder: (context) => _PlayerManagementDialog(),
    );
  }

  // Quick switch to next player
  void _switchToNextPlayer() {
    ref.read(gameControllerProvider).switchToNextPlayer();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Now playing: ${playerName(ref.read(gameStateProvider), ref.read(gameStateProvider).currentPlayerId)}'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // Shown once when the game ends: victory, defeat or draw.
  void _showGameOver(GameState state) {
    final winners = state.winnerIds;
    final humanWon = winners.any(state.playerManager.isHumanPlayer);
    final title = humanWon ? 'Victory!' : (winners.isEmpty ? 'Game over' : 'Defeat');
    final winnerNames = winners.map((id) => state.playerManager.getPlayer(id)?.name ?? id).join(' and ');
    final text = humanWon
        ? (winners.length > 1
            ? 'Your alliance is the last one standing. You won together in round\u00a0${state.turn}.'
            : 'All opponents are eliminated. You won in round\u00a0${state.turn}.')
        : (winners.isNotEmpty
            ? '$winnerNames ${winners.length > 1 ? 'have' : 'has'} taken over. You have no city and no settler left.'
            : 'No human player is left in the game.');
    if (_map3d) {
      GameOver3D.show(_dialogContext,
          victory: humanWon, title: title, text: text, onNewGame: _newGame, onStats: Stats3D.show);
      return;
    }
    showDialog(
      context: _dialogContext,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _newGame();
            },
            child: const Text('New game'),
          ),
        ],
      ),
    );
  }

  void _endTurn(GameState gameState) {
    if (gameState.isGameOver) {
      _showGameOver(gameState);
      return;
    }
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
    final raw = RoundReport.between(Perception.of(base, me), seen, me, visible: _explored.contains);
    final report = RoundReport(raw.turn, raw.player, [
      // An empty city in reach of an enemy: the first thing to see.
      for (final n in ArmyOverview.emptyCities(seen, visible: _explored.contains))
        ReportEntry(ReportSection.needsYou, Icons.location_city, HudStyle.bad, n.title, at: n.focus, needs: true),
      ...raw.entries,
    ]);
    if (_report case final old?) {
      _earlierReports.insert(0, old);
      if (_earlierReports.length > 3) _earlierReports.removeLast();
    }
    _report = report;
    _reportOpen = report.urgent;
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_map3d) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Era reached: ${moment.roman} ${moment.name}')));
        return;
      }
      if (!_eraStampSeen) {
        _eraStampSeen = true;
        SettingsService.saveEraStampSeen();
        showGeneralDialog<void>(
          context: _dialogContext,
          barrierDismissible: true,
          barrierLabel: 'Skip',
          barrierColor: Colors.transparent,
          transitionDuration: const Duration(milliseconds: 150),
          pageBuilder: (dialogContext, _, __) =>
              EraStamp(
                  moment: moment,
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

  /// How many entries the round report of this round has (null: no report).
  int? _reportCount(GameState state) => _withGift(state, _report)?.entries.length;

  /// The report with the era gift that waits for a choice as a line that needs
  /// the player (the gift can be settled after the report was made).
  RoundReport? _withGift(GameState state, RoundReport? r) {
    if (r == null || r.turn != state.turn || !state.isCurrentPlayerHuman || state.isGameOver) return null;
    final gifts = state.researchOf(state.currentPlayerId).giftsPending;
    if (gifts == 0 || r.entries.any((e) => e.act == 'gift')) return r;
    return r.plus([
      ReportEntry(ReportSection.needsYou, Icons.card_giftcard, HudStyle.gold,
          'Era gift waiting: $gifts free mastery ${gifts == 1 ? 'level' : 'levels'}',
          needs: true, actLabel: 'Choose', act: 'gift'),
    ]);
  }

  /// Units of the player promoted in the round just played: a short banner.
  void _trackPromotions(GameState? previous, GameState next) {
    if (previous == null || !next.isCurrentPlayerHuman || next.turn != previous.turn + 1) return;
    final me = next.currentPlayerId;
    final fresh = [
      for (final p in VeteranRules.promotionsOf(next, previous.turn))
        if (p.owner == me) p,
    ];
    if (fresh.isEmpty) return;
    final vets = fresh.where((p) => p.rank == UnitRank.veteran).length;
    final elites = fresh.where((p) => p.rank == UnitRank.elite).length;
    final text = [if (vets > 0) '$vets to Veteran', if (elites > 0) '$elites to Elite'].join(', ');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {
          _promoText = text;
          _promoAt = Position(x: fresh.first.x, y: fresh.first.y);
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
    final done = next.researchOf(me).completed.difference(previous.researchOf(me).completed);
    final names = [for (final id in done) if (TechTree.standard.byId(id) case final t?) t.name];
    if (names.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _doneText = names.join(', '));
    });
  }

  /// The banner of a new era under the top bar.
  Widget? _eraBanner(GameState state) {
    final moment = _eraMoment;
    if (moment == null && _promoText != null && state.isCurrentPlayerHuman) {
      final hasReport = _report != null && _report!.turn == state.turn && !_reportOpen && !_report!.isEmpty;
      return NoticeBanner(
        key: ValueKey('promo-${state.turn}'),
        leading: const RankMark(UnitRank.elite, size: 34),
        title: 'Promotions',
        text: _promoText!,
        onClose: () => setState(() => _promoText = null),
        onShow: _promoAt == null
            ? null
            : () {
                _gameMapController.jumpToPosition?.call(_promoAt!);
                setState(() => _promoText = null);
              },
        onReport: hasReport
            ? () => setState(() {
                  _promoText = null;
                  _reportOpen = true;
                })
            : null,
      );
    }
    if (moment == null && _doneText != null && state.isCurrentPlayerHuman) {
      final hasReport = _report != null && _report!.turn == state.turn && !_reportOpen && !_report!.isEmpty;
      return NoticeBanner(
        key: ValueKey('done-${state.turn}'),
        leading: const Icon(Icons.science, color: HudStyle.gold, size: 32),
        title: 'Research complete',
        text: _doneText!,
        onClose: () => setState(() => _doneText = null),
        onReport: hasReport
            ? () => setState(() {
                  _doneText = null;
                  _reportOpen = true;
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
                _reportOpen = true;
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('That choice is not possible now.')));
    }
  }

  /// "Build" in the weather report: shows the city and says how.
  void _buildHint(BuildingType type, Position at) {
    _gameMapController.jumpToPosition?.call(at);
    final name = BuildingSpecs.of(type).name;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Take an architect into this city and build the $name from its build menu.')));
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
            onClose: () => setState(() => _reportOpen = false),
            onAct: (e) {
              if (e.act == 'gift') EraGiftDialog.show(_dialogContext);
            },
          ),
        ),
      );
    }
    void open() => setState(() => _reportOpen = true);

    return Material(
      key: const ValueKey('roundReportChip'),
      color: const Color(0xF2131A24),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22), side: const BorderSide(color: Color(0x73E3C27E))),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: open,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: HudStyle.touch),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.history, size: 18, color: HudStyle.gold),
              const SizedBox(width: 6),
              ReportChips(report: report, weather: WeatherSection.count(state, state.currentPlayerId)),
              const SizedBox(width: 2),
              const Icon(Icons.expand_more, size: 20, color: HudStyle.muted),
            ]),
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
    if (!_map3d || report == null || report.turn != state.turn || !state.isCurrentPlayerHuman) return false;
    if (entries.isEmpty) return true;
    final next = report.plus(entries);
    if (mounted) {
      setState(() {
        _report = next;
        if (entries.any((e) => e.needs && e.color == HudStyle.bad)) _reportOpen = true;
      });
    }
    return true;
  }

  /// The game as it looks with the 3D map: the map fills the screen and the
  /// panels float over it (see [GameHud3D]).
  Widget _build3d(GameState gameState, ResolvedSelection selection) {
    final controller = ref.read(gameControllerProvider);
    final plans = ref.watch(wallPlanProvider);
    _focusStart(gameState);
    _walls.sync(gameState, selection.selectedUnitId, plans);
    final planSheet = _walls.sheet(plans,
        onMessage: (text) => showWallPlanNotices(_dialogContext, [PlanNotice('', text)]));
    final enemyCity = _knowsEnemyCity(gameState);
    final troop = _activeTroop(gameState, selection);
    final army = gameState.isCurrentPlayerHuman ? _armyOverview(gameState) : null;
    return Theme(
      data: HudStyle.theme(Theme.of(context), screen: MediaQuery.sizeOf(context)),
      child: Scaffold(
        backgroundColor: const Color(0xFF0B1016),
        body: Builder(builder: (hudContext) {
          _hudContext = hudContext;
          return GameHud3D(
            gameState: gameState,
            selection: selection,
            map: _withMapMode(_gameMap(gameState, selection), gameState, selection),
            moreMenu: _moreMenu(gameState, enemyCity, army?.needs.length ?? 0),
            modeChip: const ModeChip(),
            showCombatOdds: troop == null,
            needs: army?.needs.length ?? 0,
            onNeeds: _openArmyOverview,
            cover: _mapCover,
            onNextNeed: _nextNeed,
            // Not while a wall plan is laid out: it would cover the plan's numbers.
            banner: planSheet == null ? _armyBanner(gameState) : null,
            report: _reportWidget(gameState),
            eraBanner: _eraBanner(gameState),
            onMastery: () => TechTree3D.show(_dialogContext, tab: TechTreeTab.mastery),
            onGift: () => EraGiftDialog.show(_dialogContext),
            reportCount: _reportCount(gameState),
            onReport: _reportCount(gameState) == null ? null : () => setState(() => _reportOpen = !_reportOpen),
            coach: _rankTip && gameState.isCurrentPlayerHuman
                ? CoachCard(
                    title: 'First promotion',
                    text: 'Units earn XP in fights: Veteran at ${VeteranRules.veteranXp} (+8 % attack), Elite at ${VeteranRules.eliteXp} '
                        '(+15 % attack, +1 defence). The sign shows on the map, recruits have none.',
                    onUnderstood: () {
                      SettingsService.saveCoachSeen('rank');
                      setState(() {
                        _rankTip = false;
                        _rankTipSeen = true;
                      });
                    })
                : _eraCoachOpen && gameState.isCurrentPlayerHuman
                ? EraCoach(
                    roman: EraRules.romanOf(EraRules.eraOf(gameState, gameState.currentPlayerId)),
                    onUnderstood: () {
                      SettingsService.saveEraCoachSeen(true);
                      setState(() => _eraCoachOpen = false);
                    })
                : null,
            actions: planSheet ??
                _sendBuildSheet(gameState) ??
                _marchCard(gameState) ??
                _troopPanel(gameState, troop) ??
                _unitMarchPanel(gameState, troop == null ? selection.selectedUnit : null) ??
                _withTileStrip(gameState, selection, ActionPanel3D(
              gameState: gameState,
              known: _known(gameState),
              selection: selection,
              details: _actionPanel(_known(gameState), selection, embedded: true),
              onFoundCity: () => _foundCity(selection.selectedUnit?.position),
              onHarvest: () => controller.harvestResource(),
              onBuild: (type) => controller.buildSelected(type),
              onTrain: (type) => controller.trainUnitGeneric(type),
              onUpgrade: () => controller.upgradeBuilding(),
              onUpgradeAll: () => _upgradeWallRow(gameState, selection),
              onRepairWall: () => controller.repairWall(),
              onLayMine: () => controller.layMine(),
              onPickWater: (type) => _startWaterPick(selection.selectedUnit, type),
              onDemolish: () => _demolish(gameState, selection),
              aiLevelOf: (id) => AiLevelLabel.of(ref, gameState, id),
              onClose: controller.clearSelection,
              onPickSpot: (type) => _pickSpot(selection.selectedUnit, type),
              onMoveCapital: () => _moveCapital(gameState, selection.selectedBuilding),
              onPlan: selection.selectedBuilding is CityCenter && selection.selectedBuilding!.ownerID == gameState.currentPlayerId
                  ? () => PlanWindow.show(_dialogContext, selection.selectedBuilding!.id)
                  : null,
              onAutoRepair: (on) {
                final b = selection.selectedBuilding;
                if (b != null) controller.dispatch(SetAutoRepair(gameState.currentPlayerId, b.id, on));
              },
              preview: _ghost,
              extra: unitPanelExtras(
                  _autoHarvestToggle(gameState, selection.selectedUnit),
                  _walls.cardFor(gameState, selection.selectedUnit, plans)),
            )),
            onTarget: (p) => WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _focusTarget != p) setState(() => _focusTarget = p);
            }),
            onAttack: (at) {
              final id = selection.selectedUnitId;
              if (id != null) controller.attackTarget(id, at);
            },
            onEndTurn: () => _endTurn(gameState),
            turnBusy: ref.watch(turnRunningProvider),
            onJumpToFirstCity: controller.jumpToFirstCity,
            onDefenseView: _toggleDefenseView,
            defenseView: _defenseView,
            onJumpToEnemyHQ: enemyCity ? () => _jumpToEnemyCity(gameState) : null,
            onJumpToSettler: controller.jumpToFirstSettler,
            onResearch: _showResearchDialog,
            onDiplomacy: _showDiplomacy,
            onStats: () => Stats3D.show(context),
            firstSteps: FirstStepsMapButton(state: gameState, onOpen: _openFirstSteps),
            onSwitchPlayer: _switchToNextPlayer,
            onClearSelection: controller.clearSelection,
            onFocusUnit: (unit) {
              controller.selectUnit(unit.id);
              _gameMapController.jumpToPosition?.call(unit.position);
            },
            onLookAt: (p) => _gameMapController.jumpToPosition?.call(p),
          );
        }),
      ),
    );
  }

  void _toggleDefenseView() {
    final gameState = ref.read(gameStateProvider);
    setState(() => _defenseView = !_defenseView);
    final n = gameState.buildings
        .where((b) => b.ownerID == gameState.currentPlayerId && DefenseView.reachOf(gameState, b) != null)
        .length;
    _say(_defenseView
        ? (n == 0 ? 'Defence view: you have no towers yet.' : 'Defence view: reach of your $n ${n == 1 ? 'tower' : 'towers'}.')
        : 'Defence view off.');
  }

  /// What the More window needs (the entries of the old menu and the things
  /// that used to be round buttons).
  MoreMenuData _moreMenu(GameState gameState, bool enemyCity, int needs) {
    final hub = ref.read(autopilotHubProvider).settings;
    final selectiveOn = hub.mode == ControlMode.selective ? areasOn(ref) : 0;
    final reportCount = _reportCount(gameState);
    return MoreMenuData(
      onAction: (key) => _menuAction(key),
      map3d: _map3d,
      canLeaveToMenu: Navigator.of(context).canPop(),
      autopilotLabel: selectiveOn == 0 ? hub.mode.label : '${hub.mode.label} · $selectiveOn on',
      defenseView: _defenseView,
      onDefenseView: _toggleDefenseView,
      onWorldMap: () {
        final now = ref.read(gameStateProvider);
        WorldOverview.show(_dialogContext, now, _known(now), _explored);
      },
      onJumpToFirstCity: ref.read(gameControllerProvider).jumpToFirstCity,
      onJumpToSettler: ref.read(gameControllerProvider).jumpToFirstSettler,
      onJumpToEnemyHQ: enemyCity ? () => _jumpToEnemyCity(gameState) : null,
      onReport: reportCount == null ? null : () => setState(() => _reportOpen = !_reportOpen),
      reportCount: reportCount,
      onNeeds: _openArmyOverview,
      needs: needs,
      onMastery: () => TechTree3D.show(_dialogContext, tab: TechTreeTab.mastery),
    );
  }

  /// Runs an entry of the game menu (the More window uses the same keys).
  Future<void> _menuAction(String value) async {
        final gameController = ref.read(gameControllerProvider);
        switch (value) {
          case 'save':
            _showSaveDialog();
            break;
          case 'load':
            _showLoadDialog();
            break;
          case 'autosave':
            // Use the new SaveGameService for autosaving
            final success = await SaveGameService.saveGame(
              ref.read(gameStateProvider),
              name: 'Quick Save'
            );
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(SaveGameService.saveMessage(success, 'Game quick-saved'))),
              );
            }
            break;
          case 'load_autosave':
            // The newest save the game made by itself or the Quick Save.
            final latest = await SaveGameService.latestAutoOrQuickSave();
            if (latest != null) {
              final gameState = await SaveGameService.loadGame(latest['key']);
              if (gameState != null) {
                // Update the game state - use prefixed provider
                ref.read(gameStateProvider.notifier).loadGameState(gameState);
                ref.read(firstStepsProvider).loadedGame();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Loaded: ${latest['name']}')),
                  );
                }
              } else if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Failed to load the autosave')),
                );
              }
            } else if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('No autosave found')),
              );
            }
            break;
          case 'multiplayer_setup':
            _showMultiplayerSetupDialog();
            break;
          case 'player_management':
            _showPlayerManagementDialog();
            break;
          case 'switch_player':
            _switchToNextPlayer();
            break;
          case 'ai_difficulty':
            _showDifficultyDialog();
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
          case 'recording':
            _showRecordingDialog();
            break;
          case 'map_3d':
            _map3dStart = _map3d ? null : FlatMapView.read(context);
            setState(() => _map3d = !_map3d);
            SettingsService.saveMap3d(_map3d);
            break;
          case 'statistics':
            Stats3D.show(context);
            break;
          case 'diplomacy':
            _showDiplomacy();
            break;
          case 'autopilot':
            ref.read(firstStepsProvider).triedAutopilot();
            AutopilotHub.show(context);
            break;
          case 'first_steps':
            _openFirstSteps();
            break;
          case 'how_to_play':
            _howToPlay();
            break;
        }
  }

  /// The options menu (the 2D layout keeps it as a pop-up menu).
  Widget _gameMenu() {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.menu),
      onSelected: _menuAction,
      itemBuilder: (context) {
        // Wir brauchen gameState hier eigentlich nicht mehr, da wir immer im Mehrspielermodus sind
        return [
          const PopupMenuItem(
            value: 'new_game',
            child: Row(
              children: [
                Icon(Icons.add_circle_outline),
                SizedBox(width: 8),
                Text('New Game'),
              ],
            ),
          ),
          const PopupMenuItem(
            value: 'save',
            child: Row(
              children: [
                Icon(Icons.save),
                SizedBox(width: 8),
                Text('Save Game'),
              ],
            ),
          ),
          const PopupMenuItem(
            value: 'load',
            child: Row(
              children: [
                Icon(Icons.folder_open),
                SizedBox(width: 8),
                Text('Load Game'),
              ],
            ),
          ),
          const PopupMenuItem(
            value: 'autosave',
            child: Row(
              children: [
                Icon(Icons.flash_on),
                SizedBox(width: 8),
                Text('Quick Save'),
              ],
            ),
          ),
          const PopupMenuItem(
            value: 'load_autosave',
            child: Row(
              children: [
                Icon(Icons.flash_auto),
                SizedBox(width: 8),
                Text('Load Last Autosave'),
              ],
            ),
          ),
          const PopupMenuDivider(),

          // Multiplayer options
          const PopupMenuItem(
            value: 'multiplayer_setup',
            child: Row(
              children: [
                Icon(Icons.group_add),
                SizedBox(width: 8),
                Text('Setup Multiplayer'),
              ],
            ),
          ),
          const PopupMenuItem(
            value: 'player_management',
            child: Row(
              children: [
                Icon(Icons.manage_accounts),
                SizedBox(width: 8),
                Text('Manage Players'),
              ],
            ),
          ),
          if (Navigator.of(context).canPop())
            const PopupMenuItem(
              value: 'main_menu',
              child: Row(
                children: [
                  Icon(Icons.home_outlined),
                  SizedBox(width: 8),
                  Text('Main menu'),
                ],
              ),
            ),
          const PopupMenuItem(
            value: 'recording',
            child: Row(
              children: [
                Icon(Icons.fiber_manual_record),
                SizedBox(width: 8),
                Text('Recording'),
              ],
            ),
          ),
          const PopupMenuItem(
            value: 'statistics',
            child: Row(
              children: [
                Icon(Icons.leaderboard_outlined),
                SizedBox(width: 8),
                Text('Statistics'),
              ],
            ),
          ),
          const PopupMenuItem(
            value: 'diplomacy',
            child: Row(
              children: [
                Icon(Icons.handshake),
                SizedBox(width: 8),
                Text('Diplomacy'),
              ],
            ),
          ),
          const PopupMenuItem(
            value: 'research',
            child: Row(
              children: [
                Icon(Icons.school),
                SizedBox(width: 8),
                Text('Research'),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'autopilot',
            key: const ValueKey('menu-autopilot'),
            child: Row(
              children: [
                const Icon(Icons.auto_mode),
                const SizedBox(width: 8),
                Text('Autopilot · ${ref.read(autopilotHubProvider).settings.mode.label}'),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'first_steps',
            key: const ValueKey('menu-first-steps'),
            child: Row(
              children: [
                const Icon(Icons.flag_outlined),
                const SizedBox(width: 8),
                Text('First steps · ${ref.read(firstStepsProvider).done(ref.read(gameStateProvider), ref.read(gameStateProvider).currentPlayerId).length} of ${FirstStep.values.length}'),
              ],
            ),
          ),
          const PopupMenuItem(
            value: 'how_to_play',
            child: Row(
              children: [
                Icon(Icons.menu_book_outlined),
                SizedBox(width: 8),
                Text('How to play'),
              ],
            ),
          ),
          const PopupMenuItem(
            value: 'ai_difficulty',
            child: Row(
              children: [
                Icon(Icons.speed),
                SizedBox(width: 8),
                Text('AI Difficulty'),
              ],
            ),
          ),
          const PopupMenuItem(
            value: 'switch_player',
            child: Row(
              children: [
                Icon(Icons.switch_account),
                SizedBox(width: 8),
                Text('Switch Player'),
              ],
            ),
          ),
          CheckedPopupMenuItem(
            value: 'map_3d',
            checked: _map3d,
            child: const Text('3D Map'),
          ),
        ];
      },
    );
  }

  /// The list of first steps ("Go" on a step jumps to the place for it).
  void _openFirstSteps() =>
      FirstStepsSheet.show(_dialogContext, ref, onGo: _goFirstStep, onHowToPlay: _howToPlay);

  void _howToPlay() => showDialog<void>(
        context: _dialogContext,
        barrierColor: const Color(0xB3000000),
        builder: (_) => Theme(
          data: HudStyle.theme(Theme.of(context)),
          child: HowToPlayDialog(onFirstSteps: () {
            Navigator.of(_dialogContext).pop();
            _openFirstSteps();
          }),
        ),
      );

  void _goFirstStep(FirstStep step) {
    final controller = ref.read(gameControllerProvider);
    final state = ref.read(gameStateProvider);
    final me = state.currentPlayerId;
    switch (step) {
      case FirstStep.foundCity:
        controller.jumpToFirstSettler();
      case FirstStep.trainFarmer || FirstStep.trainLumberjack || FirstStep.buildTower:
        controller.jumpToFirstCity();
      case FirstStep.workField:
        final farmer = state.units.where((u) => u.ownerID == me && u.type == UnitType.farmer).firstOrNull;
        if (farmer != null) {
          controller.selectUnit(farmer.id);
          _gameMapController.jumpToPosition?.call(farmer.position);
        } else {
          controller.jumpToFirstCity();
        }
      case FirstStep.chooseResearch:
        _showResearchDialog();
      case FirstStep.tryAutopilot:
        ref.read(firstStepsProvider).triedAutopilot();
        AutopilotHub.show(context);
    }
  }

  /// The map as the 2D map draws it.
  GameMap _gameMap(GameState gameState, ResolvedSelection selection) {
    // While a water tile is picked, those tiles are lit instead of the moves.
    final water = _waterPickTargets(gameState, selection);
    final moves = water ??
        (selection.selectedUnit != null ? MovementRules.validMoves(gameState, selection.selectedUnit!) : <Position>[]);
    return GameMap(
      controller: _gameMapController, // Pass the controller to access GameMap methods
      map: gameState.map,
      units: gameState.units.where((u) => u.ownerID == gameState.currentPlayerId).toList(),
      buildings: gameState.buildings.where((b) => b.ownerID == gameState.currentPlayerId).toList(),
      cameraPosition: gameState.cameraPosition,
      explored: _explored,
      autoHarvestUnitIds: {
        for (final e in ref.read(autoHarvestProvider).orders.entries)
          if (e.value.isHarvest) e.key,
      },
      travellingUnitIds: {
        for (final e in ref.read(autoHarvestProvider).orders.entries)
          if (e.value.isTravel) e.key,
      },
      travelDestinations: [
        for (final e in ref.read(autoHarvestProvider).orders.entries)
          if (e.value.isTravel && gameState.units.any((u) => u.id == e.key && u.ownerID == gameState.currentPlayerId))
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
          if (ref.read(autoHarvestProvider).travelRoute(gameState, unit) case final route?) route,
      ],
      selectedUnitId: selection.selectedUnitId,
      selectedBuildingId: selection.selectedBuildingId,
      // A selected troop's tile is outlined: the whole troop, not one figure.
      selectedTilePosition: _troop?.at ?? selection.selectedTilePosition,
      // Wenn eine Einheit ausgewählt ist, übergebe die gültigen Bewegungspositionen
      validMovePositions: moves,
      founding: FoundingView.of(gameState, _known(gameState), selection.selectedUnit, reach: moves),
      exploreMarks: ExploreMark.of(gameState, ref.read(autoHarvestProvider)),
      eventMarks: EventMarks.of(gameState, gameState.currentPlayerId),
      onOverview: () {
        final now = ref.read(gameStateProvider);
        WorldOverview.show(_dialogContext, now, _known(now), _explored);
      },
      mines: gameState
          .visibleMines(gameState.currentPlayerId)
          .keys
          .map(GameState.mineKeyPosition)
          .toList(),
      onTileTap: (position) {
        if (_planSiteTapped(position)) return;
        if (_buildOnPickedWater(position)) return;
        if (_pickMarchTarget(position)) return;
        if (_sendPickedUnitTo(position)) return;
        if (_orderTroop(position)) return;
        if (_keepTroopOnMiss(position)) return;
        ref.read(gameControllerProvider).selectTile(position);
      },
      onUnitTap: (unitId) {
        final at = GameState.unitById(gameState.units, unitId)?.position;
        if (at != null && (_buildOnPickedWater(at) || _pickMarchTarget(at) || _sendPickedUnitTo(at))) return;
        ref.read(gameControllerProvider).selectUnit(unitId);
      },
      onBuildingTap: (buildingId) {
        final at = gameState.buildings.where((b) => b.id == buildingId).firstOrNull?.position;
        if (at != null && (_buildOnPickedWater(at) || _pickMarchTarget(at) || _sendPickedUnitTo(at))) return;
        ref.read(gameControllerProvider).selectBuilding(buildingId);
      },
      // Everything that belongs to another player is drawn as an opponent
      // With fog of war: only what the player sees now, and the buildings it
      // remembers (faded where it does not see now).
      enemyUnits: _known(gameState).units.where((u) => u.ownerID != gameState.currentPlayerId).toList(),
      enemyBuildings: _known(gameState).buildings.where((b) => b.ownerID != gameState.currentPlayerId).toList(),
      inSight: _inSight(gameState),
    );
  }

  // Troops (3D) ---------------------------------------------------------------

  /// The selected troop, if its leading unit is still the selected one in the
  /// same turn (any other selection, a new turn or another player ends it).
  Troop? _activeTroop(GameState state, ResolvedSelection selection) {
    final focus = _troop;
    if (focus == null) return null;
    final troop = Troop.of(state, focus.at, focus.type, state.currentPlayerId);
    final valid = _map3d &&
        selection.selectedUnitId == focus.leadId &&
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
    final state = ref.read(gameStateProvider);
    final troop = Troop.of(state, at, type, state.currentPlayerId);
    final controller = ref.read(gameControllerProvider);
    final lead = troop.lead;
    if (lead == null || troop.size == 1 || !lead.isCombatUnit) {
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
    );
    if (items.isNotEmpty) return PanelWithStrip(strip: TileStrip3D(items: items), panel: panel);
    final hint = firstCityHint(state, selection);
    if (hint != null) return PanelWithStrip(strip: hint, panel: panel);
    return panel;
  }

  /// Every wall of the row the selected wall belongs to goes up one level.
  void _upgradeWallRow(GameState state, ResolvedSelection selection) {
    final wall = selection.selectedBuilding;
    if (wall == null) return;
    final controller = ref.read(gameControllerProvider);
    final chain = WallChain.of(state, state.currentPlayerId, wall);
    final done = chain.upgradeAll(state.currentPlayerId, controller.dispatch);
    if (done > 0) _say('$done ${done == 1 ? 'wall' : 'walls'} upgraded');
  }

  /// The settler founds a city at [at]; the new city is selected at once, so
  /// what to do next (train units) is right there.
  void _foundCity(Position? at) {
    final controller = ref.read(gameControllerProvider);
    if (!controller.foundCity() || at == null) return;
    final city = ref.read(gameStateProvider).getBuildingAt(at);
    if (city != null && city.type == BuildingType.cityCenter) controller.selectBuilding(city.id);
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
    final chosen = troop.chosen(focus.count);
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
    final movers = TroopMove.movers(state, chosen, position);
    // Beyond this turn's reach: a march there.
    if (movers.isEmpty) return _offerMarch(state, troop, chosen, position);
    final me = state.currentPlayerId;
    final others = Troop.allAt(state, position, me);
    final building = state.buildings.where((b) => b.position == position && b.ownerID == me).firstOrNull;
    // A large troop next to the enemy: a slip of the finger would cost much.
    final exposed = movers.length >= 10 && _nextToEnemy(_known(state), position);
    if (movers.length < chosen.length || others.isNotEmpty || building != null || exposed) {
      setState(() {
        _troopAttack = null;
        _troopMove = _PendingMove(position, movers.length, chosen.length, others,
            building: building?.displayName, exposed: exposed);
      });
      return true;
    }
    _moveTroop(position);
    return true;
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
  void _moveTroop(Position to) {
    final state = ref.read(gameStateProvider);
    final focus = _troop;
    final troop = _activeTroop(state, ref.read(resolvedSelectionProvider));
    if (focus == null || troop == null) return;
    final chosen = troop.chosen(focus.count);
    final controller = ref.read(gameControllerProvider);
    final moved = TroopMove.execute(state, TroopMove.movers(state, chosen, to), to, controller.dispatch);
    final left = Troop.of(ref.read(gameStateProvider), focus.at, focus.type, state.currentPlayerId);
    if (left.ready.isNotEmpty && moved < troop.ready.length) {
      _refocusTroop(focus.at, focus.type, null);
    } else {
      _refocusTroop(to, focus.type, null);
    }
    final taken = _capturedAt(state, ref.read(gameStateProvider), to);
    if (taken != null) {
      _troopNotice('$moved ${troopName(focus.type, moved)} captured $taken.', good: true);
    } else {
      _troopNotice('$moved ${troopName(focus.type, moved)} moved.');
    }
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
    final owner = before.playerManager.getPlayer(was.ownerID)?.name ?? 'the enemy';
    return "$owner's city";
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
        _troopNotice('The situation changed: the forecast is updated.');
        return;
      }
      plan = again;
    }
    final done = plan.execute(ref.read(gameControllerProvider).dispatch);
    _refocusTroop(focus.at, focus.type, focus.count);
    if (done < plan.attackers.length) {
      _troopNotice('The attack stopped after $done of ${plan.attackers.length}: the game refused the next one.');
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
    if (troop == null || position == troop.at || troop.ready.isEmpty) return false;
    final occupied = state.units.any((u) => u.position == position) ||
        state.buildings.any((b) => b.position == position);
    if (occupied) return false;
    _troopNotice('Out of reach for these ${troopName(troop.type, troop.size)} this turn.');
    return true;
  }

  /// "2 Archers from (−4, 19)" for each troop that could join, and whether it does.
  /// How far a helper stands from the attacking troop, in words.
  static String _away(Position a, Position b) => switch ((a.x - b.x).abs() + (a.y - b.y).abs()) {
        0 => 'same tile',
        1 => 'next tile',
        final d => '$d tiles away',
      };

  List<(String, bool)> _helperRows(GameState state, _TroopFocus focus, Position target) {
    final troop = Troop.of(state, focus.at, focus.type, state.currentPlayerId);
    final ids = {for (final u in troop.chosen(focus.count)) u.id};
    return [
      for (final t in TroopAttack.helpers(state, target, ids))
        if (TroopAttack.reaching(state, t, target, ids).length case final n)
          ('$n ${troopName(t.type, n)} · ${_away(t.at, focus.at)}', _joined.contains((t.at, t.type))),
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
        defenderName: defender == null ? 'Target' : state.playerManager.getPlayer(defender)?.name ?? defender,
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
        movers: move.movers,
        chosen: move.chosen,
        there: [for (final t in move.there) (t.type, t.size)],
        building: move.building,
        exposed: move.exposed,
        onMove: () => _moveTroop(move.to),
        onSelectThere: move.there.isEmpty ? null : () => _selectTroop(move.to, move.there.first.type),
        onCancel: () => setState(() => _troopMove = null),
      );
    }
    if (_marchPanel(state, troop) case final marching?) return marching;
    return TroopPanel3D(
      key: ValueKey('troop-${focus.at}-${focus.type}'),
      troop: troop,
      count: focus.count,
      onCount: (count) => setState(() => _troop = focus.withCount(count)),
      onSingle: () => setState(() => _troop = null),
      onClose: () {
        setState(() => _troop = null);
        ref.read(gameControllerProvider).clearSelection();
      },
      mastery: _masteryOf(state, troop.type),
      onMastery: () => TechTree3D.show(_dialogContext, tab: TechTreeTab.mastery),
    );
  }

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

  /// The standing orders for [unit] ("Send to…" and the auto-harvest
  /// switch, auto-explore), if any is offered for it.
  Widget? _autoHarvestToggle(GameState gameState, Unit? unit) {
    if (unit == null) return null;
    final travel = TravelButton.offeredFor(gameState, unit);
    final harvest = AutoHarvestToggle.offeredFor(gameState, unit);
    final explore = AutoExploreButton.offeredFor(gameState, unit);
    final site = FoundingGoButton.offeredFor(gameState, _known(gameState), unit);
    if (!travel && !harvest && !explore && !site) return null;
    return Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (site)
        FoundingGoButton(
            key: ValueKey('founding-go-${unit.id}'), gameState: gameState, known: _known(gameState), unit: unit),
      if (travel) TravelButton(key: ValueKey('travel-${unit.id}'), gameState: gameState, unit: unit),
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
    if (!await CapitalConfirm.ask(_dialogContext, state, city)) return;
    final r = ref.read(gameControllerProvider).dispatch(MoveCapital(state.currentPlayerId, city.id));
    if (r.ok) _say('${CityArea.of(r.state).nameOf(city.id)} is your capital now.');
  }

  /// While the place of a planned building is picked: a tap on a free city
  /// tile puts the line there (or says why not). False when nothing is picked.
  bool _planSiteTapped(Position position) {
    final pick = ref.read(planSitePickProvider);
    if (pick == null) return false;
    final state = ref.read(gameStateProvider);
    final runner = ref.read(architectAutopilotProvider);
    if (!ArchitectSites.allowed(state, state.currentPlayerId, pick.type, position)) {
      _say('The ${SendBuild.nameOf(pick.type)} cannot go there. Tap a free city tile with a hammer. Opening the build plan cancels the choice.');
      return true;
    }
    ref.read(planSitePickProvider.notifier).state = null;
    if (pick.jobId != null) {
      runner.setSite(pick.cityId, pick.jobId!, position);
    } else {
      runner.add(pick.cityId, pick.type, site: position);
    }
    _say('Planned: ${SendBuild.nameOf(pick.type)} at (${position.x}, ${position.y}). It shows on the map.');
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
    _say('Tap a city tile with a hammer: the ${SendBuild.nameOf(type)} is built there.');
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
    if (unit != null && (draft != null || SendBuild.isBuilder(state, unit))) {
      final refused = AutoTravelService.check(state, unit, position);
      if (refused != null) {
        if (draft != null && position == draft.destination) return true;
        _say(TravelButton.refusalText(unit.spec.name, refused));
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
    return AutoTravelService.plannedRoute(state, d.$2, d.$1.destination, _draftRoutes);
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
      draft: draft,
      turns: _draftRoute(state)?.turns,
      preview: _ghost,
      onChoose: (build) => ctl.state = draft.choose(build),
      onCancel: () {
        ctl.state = null;
        _draftRoutes.clear();
      },
      onSend: () {
        ctl.state = null;
        _draftRoutes.clear();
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

  Widget _actionPanel(GameState gameState, ResolvedSelection selection, {bool embedded = false}) {
    return ActionPanel(
      gameState: gameState,
      selection: selection,
      embedded: embedded,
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
    // The marks of units with an auto-harvest order follow the orders.
    ref.watch(autoHarvestProvider);
    ref.watch(travelPickProvider);
    ref.watch(planSitePickProvider);
    // The computer player's digest of a round, and the hand-back of the full mode.
    ref.listen(modeRunnerProvider, (prev, next) {
      if (!mounted) return;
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
    ref.watch(wallPlanProvider);

    ref.listen<GameState>(gameStateProvider, (previous, next) {
      if (next.isGameOver && !(previous?.isGameOver ?? false)) {
        _showGameOver(next);
      }
      _trackExplored(previous, next);
      _trackRound(previous, next);
      _trackReport(previous, next);
      _trackEra(previous, next);
      _trackPromotions(previous, next);
      _trackResearchDone(previous, next);
      _trackEvents(previous, next);
      if (previous != null) _announceFinishedResearch(previous, next);
      autoHarvestOnGameChanged(ref.read(autoHarvestProvider), previous, next);
      autoUpgradeOnGameChanged(ref.read(autoUpgradeProvider), previous, next);
      autopilotHubOnGameChanged(
          ref.read(autopilotHubProvider),
          previous == null ||
              next.turn < previous.turn ||
              next.map.seed != previous.map.seed ||
              next.playerManager.playerIds.length != previous.playerManager.playerIds.length);
      autopilotAreasOnGameChanged(ref, previous, next);
      wallPlansOnGameChanged(ref.read(wallPlanProvider), previous, next);
    });
    if (_map3d) return _build3d(gameState, selection);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar with Resources and Menu
            Row(
              children: [
                // Game menu button
                _gameMenu(),
                
                // Resources panel takes the remaining space
                Expanded(
                  child: ResourcePanel(
                    resources: gameState.getPlayerResources(gameState.currentPlayerId),
                    playerName: gameState.playerManager.getPlayer(gameState.currentPlayerId)?.name,
                    playerId: gameState.currentPlayerId,
                    foodIncome: UpkeepRules.foodIncome(gameState, gameState.currentPlayerId),
                    foodUpkeep: UpkeepRules.upkeepOf(gameState, gameState.currentPlayerId),
                  ),
                ),
              ],
            ),
            
            // Game area (map)
            Expanded(
              child: Stack(
                children: [
                  // Game map
                  _withMapMode(_gameMap(gameState, selection), gameState, selection),
                  
                  // Turn information overlay
                  Positioned(
                    top: 16,
                    right: 16,
                    child: TurnInfoPanel(
                      gameState: gameState, // Übergebe den gesamten GameState
                      turn: gameState.turn, 
                      onNextTurn: () => _endTurn(gameState),
                      onJumpToFirstCity: () {
                        ref.read(gameControllerProvider).jumpToFirstCity();
                      },
                      onJumpToEnemyHQ: _knowsEnemyCity(gameState) ? () => _jumpToEnemyCity(gameState) : null,
                    ),
                  ),
                ],
              ),
            ),
            
            // Bottom action panel (or what a unit about to be sent builds)
            if (_sendBuildSheet(gameState) case final sheet?)
              Theme(
                data: HudStyle.theme(Theme.of(context)),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.5),
                  child: SingleChildScrollView(child: sheet),
                ),
              )
            else
              _actionPanel(_known(gameState), selection),
          ],
        ),
      ),
      // ADDED: Floating action button for multiplayer player switching
      floatingActionButton: Consumer(
        builder: (context, ref, child) {
          final gameState = ref.watch(gameStateProvider);
          
          return FloatingActionButton.extended(
            onPressed: _switchToNextPlayer,
            backgroundColor: gameState.isCurrentPlayerHuman ? Colors.blue : Colors.red,
            icon: Icon(
              gameState.isCurrentPlayerHuman ? Icons.person : Icons.computer,
              color: Colors.white,
            ),
            label: Text(
              'Current: ${playerName(gameState, gameState.currentPlayerId)}',
              style: const TextStyle(color: Colors.white),
            ),
          );
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.miniEndFloat,
    );
  }
}

// Multiplayer Setup Dialog
class _MultiplayerSetupDialog extends ConsumerStatefulWidget {
  @override
  ConsumerState<_MultiplayerSetupDialog> createState() => _MultiplayerSetupDialogState();
}

class _MultiplayerSetupDialogState extends ConsumerState<_MultiplayerSetupDialog> {
  final List<PlayerConfig> _playerConfigs = [
    PlayerConfig.human('Player 1'),
    PlayerConfig.human('Player 2'),
  ];

  void _addPlayer() {
    setState(() {
      _playerConfigs.add(PlayerConfig.human('Player ${_playerConfigs.length + 1}'));
    });
  }

  void _removePlayer(int index) {
    if (_playerConfigs.length > 2) {
      setState(() {
        _playerConfigs.removeAt(index);
      });
    }
  }

  void _togglePlayerType(int index) {
    setState(() {
      final config = _playerConfigs[index];
      _playerConfigs[index] = PlayerConfig(
        name: config.name,
        isAI: !config.isAI,
        playerId: config.playerId,
      );
    });
  }

  void _setupMultiplayerGame() async {
    final initService = ref.read(initGameForGuiServiceProvider);
    
    final success = await initService.initCustomGame(
      playerConfigs: _playerConfigs,
    );
    
    if (success && mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Multiplayer game started with ${_playerConfigs.length} players!'),
          backgroundColor: Colors.green,
        ),
      );
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to start multiplayer game'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Setup Multiplayer Game'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Configure players for the game:'),
            const SizedBox(height: 16),
            
            // Player list
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _playerConfigs.length,
                itemBuilder: (context, index) {
                  final config = _playerConfigs[index];
                  return Card(
                    child: ListTile(
                      leading: Icon(
                        config.isAI ? Icons.computer : Icons.person,
                        color: config.isAI ? Colors.red : Colors.blue,
                      ),
                      title: TextFormField(
                        initialValue: config.name,
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          hintText: 'Player name',
                        ),
                        onChanged: (value) {
                          _playerConfigs[index] = PlayerConfig(
                            name: value,
                            isAI: config.isAI,
                            playerId: config.playerId,
                          );
                        },
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: config.isAI,
                            onChanged: (_) => _togglePlayerType(index),
                          ),
                          if (_playerConfigs.length > 2)
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _removePlayer(index),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            
            const SizedBox(height: 16),
            
            // Add player button
            if (_playerConfigs.length < 6)
              OutlinedButton.icon(
                onPressed: _addPlayer,
                icon: const Icon(Icons.add),
                label: const Text('Add Player'),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _setupMultiplayerGame,
          child: const Text('Start Game'),
        ),
      ],
    );
  }
}

// Player Management Dialog
class _PlayerManagementDialog extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gameController = ref.watch(gameControllerProvider);
    final gameState = ref.watch(gameStateProvider);
    final allPlayerIds = gameController.getAllPlayerIds();

    return AlertDialog(
      title: const Text('Player Management'),
      content: SizedBox(
        width: 350,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Current Game: Multiplayer'),
            const SizedBox(height: 16),
            
            // Current player info
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: gameState.isCurrentPlayerHuman 
                    ? Colors.blue.withOpacity(0.1) 
                    : Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: gameState.isCurrentPlayerHuman ? Colors.blue : Colors.red,
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(
                        gameState.isCurrentPlayerHuman ? Icons.person : Icons.computer,
                        color: gameState.isCurrentPlayerHuman ? Colors.blue : Colors.red,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Current Player: ${playerName(gameState, gameState.currentPlayerId)}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Text('Units: ${gameController.currentPlayerUnits.length}'),
                      Text('Buildings: ${gameController.currentPlayerBuildings.length}'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            
            // Player list
            const Text('All Players:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: allPlayerIds.length,
                itemBuilder: (context, index) {
                  final playerId = allPlayerIds[index];
                  final isHuman = gameState.isHumanPlayer(playerId);
                  final isCurrent = playerId == gameState.currentPlayerId;
                  final player = gameState.playerManager.getPlayer(playerId);
                  
                  return Card(
                    color: isCurrent ? (isHuman ? Colors.blue.withOpacity(0.1) : Colors.red.withOpacity(0.1)) : null,
                    child: ListTile(
                      leading: Icon(
                        isHuman ? Icons.person : Icons.computer,
                        color: isHuman ? Colors.blue : Colors.red,
                      ),
                      title: Text(
                        player?.name ?? playerId,
                        style: TextStyle(
                          fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      subtitle: Text(
                        '${isHuman ? 'Human' : 'AI'} • Points: ${shortAmount(ScoreService.getPlayerPoints(gameState, playerId))}',
                      ),
                      trailing: isCurrent 
                          ? const Icon(Icons.star, color: Colors.amber)
                          : IconButton(
                              icon: const Icon(Icons.switch_account),
                              onPressed: () {
                                gameController.switchToPlayer(playerId);
                                Navigator.of(context).pop();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Now playing: ${playerName(gameState, playerId)}')),
                                );
                              },
                            ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (gameState.isMultiplayer)
          OutlinedButton.icon(
            onPressed: () {
              gameController.switchToNextPlayer();
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Now playing: ${playerName(ref.read(gameStateProvider), gameController.currentPlayerId)}')),
              );
            },
            icon: const Icon(Icons.skip_next),
            label: const Text('Next Player'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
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

  const _PendingMove(this.to, this.movers, this.chosen, this.there, {this.building, this.exposed = false});
}
