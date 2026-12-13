import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

/// The game the screenshots show: a seeded game on a Huge map with a city
/// spacing of 12, played by Medium computer players for [rounds] rounds, then
/// seen from the first seat ("You"), which the computer played as well so
/// that it has several cities.
GameState playedGame({int seed = 5, int rounds = 45, int opponents = 2, StartDistance dist = StartDistance.near}) {
  GameRng.seed(seed);
  TurnOrchestrator.verbose = false;
  final c = ProviderContainer();
  final init = c.read(initGameForGuiServiceProvider);
  init.initAITestGame(aiPlayerCount: 0, distance: dist); // sets the spawn distance
  init.initCustomGame(playerConfigs: [
    PlayerConfig.ai('You', playerId: 'ai_player_1'),
    for (var i = 2; i <= opponents + 1; i++) PlayerConfig.ai('Rival ${i - 1}', playerId: 'ai_player_$i'),
  ]);
  final notifier = c.read(gameStateProvider.notifier);
  notifier.setCityGap(CitySpacing.wide.gap);
  for (var i = 1; i <= opponents + 1; i++) {
    notifier.setAiPlayerProfile('ai_player_$i', AiDifficulty.medium.profile);
  }
  for (var i = 0; i < rounds && !c.read(gameStateProvider).isGameOver; i++) {
    c.read(gameControllerProvider).endTurn();
  }
  c.read(gameControllerProvider).switchToPlayer('ai_player_1');
  final s = c.read(gameStateProvider);
  c.dispose();
  return s;
}

/// [s] with the first seat's player turned into the human player "You".
GameState withHuman(GameState s, String id) {
  final players = Map<String, Player>.of(s.playerManager.players);
  final p = players[id]!;
  players[id] = Player(
    id: p.id,
    name: 'You',
    type: PlayerType.human,
    resources: p.resources,
    points: p.points,
    glory: p.glory,
    kills: p.kills,
    losses: p.losses,
    isActive: p.isActive,
    faction: p.faction,
    metadata: p.metadata,
  );
  return s.copyWith(playerManager: PlayerManager(players: players));
}

/// A game with deep diplomacy: the player's seat ("You", played by the
/// computer for [rounds] rounds like the others, then taken over) and three
/// Medium computer players, on a Near map with a city spacing of 8.
GameState diplomacyGame({int seed = 1, int rounds = 100, int opponents = 3}) {
  GameRng.seed(seed);
  TurnOrchestrator.verbose = false;
  final c = ProviderContainer();
  final init = c.read(initGameForGuiServiceProvider);
  init.initAITestGame(aiPlayerCount: 0, distance: StartDistance.near);
  init.initCustomGame(playerConfigs: [
    PlayerConfig.ai('You', playerId: 'ai_player_1'),
    for (var i = 2; i <= opponents + 1; i++) PlayerConfig.ai('Rival ${i - 1}', playerId: 'ai_player_$i'),
  ]);
  final notifier = c.read(gameStateProvider.notifier);
  notifier.setCityGap(CitySpacing.normal.gap);
  notifier.setDiplomacyDeep(true);
  for (var i = 1; i <= opponents + 1; i++) {
    notifier.setAiPlayerProfile('ai_player_$i', AiDifficulty.medium.profile);
  }
  for (var i = 0; i < rounds && !c.read(gameStateProvider).isGameOver; i++) {
    c.read(gameControllerProvider).endTurn();
  }
  c.read(gameControllerProvider).switchToPlayer('ai_player_1');
  final s = c.read(gameStateProvider);
  c.dispose();
  return s;
}

/// A game nobody has played yet, in the world [style] (the map and the start
/// are what the screenshots of the world styles compare).
GameState freshGame({int seed = 5, WorldStyle style = WorldStyle.realistic}) {
  GameRng.seed(seed);
  TurnOrchestrator.verbose = false;
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initSinglePlayerGame(
      setup: GameSetup(levels: const ['easy', 'easy'], distance: StartDistance.near, worldStyle: style));
  final s = c.read(gameStateProvider);
  c.dispose();
  return s;
}
