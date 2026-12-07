import 'package:riverpod/riverpod.dart';
import 'package:game_core/game_core.dart';

/// Headless-Simulation: passiver Mensch, KI laeuft N Runden. Gibt Statistik aus.
void main(List<String> args) {
  final turns = args.isNotEmpty ? int.parse(args[0]) : 60;
  final every = args.length > 1 ? int.parse(args[1]) : 10;
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initSinglePlayerGame();
  final ctl = c.read(gameControllerProvider);
  void report() {
    final s = c.read(gameStateProvider);
    final f = s.enemyFaction;
    final buf = StringBuffer('T${s.turn}: ');
    for (final id in s.playerManager.playerIds) {
      final u = s.units.where((x) => x.ownerID == id).length;
      final b = s.buildings.where((x) => x.ownerID == id).length;
      buf.write('[$id u=$u b=$b] ');
    }
    if (f != null) {
      final cities = f.buildings.where((b) => b.type == BuildingType.cityCenter).length;
      buf.write('[enemyFaction u=${f.units.length} b=${f.buildings.length} cities=$cities strat=${f.currentStrategy}]');
    }
    print(buf);
  }
  report();
  for (var i = 0; i < turns; i++) {
    ctl.endTurn();
    if ((i + 1) % every == 0) report();
  }
}
