import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/testing/covert.dart' show Issued, me, other, pos, recording, unit, world;
import 'package:game_core/testing/covert_crossing.dart' as border;
import 'package:game_core/testing/cyber.dart' as lab;
import 'package:game_core/testing/espionage.dart' show setupSpy;
import 'package:test/test.dart';

import '../support/covert.dart' show planOf;
import '../support/cyber.dart' as lab;

void main() {
  setUp(() => GameRng.seed(17));

  test('ordinary Hard can use spies, combat orders cannot', () {
    final spy = border.unit(UnitType.spy, -5, 0, border.me);
    for (final combat in [false, true]) {
      final s = recording(setupSpy(spy), border.me);
      CovertModule(TurnContext.forPlan(s, AiMemory(), planOf(s, ArsenalSkill.advanced)))
          .run(combatOnly: combat);
      expect(s.real.researchOf(border.me).completed.contains('tools'), !combat);
    }
  });

  test('only ordinary Hard recruits at the silo', () {
    final base = lab.world(mine: {
      for (final t in TechTree.standard.technologies)
        if (t.tradable) t.id
    });
    final silo =
        Building.create(BuildingType.missileSilo, pos(54, 0), ownerID: lab.me);
    final state = base.copyWith(buildings: [...base.buildings, silo]);
    for (final combat in [false, true]) {
      final s = recording(state, lab.me);
      StrikeModule(TurnContext.forPlan(s, AiMemory(), lab.planOf(state, AiDifficulty.hardRules)))
          .run(combatOnly: combat);
      expect(s.issued.whereType<TrainUnit>().isNotEmpty, !combat);
    }
  });

  test(
      'fleet training stays with the full player and combat keeps normal vision',
      () {
    final sub = unit(UnitType.submarine, 4, 3, other);
    final start = world(units: [
      sub
    ], mine: [
      Building.create(BuildingType.cityCenter, pos(-8, 8), ownerID: me),
      Building.create(BuildingType.harbour, pos(-8, 6), ownerID: me),
      Building.create(BuildingType.farm, pos(-9, 8), ownerID: me),
      Building.create(BuildingType.lumberCamp, pos(-9, 9), ownerID: me),
      Building.create(BuildingType.mine, pos(-8, 9), ownerID: me),
    ], done: {
      'shipbuilding',
      'navigation',
      'fishing',
      'submarines',
      'steel_hulls',
      'sonar'
    }, war: true);
    final game = StealthRules.expose(
        start.copyWith(
            map: start.map.withTiles([
          for (var x = -10; x <= -6; x++)
            for (var y = 6; y <= 10; y++)
              Tile(position: pos(x, y), type: TileType.grass),
        ])),
        [sub.id]);
    for (final combat in [false, true]) {
      final s = recording(game, me);
      final mem = AiMemory();
      final plan = planOf(s, ArsenalSkill.advanced);
      CovertModule(TurnContext.forPlan(s, mem, plan)).note();
      FleetModule(TurnContext.forPlan(s, mem, plan)).run(combatOnly: combat);
      expect(s.issued.whereType<TrainUnit>().isNotEmpty, !combat);
    }
    var live = game;
    final session = CombatSession(game, me, (c) {
      final result = executeCommand(live, c);
      live = result.state;
      return result;
    }, {});
    RuleBasedAgent(profile: AiDifficulty.hardRules.profile).playTurn(session.session, AiDirective.combat(reserved: session.reserved, defendOnly: session.defendOnly));
    expect(AiView.visionBonus[me], 0);
    expect(session.accepted.containsKey('trainUnit'), isFalse);
    final full = recording(game, me);
    RuleBasedAgent(profile: AiDifficulty.hardRules.profile).playTurn(full, AiDirective.free);
    expect(full.issued.whereType<TrainUnit>(), isNotEmpty);
  });

  test('ordinary path only, held passengers also block new embarkations', () {
    final squad = unit(UnitType.specialForces, -2, 0, me);
    final ship = unit(UnitType.galleon, -3, 0, me);
    final held = unit(UnitType.marines, -3, 0, me);
    final s = world(units: [squad, ship, held]).copyWith(cargo: {
      ship.id: [held.id]
    });
    final sent = <GameCommand>[];
    final session = CombatSession(s, me, (order) {
      sent.add(order);
      return ActionResult.fail(s, ActionError.cannotAct);
    }, {held.id});
    session.issue(Embark(me, squad.id, ship.id));
    expect(sent, isEmpty);
    session.session.move(squad.id, pos(-1, 0), covert: true);
    expect((sent.single as MoveUnit).covert, isFalse);
  });
}
