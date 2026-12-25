import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

void main() {
  TurnOrchestrator.verbose = false;
  final maps = {
    'plains 48, 2': (const MapRecipe(shape: MapShape.plains, seed: 1, water: 0), 2),
    'two valleys 64, 4': (const MapRecipe(shape: MapShape.twoValleys, seed: 2, size: 64), 4),
    'lakes 64, 4': (const MapRecipe(shape: MapShape.lakes, seed: 3, size: 64, water: 70), 4),
    'island 48, 2 wet': (const MapRecipe(shape: MapShape.island, seed: 4, water: 100, mountains: 80), 2),
    '96, 9': (const MapRecipe(shape: MapShape.lakes, seed: 5, size: 96), 9),
  };
  for (final e in maps.entries) {
    var sides = 0, grown = 0;
    final watch = Stopwatch()..start();
    for (var game = 0; game < (e.value.$2 == 9 ? 3 : 10); game++) {
      GameRng.seed(100 + game);
      final c = ProviderContainer();
      final map = MapShapes.generate(e.value.$1.copyWith(seed: e.value.$1.seed + game * 17), places: e.value.$2);
      final places = map.starts.length;
      c.read(gameStarterProvider).startPlan(CirclePlan(
          defaultProfile: AiDifficulty.medium.profile,
          seats: [for (var i = 1; i <= places; i++) Seat.ai('A$i', id: 'ai_player_$i', level: 'medium')],
          radius: 10,
          currentId: 'ai_player_1',
          drawn: map));
      for (var i = 0; i < 60 && !c.read(gameStateProvider).isGameOver; i++) {
        c.read(gameControllerProvider).endTurn();
      }
      final s = c.read(gameStateProvider);
      for (var i = 1; i <= places; i++) {
        sides++;
        if (s.buildings.whereType<CityCenter>().where((b) => b.ownerID == 'ai_player_$i').length >= 2) grown++;
      }
      c.dispose();
    }
    print('${e.key}: $grown of $sides sides with a second city by round 60 (${watch.elapsed.inSeconds} s)');
  }
}
