import 'dart:math';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/testing/counter_picker.dart' as land;
import 'package:game_core/testing/covert.dart' as sea;
import 'package:game_core/testing/missile_strike.dart' as missiles;
import 'package:test/test.dart';

import '../support/covert.dart' as sea;

// Bounded encounters exercise actual commands with guaranteed opportunities.
// They do not measure how often the AI reaches these technologies in free play.
void main() {
  test(
      'ten seeded island encounters reveal a submarine and prompt both counters',
      () {
    for (var seed = 1; seed <= 10; seed++) {
      GameRng.seed(seed);
      final rng = Random(seed);
      final sub = sea.unit(UnitType.submarine, 4 + rng.nextInt(8),
          3 + rng.nextInt(7), sea.other);
      final start = sea.world(units: [
        sub,
        sea.unit(UnitType.droneSwarm, -7, 7 + rng.nextInt(3), sea.other),
      ], mine: [
        Building.create(BuildingType.cityCenter, sea.pos(-8, 8),
            ownerID: sea.me),
        Building.create(BuildingType.barracks, sea.pos(-6, 8), ownerID: sea.me),
        Building.create(BuildingType.harbour, sea.pos(-8, 6), ownerID: sea.me),
        Building.create(BuildingType.farm, sea.pos(-9, 8), ownerID: sea.me),
        Building.create(BuildingType.lumberCamp, sea.pos(-9, 9),
            ownerID: sea.me),
        Building.create(BuildingType.mine, sea.pos(-8, 9), ownerID: sea.me),
      ], done: {
        'anti_air',
        'naval_mines',
        'steel_hulls',
        'submarines',
        'sonar',
        'shipbuilding',
        'navigation',
        'fishing'
      }, war: true);
      final game = start.copyWith(
          map: start.map.withTiles([
        for (var x = -10; x <= -6; x++)
          for (var y = 6; y <= 10; y++)
            Tile(position: sea.pos(x, y), type: TileType.grass),
      ]));
      final session =
          sea.recording(StealthRules.expose(game, [sub.id]), sea.me);
      final mem = AiMemory();
      final plan = sea.planOf(session, ArsenalSkill.advanced,
          phase: AiPhase.grow, target: null);
      CovertModule(TurnContext.forPlan(session, mem, plan)).note();
      FleetModule(TurnContext.forPlan(session, mem, plan)).run();
      TrainingModule(TurnContext.forPlan(session, mem, plan)).run();
      final trained = session.real.units
          .where((u) => u.ownerID == sea.me)
          .map((u) => u.type);
      final turn = PlayerSession(StealthRules.expose(game, [sub.id]), sea.me);
      RuleBasedAgent(profile: AiDifficulty.hardRules.profile).playTurn(turn, AiDirective.free);
      final built =
          turn.real.units.where((u) => u.ownerID == sea.me).map((u) => u.type);
      expect(built, containsAll([UnitType.destroyer, UnitType.mobileFlak]),
          reason: 'full turn seed $seed');
      expect(trained, containsAll([UnitType.destroyer, UnitType.mobileFlak]),
          reason: 'seed $seed');
    }
  });

  test('advanced missile boats strike enemy ships at war', () {
    for (var seed = 1; seed <= 10; seed++) {
      GameRng.seed(seed);
      final sub = land.unit(UnitType.missileSubmarine, 1, 0);
      final ship = land.unit(
          UnitType.cruiser, 3 + Random(seed).nextInt(10), 0, 'player');
      final session = PlayerSession(land.world(units: [sub, ship]), land.me);
      final mem = AiMemory();
      final plan = AiPlan.decide(
          AiView(session.state, land.me), mem, AiDifficulty.hardRules.profile);
      expect(plan.profile.arsenal, ArsenalSkill.advanced);
      expect(StealthRules.strikeFactor(session.real, sub),
          StealthRules.stealthStrikeFactor);
      RuleBasedAgent(profile: plan.profile).playTurn(session, AiDirective.free);
      final after = session.real.units.firstWhere((u) => u.id == sub.id);
      expect(StealthRules.isExposed(session.real, after), isTrue);
      print(
          'seed=$seed advanced missileSubmarine first strike range=${ship.position.manhattanDistance(sub.position)} accepted=${session.accepted['attack']}');
      expect(
          session.real.units.firstWhere((u) => u.id == ship.id).currentHealth,
          lessThan(ship.currentHealth),
          reason: 'seed $seed');
    }
  });

  test(
      '100 seeded strike encounters cover nuclear retaliation, gas and conventional launches',
      () {
    var retaliation = 0, gas = 0, launches = 0;
    for (var seed = 1; seed <= 100; seed++) {
      GameRng.seed(seed);
      final random = Random(seed);
      final distance = 4 + random.nextInt(7);
      final war = seed % 3 != 0;
      final prior = seed % 5 != 0;
      final level = [
        AiDifficulty.veryEasy,
        AiDifficulty.easy,
        AiDifficulty.medium,
        AiDifficulty.hardRules
      ][seed % 4];
      final skill = level.profile.arsenal;
      final peace = Diplomacy().copyWith(defaultStatus: DiplomaticStatus.peace);
      final gun = land.unit(UnitType.gasArtillery, -5, 0);
      final enemy =
          land.unit(UnitType.soldierTroop, -4 + random.nextInt(2), 0, 'player');
      final field = land.world(units: [gun, enemy], done: {'chemical_weapons'});
      final session =
          PlayerSession(war ? field : field.copyWith(diplomacy: peace), land.me);
      final mem = AiMemory();
      final profile = AiPlan.decide(AiView(session.state, land.me), mem, level.profile).profile;
      landedStrike(Engagement(session, profile, mayBreak: (_) => false), gun.id, enemy.position,
          view: () => AiView(session.state, land.me));
      final fired =
          session.real.units.firstWhere((u) => u.id == enemy.id).currentHealth <
              enemy.currentHealth;
      expect(fired, war && skill == ArsenalSkill.advanced,
          reason: 'gas seed $seed');
      if (fired) gas++;
      final fieldTurn = sea.recording(
          war ? field : field.copyWith(diplomacy: peace), land.me);
      RuleBasedAgent(profile: level.profile).playTurn(fieldTurn, AiDirective.free);
      final gasOrders =
          fieldTurn.issued.whereType<Attack>().where((a) => a.unitId == gun.id);
      if (!war || skill != ArsenalSkill.advanced) {
        expect(gasOrders, isEmpty, reason: 'forbidden gas order in seed $seed');
      } else {
        expect(gasOrders, isNotEmpty,
            reason: 'missing gas order in seed $seed');
      }
      for (final nuclear in [true, false]) {
        final shot = missiles.unit(
            nuclear ? UnitType.nuclearWarhead : UnitType.v2Rocket, 'a', 0);
        final state = missiles.world([
          shot
        ], [
          missiles.silo('a', 0),
          CityCenter.create(missiles.at(distance), ownerID: 'b')
        ]);
        final diplomacy = (war ? state.diplomacy : peace).copyWith(incidents: [
          if (prior) Incident(IncidentKind.nuclearStrike, 'b', 'a', 1),
        ]);
        final launch = PlayerSession(
            state.copyWith(diplomacy: diplomacy), 'a');
        StrikeModule(TurnContext.forPlan(launch, AiMemory(), AiPlan.decide(
                    AiView(launch.state, 'a'), AiMemory(), level.profile)))
            .run();
        final accepted = (launch.accepted['attack'] ?? 0) > 0;
        expect(
            accepted,
            war &&
                (nuclear
                    ? prior && skill == ArsenalSkill.advanced
                    : skill.usesMissiles),
            reason: 'nuclear=$nuclear seed $seed');
        final full = sea.recording(
            state.copyWith(
                diplomacy: diplomacy,
                buildings: [
                  ...state.buildings,
                  CityCenter.create(missiles.at(-2), ownerID: 'a')
                ]),
            'a');
        RuleBasedAgent(profile: level.profile).playTurn(full, AiDirective.free);
        final ordered =
            full.issued.whereType<Attack>().any((a) => a.unitId == shot.id);
        expect(ordered, accepted,
            reason: 'full turn nuclear=$nuclear seed $seed');
        if (accepted && nuclear) retaliation++;
        if (accepted && !nuclear) launches++;
      }
    }
    expect([gas, retaliation, launches], everyElement(isPositive));
    print('gas=$gas retaliation=$retaliation conventional=$launches');
  });
}
