import 'package:riverpod/riverpod.dart';
import 'package:game_core/src/models/ai/ai_setting.dart';
import 'package:game_core/src/ports/computer_players.dart';
import 'package:game_core/src/services/game/default_players.dart';
import 'package:game_core/src/models/resource/resource.dart';
import 'package:game_core/src/models/game/game_state.dart';
import 'package:game_core/src/models/game/game_events.dart';
import 'package:game_core/src/models/map/position.dart';
import 'package:game_core/src/models/buildings/building.dart';
import 'package:game_core/src/models/units/unit.dart';
import 'package:game_core/src/services/game/selection_service.dart';
import 'package:game_core/src/services/game/building_service.dart';
import 'package:game_core/src/services/game/unit_training_service.dart';
import 'package:game_core/src/services/game/turn_service.dart';
import 'package:game_core/src/services/game/camera_service.dart';
import 'package:game_core/src/commands/commands.dart';
import 'package:game_core/src/rules/rules.dart';
import 'package:game_core/src/services/game/selection.dart';
import 'package:game_core/src/models/game/game_setup.dart';
import 'package:game_core/src/scenario/kit.dart';


/// True while a round is being ended in steps ([GameStateNotifier.nextTurnAsync]).
final turnRunningProvider = StateProvider<bool>((ref) => false);

/// How many games have entered the notifier through [GameStateNotifier.adoptGame] (every start and every load): raised by
/// every one, after its state is set, so that a listener reads the new game and can tell it from a round of the same game
/// without guessing from the sequence of states. The screens begin their picture, recording and autosaver again on it. It
/// is not part of the game state (no effect on a save or a checksum).
final gameGenerationProvider = StateProvider<int>((ref) => 0);

final gameStateProvider = StateNotifierProvider<GameStateNotifier, GameState>(
  (ref) => GameStateNotifier(ref),
);

class GameStateNotifier extends StateNotifier<GameState> {
  GameStateNotifier(this.ref) : super(GameState.empty()) {
    _initializeServices();
  }

  final Ref ref;
  
  // Service instances
  late final SelectionService _selectionService;
  late final BuildingService _buildingService;
  late final UnitTrainingService _unitTrainingService;
  late final TurnService _turnService;
  late final CameraService _cameraService;

  void _initializeServices() {
    _selectionService = SelectionService(this);
    _buildingService = BuildingService(this);
    _unitTrainingService = UnitTrainingService(this);
    _turnService = TurnService(this);
    _cameraService = CameraService(this, ref);
  }

  // Selection lives in its own provider, not in the game state
  Selection get selection => ref.read(selectionProvider);
  void setSelection(Selection selection) =>
      ref.read(selectionProvider.notifier).set(selection);

  /// The command whose result is being told to the listeners of the state right now (null: the state changed otherwise).
  /// For a listener that has to know what was done, such as which building a new unit was trained in.
  GameCommand? get commandBeingApplied => _applying;
  GameCommand? _applying;

  /// Applies a command through the single executor and stores the result.
  ActionResult dispatch(GameCommand command) {
    // While a round is under way (see [nextTurnAsync]) the state is not ours.
    if (_turnRunning) return ActionResult.fail(state, ActionError.cannotAct);
    final result = executeCommand(state, command);
    if (result.ok) {
      // (a listener may give a command of its own: the one before is put back after it)
      final outer = _applying;
      _applying = command;
      try {
        updateState(result.state);
      } finally {
        _applying = outer;
      }
      setSelection(selection.prunedFor(result.state));
    }
    return result;
  }

  /// Phase each AI player chose in its latest turn (for debugging).
  Map<String, String> get aiPhases => _turnService.aiPhases;
  Map<String, String> get aiDoctrines => _turnService.aiDoctrines;
  /// The rule-based agents with their latest plan (for analysing games).
  Map<String, RuleBasedAgent> get ruleAgents => _turnService.ruleAgents;

  /// The rule logic of every computer player, network players included (for the simulation tools).
  Map<String, RuleBasedAgent> get allRuleLogic => _turnService.allRuleLogic;

  /// The computer players of the running game.
  ComputerPlayers get computerPlayers => _turnService.computerPlayers;

  /// Every computer player plays [setting] from its next turn on.
  void setAiSetting(AiSetting setting) {
    _turnService.setAiSetting(setting);
    final ai = [for (final p in state.playerManager.allPlayers) if (p.isAI) p.id];
    state = state.copyWith(
        aiLevels: {for (final id in ai) id: setting.level.name}, aiStyles: _stylesWith(state.aiStyles, ai, setting.style));
    GameRecorder.active?.levels(state);
  }

