import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';
import 'support/bot.dart';
import 'support/solutions_modern.dart';
import 'support/solutions_ww1.dart';
import 'support/solutions_ww2.dart';
import 'package:game_ai/internals.dart';

/// No way past the army: in the three great finales nobody wins by sending a part of the army straight at the enemy
/// general and breaking an army that has not been fought.
void main() {
  final all = [...ww1Missions, ...ww2Missions, ...modernMissions];
  final sols = {...ww1Solutions, ...ww2Solutions, ...modernSolutions};
  setUpAll(() { Campaign.install(); for (final m in all) { ObjectiveLibrary.register(m.id, m.objectives!); final s = m.start as PlacedStart; Maps.register(s.mapId, SketchWorld(s.rows)); } CentralPlayers.verbose = false; });
  final groups = <String, bool Function(Unit)>{
    'air': (u) => u.isAir, 'fast': (u) => const {UnitType.dragoon, UnitType.tank, UnitType.mainBattleTank, UnitType.airship}.contains(u.type),
    'all': (u) => u.type != UnitType.commander, 'sea': (u) => u.isNaval,
  };
  test('varga_10: their general is on the field from the start, and his army is fought before it breaks', () {
    GameRng.seed(5);
    final bot = Bot.of(all.firstWhere((m) => m.id == 'varga_10'));
    expect(bot.state.scenario!.objectives!.tags['general'], isNotEmpty);
    final smart = sols['varga_10']!();
    bot.play((b) {
      final objectives = b.state.scenario!.objectives!;
      final living = b.state.units.map((u) => u.id).toSet();
      if (objectives.fired.contains('break')) return;
      expect(objectives.tags['general']!.any(living.contains), isTrue, reason: 'round ${b.state.turn}');
      smart(b);
    }, rounds: 95);
  });

  for (final id in ['foch_10', 'ike_10', 'varga_10']) {
    for (final from in ['start', 'last']) {
      for (final MapEntry(key: name, value: who) in groups.entries) {
        test('$id: $name units at the general from the ${from == 'start' ? 'first round' : 'last act'}', () {
          GameRng.seed(5);
          final m = all.firstWhere((m) => m.id == id);
          final bot = Bot.of(m);
          final smart = sols[id]!();
          // How many of the army still stood, and how many there were, the last time the general was seen.
          var fought = true;
          void watch(Bot b) {
            final objectives = b.state.scenario!.objectives!;
            final army = {for (final g in m.objectives!.battle!.army) ...?objectives.tags[g]};
            final living = b.state.units.map((u) => u.id).toSet();
            if (objectives.tags['general']?.any(living.contains) ?? false) fought = army.any((u) => !living.contains(u));
          }

          final v = bot.play((b) {
            watch(b);
            final stage = b.state.scenario!.objectives!.stage;
            final g = b.state.scenario!.objectives!.tags['general'];
            final general = g == null ? null : b.state.units.where((u) => g.contains(u.id)).firstOrNull;
            final go = (from == 'start' || stage == m.objectives!.stages.last.id);
            if (!go || general == null) { smart(b); return; }
            final ids = [for (final u in b.mine()) if (u.isCombatUnit && who(u)) u.id];
            b.strike(ids);
            for (final i in ids) {
              final u = b.unit(i);
              if (u == null) continue;
              // Aircraft on a base fly from it: at him if he is within their radius, else they move up to a nearer base.
              if (AirBases.isBased(u)) {
                b.fly(i, first: [general.position], only: true);
                final bases = AirBases.positionsOf(b.state, b.me)..sort((a, c) => Bot.distance(a, general.position).compareTo(Bot.distance(c, general.position)));
                if (b.unit(i) != null && bases.isNotEmpty && bases.first != u.position) b.run(AirRelocate(b.me, [i], bases.first));
                continue;
              }
              b.march(i, general.position);
              b.strike([i]);
            }
          }, rounds: m.objectives!.roundLimit! + 5);
          final objectives = bot.state.scenario!.objectives!;
          final gone = objectives.tags['general'] != null && !bot.state.units.any((u) => objectives.tags['general']!.contains(u.id));
          // A general who fell (or fled with his army) was never taken from an army that stood untouched.
          if (gone) expect(fought, isTrue, reason: 'won ${v?.won} round ${v?.round}');
        }, timeout: const Timeout(Duration(minutes: 10)));
      }
    }
  }
}
