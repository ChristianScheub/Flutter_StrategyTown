import 'package:riverpod/riverpod.dart';
import 'package:game_core/game_core.dart';

/// What the AIs ended up with: techs and unit types. dart run tool/ai_units.dart [turns] [seed] [players] [level]
void main(List<String> args) {
  TurnOrchestrator.verbose = false;
  final turns = args.isNotEmpty ? int.parse(args[0]) : 150;
  GameRng.seed(args.length > 1 ? int.parse(args[1]) : 4);
  final players = args.length > 2 ? int.parse(args[2]) : 2;
  final level = AiDifficulty.byName(args.length > 3 ? args[3] : 'easy') ?? AiDifficulty.easy;
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players, worldStyle: args.contains('--classic') ? WorldStyle.classic : WorldStyle.realistic);
  c.read(gameStateProvider.notifier).setAiProfile(level.profile);
  final ctl = c.read(gameControllerProvider);
  for (var i = 0; i < turns && !c.read(gameStateProvider).isGameOver; i++) {
    ctl.endTurn();
  }
  final s = c.read(gameStateProvider);
  print('turn ${s.turn} gameOver=${s.isGameOver} winner=${s.winnerId}');
  for (final id in s.playerManager.playerIds) {
    final types = <String, int>{};
    for (final u in s.units.where((u) => u.ownerID == id)) {
      types[u.type.name] = (types[u.type.name] ?? 0) + 1;
    }
    final b = <String, int>{};
    for (final x in s.buildings.where((x) => x.ownerID == id)) {
      b[x.type.name] = (b[x.type.name] ?? 0) + 1;
    }
    print('$id techs=${s.researchOf(id).completed.toList()..sort()}');
    print('   units=$types');
    print('   buildings=$b food=${s.getPlayerResources(id).getAmount(ResourceType.food)} net=${UpkeepRules.netFood(s, id)}');
  }
}
