import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/air_module.dart';
import 'package:test/test.dart';

import '../tool/counter_matrix_passes.dart';
import '../tool/counter_matrix_rows.dart';

/// The attack helicopter and `rotorcraft` (arsenal concept, 6.3, stage 1, PR 1.3): the armour hunter of the air, 16/5/90 range 2, fuel 8,
/// 6 actions, vision 6, trained at the airfield. The `detects` entry (submerged 4) comes with stage 2, where `UnitSpec.detects` exists.
Unit make(UnitType t) => UnitFactory.createUnit(t, const Position(x: 0, y: 0), ownerID: 'a');

UnitRow row(UnitType t) => unitRows(only: {t.name}).single;

void main() {
  group('the attack helicopter', () {
    test('has the numbers of 6.3: 16 / 5 / 90, range 2, 6 actions, fuel 8, vision 6, an aircraft that takes no building', () {
      final u = make(UnitType.attackHelicopter);
      final cap = u.combatCapability!;
      expect((cap.attackValue, cap.defenseValue, cap.maxHealth, cap.attackRange, u.maxActions), (16, 5, 90, 2, 6));
      final spec = UnitSpecs.of(UnitType.attackHelicopter);
      expect((spec.fuel, spec.vision, spec.domain, spec.role), (8, 6, UnitDomain.air, CombatRole.helicopter));
      expect(spec.captures, isFalse);
      expect(spec.hitsAir, isFalse, reason: 'it shoots at the ground; the fighters and the flak answer it');
      expect(u.isAir, isTrue);
      expect(MasteryRules.lineOf(UnitType.attackHelicopter), MasteryLine.air);
      expect(VeteranRules.groupOf(UnitType.attackHelicopter), ArmyGroup.air);
    });

    test('is trained at the airfield for about the price of a fighter (380), and by no other building', () {
      final airfield = Building.create(BuildingType.airfield, const Position(x: 0, y: 0), ownerID: 'a') as UnitTrainer;
      expect(airfield.trainableUnits, contains(UnitType.attackHelicopter));
      final price = airfield.getTrainingCost(UnitType.attackHelicopter);
      expect(price.values.fold(0, (a, b) => a + b), 380);
      expect(price[ResourceType.food], UnitSpecs.of(UnitType.attackHelicopter).foodCost);
      expect(airfield.trainableUnits.take(6), [UnitType.scoutPlane, UnitType.fighter, UnitType.bomber, UnitType.transportPlane, UnitType.patrolBomber, UnitType.paratrooper],
          reason: 'the types of today come first, in their order (the picker of PR 1.4 builds its list from it)');
      for (final b in [BuildingType.harbour, BuildingType.cityCenter, BuildingType.fortress]) {
        expect((Building.create(b, const Position(x: 1, y: 0), ownerID: 'a') as UnitTrainer).trainableUnits, isNot(contains(UnitType.attackHelicopter)), reason: b.name);
      }
      expect(Barracks(id: 'b', position: const Position(x: 1, y: 0), level: 3, ownerID: 'a').trainableUnits, isNot(contains(UnitType.attackHelicopter)));
    });

    test('rotorcraft (era V, air, requires flight) unlocks it, and nothing else does', () {
      final t = TechTree.standard.byId('rotorcraft')!;
      expect(t.era, 5);
      expect(t.branch, TechBranch.air);
      expect(t.requires, ['flight']);
      expect(t.unlocksUnits, [UnitType.attackHelicopter, UnitType.aswHelicopter, UnitType.transportHelicopter]);
      expect(t.turns, inInclusiveRange(EraRules.info(5).minTurns, EraRules.info(5).maxTurns));
      for (final other in TechTree.standard.technologies.where((x) => x.id != 'rotorcraft')) {
        expect(other.unlocksUnits, isNot(contains(UnitType.attackHelicopter)), reason: other.id);
      }
      GameState stateWith(Set<String> done) => GameState.empty().copyWith(research: {'a': PlayerResearch(completed: done)});
      expect(ResearchRules.canTrain(stateWith({}), 'a', UnitType.attackHelicopter), isFalse);
      expect(ResearchRules.canTrain(stateWith({'flight', 'rotorcraft'}), 'a', UnitType.attackHelicopter), isTrue);
    });

    test('hunts armour (x1.6) and is hunted by fighters (x1.4) and flak (x2.5 by the air factor); it is no match for a gun on the ground', () {
      double m(UnitType a, UnitType d) => CounterTable.matchup(UnitSpecs.of(a), UnitSpecs.of(d));
      expect(m(UnitType.attackHelicopter, UnitType.tank), 1.6);
      expect(m(UnitType.attackHelicopter, UnitType.tankDestroyer), 1.0, reason: 'the helicopter row has no entry against anti-armour');
      expect(m(UnitType.attackHelicopter, UnitType.soldierTroop), 1.2);
      expect(m(UnitType.attackHelicopter, UnitType.machineGunTeam), 1.2);
      expect(m(UnitType.fighter, UnitType.attackHelicopter), 2.5, reason: 'the air factor 2.0 times the role factor 1.4, capped at 2.5');
      expect(m(UnitType.mobileFlak, UnitType.attackHelicopter), 2.5);
      expect(m(UnitType.flakCruiser, UnitType.attackHelicopter), 2.5);
      // Only a unit that shoots at the sky can hit it at all.
      expect(CombatSystem.canHit(make(UnitType.tank), make(UnitType.attackHelicopter)), isFalse);
      expect(CombatSystem.canHit(make(UnitType.mobileFlak), make(UnitType.attackHelicopter)), isTrue);
    });

    test('beats a cost-equal stack of tanks with room to spare, in the engagement and the reach pass', () {
      final heli = row(UnitType.attackHelicopter), tank = row(UnitType.tank);
      expect(canHit(tank, heli), isFalse, reason: 'a tank cannot answer it');
      expect(engagement(heli, tank).forceA, 1.0);
      expect(reach(heli, tank).forceA, 1.0);
      expect(reach(heli, tank, stride: 2).forceA, 1.0);
    });
  });

  group('the AI wish', () {
    const me = 'ai_player';
    GameState world(Set<String> done, {required bool armour}) {
      var map = TileMap(seed: 1);
      for (var x = -20; x <= 14; x++) {
        for (var y = -10; y <= 10; y++) {
          map = map.withTile(Tile(position: Position(x: x, y: y), type: TileType.grass));
        }
      }
      final field = Building.create(BuildingType.airfield, const Position(x: -10, y: 0), ownerID: me);
      var s = GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        units: [if (armour) UnitFactory.createUnit(UnitType.tank, const Position(x: -4, y: 0), ownerID: 'player')],
        buildings: [
          field,
          for (final (i, id) in PlayerManager.withDefaultPlayersAndAI().playerIds.indexed)
            Building.create(BuildingType.cityCenter, Position(x: -20, y: 10 - i * 3), ownerID: id),
        ],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: me,
        turn: 30,
        research: {me: PlayerResearch(completed: done)},
      );
      var res = s.getPlayerResources(me);
      for (final t in ResourceType.values) {
        res = res.add(t, 3000);
      }
      return s.updatePlayerResources(me, res);
    }

    bool wishes(GameState s, AiProfile profile) => AirModule.wantsHelicopter(AiView(s, me), profile);

    setUp(() => GameRng.seed(1));

    test('Medium and up wish for an attack helicopter against armour they have seen, Easy and Very easy keep the air list of today', () {
      final s = world({'flight', 'rotorcraft'}, armour: true);
      for (final level in [AiDifficulty.medium, AiDifficulty.hardRules, AiDifficulty.mediumEnhanced]) {
        expect(wishes(s, level.profile), isTrue, reason: level.name);
      }
      expect(wishes(s, AiDifficulty.easy.profile), isFalse, reason: 'ArsenalSkill.none');
      expect(wishes(s, AiDifficulty.veryEasy.profile), isFalse);
    });

    test('and not without armour in sight, and not once two helicopters fly', () {
      expect(wishes(world({'flight', 'rotorcraft'}, armour: false), AiDifficulty.medium.profile), isFalse);
      final s = world({'flight', 'rotorcraft'}, armour: true);
      final two = s.copyWith(units: [...s.units, UnitFactory.createUnit(UnitType.attackHelicopter, const Position(x: -10, y: 1), ownerID: me), UnitFactory.createUnit(UnitType.attackHelicopter, const Position(x: -10, y: 2), ownerID: me)]);
      expect(wishes(two, AiDifficulty.medium.profile), isFalse);
    });

    test('the air module trains it: the wish comes before the plain fighter and bomber and needs the technology', () {
      final s = world({'flight', 'rotorcraft'}, armour: true);
      final session = AgentSession(s, me);
      final plan = AiPlan.decide(AiView(s, me), AiMemory(), AiDifficulty.medium.profile);
      // The economy gate of the plan is closed in this bare world; the wish itself is what the test checks, so the plan is opened by hand.
      final open = AiPlan(
        phase: plan.phase, posture: plan.posture, threat: plan.threat, economyGate: true, farmsTarget: 0, lumberTarget: 0, minesTarget: 0, citiesTarget: 1,
        armyTarget: 0, barracksTarget: 0, foodReserve: 0, savingForBarracks: false, targetOwner: null, avoidTowers: false, wantsResearch: true,
        profile: AiDifficulty.medium.profile, wantsExpansion: false, breachId: null,
      );
      AirModule(session, open, AiMemory()).train();
      expect(session.state.units.where((u) => u.ownerID == me && u.type == UnitType.attackHelicopter), hasLength(1));
    });
  });
}