  /// [playerId] plays [setting] from its next turn on.
  void setAiPlayerSetting(String playerId, AiSetting setting) {
    _turnService.forgetDials(playerId);
    state = state.copyWith(
      aiLevels: {...state.aiLevels, playerId: setting.level.name},
      aiStyles: _stylesWith(state.aiStyles, [playerId], setting.style),
    );
    GameRecorder.active?.levels(state);
  }

  /// Difficulty of the rule-based AI players.
  AiProfile get aiProfile => _turnService.aiProfile;
  void setAiProfile(AiProfile profile) {
    _turnService.setAiProfile(profile);
    final name = profile.level.name;
    final ai = [for (final p in state.playerManager.allPlayers) if (p.isAI) p.id];
    // No player has a profile of its own after this, so none has a play style of its own either.
    state = state.copyWith(aiLevels: {for (final id in ai) id: name}, aiStyles: _stylesWith(state.aiStyles, ai, null));
    // Hand-made dials are no level: the state cannot name them, so each player keeps them as its own.
    if (!identical(profile, profile.level.profile)) {
      for (final id in ai) {
        _turnService.setAiPlayerProfile(id, profile);
      }
    }
    GameRecorder.active?.levels(state);
  }

  /// [styles] with the fixed play style [doctrine] noted for [players] (or removed, when there is none): a play style lives
  /// only in the profile, so the game state records it for a save to keep it (`GameState.aiStyles`).
  static Map<String, String> _stylesWith(Map<String, String> styles, Iterable<String> players, String? doctrine) {
    final next = {...styles};
    for (final id in players) {
      doctrine == null ? next.remove(id) : next[id] = doctrine;
    }
    return next;
  }

  AiProfile aiProfileOf(String playerId) => _turnService.aiProfileOf(playerId);

  void setAiPlayerProfile(String playerId, AiProfile profile) {
    _turnService.setAiPlayerProfile(playerId, profile);
    state = state.copyWith(
      aiLevels: {...state.aiLevels, playerId: profile.level.name},
      aiStyles: _stylesWith(state.aiStyles, [playerId], profile.fixedDoctrine),
    );
    GameRecorder.active?.levels(state);
  }

  /// Switches fog of war on or off (when a game is set up; see GameState.fogOfWar).
  void setFogOfWar(bool on) => state = SetupOptions.fogOfWar(state, on);
  void setResearchVictory(bool on) => state = SetupOptions.researchVictory(state, on);

  /// Applies every option of [setup] to the game (fog of war, city spacing, diplomacy, events, sky): what a start does
  /// after the players are placed. The setters below do one option each, through the same functions.
  void applySetupOptions(GameSetup setup) => state = SetupOptions.apply(state, setup);

  /// Sets the least distance between two city centres (when a game is set up;
  /// see GameState.cityGap).
  void setCityGap(int gap) => state = SetupOptions.cityGap(state, gap);

  /// Sets how often random events happen (when a game is set up; see
  /// GameState.eventFrequency).
  void setEventFrequency(EventFrequency frequency) => state = SetupOptions.eventFrequency(state, frequency);

  /// Sets how often the sky strikes (see GameState.skyFrequency).
  void setSkyFrequency(EventFrequency frequency) => state = SetupOptions.skyFrequency(state, frequency);

  /// Starts a fresh, empty game and forgets AI agent memory.
  void startNewGame() {
    _turnService.reset();
    state = GameState.empty();
  }

  // State management
  void updateState(GameState newState) {
    state = newState;
  }

  /// The one way a game enters the notifier: a start, a load, a replay. It forgets the agents of the game before (the
  /// computer players read their levels and play styles from the state; the default setting stays), sets the state and
  /// raises the [gameGenerationProvider]. The selection of the game before is dropped (it lives apart from the state and
  /// would name a unit of the old game). With [emitEmpty] the empty state comes first, as [startNewGame] does it: the
  /// listeners that tell a restart of the same players from a round by the number of players (the autopilot hub) need it;
  /// the screens listen to the generation and do not. A load has never emitted it.
  void adoptGame(StartedGame game, {bool emitEmpty = false}) {
    _turnService.reset();
    setSelection(Selection.none);
    if (emitEmpty) state = GameState.empty();
    state = game.state;
    ref.read(gameGenerationProvider.notifier).state++;
  }

