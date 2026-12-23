import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/rules/army_strengths.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

/// Two shortcuts of the computer players, checked against the long way on the states of a game.
void main() {
  /// Europe 2020 played for a while by the computer players, one state per round.
  Iterable<GameState> game(int rounds) sync* {
    GameRng.seed(5);
    TurnOrchestrator.verbose = false;
    final c = ProviderContainer();
    c.read(gameStarterProvider).startNow(europe2020, const GameSetup(levels: ['hardRules']), faction: 'DEU');
    var state = c.read(gameStateProvider);
    final orchestrator = TurnOrchestrator(profile: AiDifficulty.hardRules.profile);
    for (var i = 0; i < rounds; i++) {
      state = TurnService.finishRound(orchestrator.runAiPlayers(state), recordRound: true);
      yield state;
    }
  }

  test('no way leads to the city of a player one is not at war with', () {
    final state = game(12).last;
    final players = state.activePlayerIds;
    var asked = 0;
    for (final city in state.buildings.where((b) => b.type == BuildingType.cityCenter).take(40)) {
      for (final other in players) {
        if (other == city.ownerID || DiplomacyRules.atWar(state, other, city.ownerID)) continue;
        if (CombatRules.hostileBuildingAt(state, other, city.position) != null) continue;
        final start = state.buildings.where((b) => b.ownerID == other).firstOrNull;
        if (start == null) continue;
        final probe = UnitFactory.createUnit(UnitType.soldierTroop, start.position, ownerID: other);
        final world = state.copyWith(units: [probe]);
        expect(PathFinder.path(world, probe, city.position, maxNodes: 6000), isNull,
            reason: '$other to ${city.ownerID} at ${city.position}');
        asked++;
      }
    }
    expect(asked, greaterThan(100));
  });

  test('army strengths followed from list to list equal those added up anew', () {
    Map<String, double> anew(GameState s) {
      final out = <String, double>{};
      for (final u in s.units) {
        if (u.isCombatUnit && u.type != UnitType.commander) {
          out[u.ownerID] = (out[u.ownerID] ?? 0.0) + AiView.powerOf(s, u);
        }
      }
      return out;
    }

    for (final state in game(15)) {
      expect(ArmyStrengths.of(state), anew(state));
      final units = state.units;
      // One unit gone (first, middle, last), one come, two changed places.
      for (final i in [0, units.length ~/ 2, units.length - 1]) {
        final without = state.copyWith(units: [...units]..removeAt(i));
        expect(ArmyStrengths.of(without), anew(without));
        final added = state.copyWith(units: [...without.units, units[i]]);
        expect(ArmyStrengths.of(added), anew(added));
      }
      final swapped = [...units];
      swapped[0] = units.last;
      swapped[swapped.length - 1] = units.first;
      final other = state.copyWith(units: swapped);
      expect(ArmyStrengths.of(other), anew(other));
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
