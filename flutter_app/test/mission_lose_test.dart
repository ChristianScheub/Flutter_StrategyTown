// A player of a mission is told how it is lost, and at the end what lost it.
import 'package:flutter_city_frontend/ui3d/hud/game_end_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

void main() {
  setUpAll(Campaign.install);

  GameState start() => ScenarioStart.build(Campaign.byId('foch_01')!.resolve(const GameSetup()), worldSeed: 1).state;
  Unit commanderOf(GameState s) => s.units.firstWhere((u) => u.ownerID == s.currentPlayerId && u.type == UnitType.commander);

  GameState lost(GameState s) {
    var next = s;
    for (var i = 0; i < 3 && !next.isGameOver; i++) {
      next = TurnService.finishRound(next);
    }
    expect(next.isGameOver, isTrue);
    return next;
  }

  test('the end of a lost mission says what lost it', () {
    final s = start();
    final commander = commanderOf(s);
    final noCommander = GameEndData.of(lost(s.copyWith(units: [for (final u in s.units) if (u.id != commander.id) u])));
    expect(noCommander.why, contains('This happened:\nYour commander falls'));

    final small = s.copyWith(units: [for (final u in s.units) if (u.ownerID != s.currentPlayerId || u.id == commander.id) u]);
    expect(GameEndData.of(lost(small)).why, contains('This happened:\nFewer than 12 units are left'));
  });

  test('the texts of the crossing name the units and rounds the rules ask for', () {
    final mission = Campaign.byId('foch_01')!.objectives!;
    final closing = mission.triggers.firstWhere((t) => t.id == 'closing');
    final units = ((closing.when as AllOf).of.last as Not).of as Units;
    expect((units.min, closing.warning), (3, 4), reason: 'campaign:foch_01.notice.* and the rearguard hint say 3 and 4');
  });
}