  // Load and save operations
  /// Loads a saved game: its computer players play on the levels and play styles the state records (`aiLevels`, `aiStyles`).
  void loadGameState(GameState gameState) => adoptGame(StartedGame(state: gameState));

  // Delegate to services
  void moveCamera(Position newPosition) => _cameraService.moveCamera(newPosition);
  void jumpToFirstCity() => _cameraService.jumpToFirstCity();
  void jumpToEnemyHeadquarters() => _cameraService.jumpToEnemyHeadquarters();
  void jumpToFirstSettler() => _cameraService.jumpToFirstSettler();
  
  void selectUnit(String unitId) => _selectionService.selectUnit(unitId);
  void selectBuilding(String buildingId) => _selectionService.selectBuilding(buildingId);
  void selectTile(Position position) => _selectionService.selectTile(position);
  void clearSelection() => _selectionService.clearSelection();
  
  void selectBuildingToBuild(BuildingType type) => _selectionService.selectBuildingToBuild(type);
  void selectUnitToTrain(UnitType type) => _selectionService.selectUnitToTrain(type);
  
  ActionResult buildBuilding(Position position) => _buildingService.buildBuilding(position);
  ActionResult trainUnit(UnitType unitType) => _unitTrainingService.trainUnit(unitType);
  ActionResult trainUnitIn(String buildingId, UnitType unitType) =>
      _unitTrainingService.trainUnitIn(buildingId, unitType);
  
  void playSide(String playerId, AiSetting setting) => _turnService.playSide(playerId, setting);
  void releaseSide(String playerId) => _turnService.releaseSide(playerId);

  void nextTurn() {
    if (_turnRunning) return;
    _turnService.nextTurn();
  }

  bool _turnRunning = false;

  /// Ends the round in steps, giving the screen time to draw between them
  /// ([turnRunningProvider] is true meanwhile and commands are refused). Gives
  /// the same game as [nextTurn].
  Future<void> nextTurnAsync() async {
    if (_turnRunning || state.isGameOver) return;
    _turnRunning = true;
    ref.read(turnRunningProvider.notifier).state = true;
    try {
      await _turnService.nextTurnAsync();
    } finally {
      _turnRunning = false;
      ref.read(turnRunningProvider.notifier).state = false;
    }
  }
  /// The selected unit attacks whatever hostile unit or building is at [targetPosition].
  ActionResult attackEnemyTarget(Position targetPosition) {
    final unitId = selection.unitId;
    if (unitId == null) return ActionResult.fail(state, ActionError.unitNotFound);
    return dispatch(Attack(state.currentPlayerId, unitId, targetPosition));
  }

  // Actions delegate to the rule layer (see lib/src/rules) and return why they failed.
  ActionResult foundCity() => _buildingService.foundCity();
  ActionResult harvestResource() => _buildingService.harvestResource();
  ActionResult upgradeBuilding() => _buildingService.upgradeBuilding();
  ActionResult repairWall() => _buildingService.repairWall();
  /// Starts [techId] at a given university (used by the research tree screen).
  ActionResult startResearchAt(String universityId, String techId) =>
      dispatch(StartResearch(state.currentPlayerId, universityId, techId));
  /// Exchanges resources at one of my markets (2:1).
  ActionResult exchange(String marketId, ResourceType from, ResourceType to, int amount) =>
      dispatch(Exchange(state.currentPlayerId, marketId, from, to, amount));
  ActionResult layMine() => _buildingService.layMine();
  ActionResult demolish() => _buildingService.demolish();
  ActionResult buildOnWater(BuildingType type, Position target) =>
      _buildingService.buildOnWater(type, target);
  ActionResult startResearch(String techId) => _buildingService.startResearch(techId);

  ActionResult buildFarm() => _buildingService.buildWithSelectedUnit(BuildingType.farm);
  ActionResult buildLumberCamp() => _buildingService.buildWithSelectedUnit(BuildingType.lumberCamp);
  ActionResult buildMine() => _buildingService.buildWithSelectedUnit(BuildingType.mine);
  ActionResult buildBarracks() => _buildingService.buildWithSelectedUnit(BuildingType.barracks);
  ActionResult buildDefensiveTower() => _buildingService.buildWithSelectedUnit(BuildingType.defensiveTower);
  ActionResult buildSelected(BuildingType type) => _buildingService.buildWithSelectedUnit(type);
  ActionResult buildWall() => _buildingService.buildWithSelectedUnit(BuildingType.wall);

  void selectUnitForDetails(String unitId) => _selectionService.selectUnitForDetails(unitId);
}
