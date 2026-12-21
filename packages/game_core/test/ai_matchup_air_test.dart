import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_threat.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/counter_picker.dart';
import 'package:game_core/src/agents/rule_based/military_module.dart';
import 'package:test/test.dart';

/// The strength comparisons of the counter AI (`AiView.matchupPower`, read by `ThreatModel.assess` and `MilitaryModule._allocate`) and
/// enemy aircraft (arsenal concept, 6.5; review of stage 1, finding 1).
///
/// `CounterPicker.score` gives a candidate that cannot shoot at aircraft an offence of 0 against them, which is what makes the mobile
/// flak rank first against a bomber. The strength comparisons used to read the same zero: a land unit counted 0 (Hard, weight 1) or half
/// (Medium, weight 0.5) of its strength against every aircraft in the mix, so with only an enemy bomber in sight "my strength" shrank to
/// the towers and the city, the ratio clamped to 1, the threat level rose and Medium pinned twice as many defenders against a bomber
/// that they cannot shoot at. A comparison of strengths reads the table's matchup as it is (an aircraft is a plain 1.0 for a unit
/// without a row against it), and the unit that really counters the aircraft (flak) keeps its factor.

Position pos(int x, int y) => Position(x: x, y: y);

const me = 'ai_player';
const foe = 'player';

Unit unit(UnitType t, int x, int y, {String owner = me}) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

GameState world({List<Unit> units = const [], List<Building> buildings = const []}) {
  final s = GameState.empty().withEveryoneAtWar().copyWith(
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: me,
        turn: 120,
        buildings: [
          Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: me),
          Building.create(BuildingType.cityCenter, pos(30, 0), ownerID: foe),
          Building.create(BuildingType.farm, pos(-3, 5), ownerID: me),
          Building.create(BuildingType.lumberCamp, pos(-4, 5), ownerID: me),
          Building.create(BuildingType.mine, pos(-5, 5), ownerID: me),
          ...buildings,
        ],
        units: units,
      );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 3000);
  }
  return s.updatePlayerResources(me, res);
}

/// A campaign army on the way to the enemy city, 16 units of [type].
List<Unit> army(UnitType type) => [for (var i = 0; i < 16; i++) unit(type, 6 + 2 * (i % 4), i ~/ 4 - 6)];

AiProfile atNone(AiDifficulty level) => level.profile.copyWith(arsenal: ArsenalSkill.none);

/// What `ThreatModel.assess` makes of [s] for [profile] (a fresh memory).
ThreatAssessment assess(GameState s, AiProfile profile) =>
    ThreatModel.assess(AiView(s, me), AiMemory(), profile, economyGate: true);

/// The ids of my [army] that defend against what is near the city: `MilitaryModule._allocate` at the weight of [profile].
Set<String> defenders(GameState s, AiProfile profile) {
  final v = AiView(s, me);
  return MilitaryModule.defendersAgainst(v, v.threatsNear(radius: 7), v.army, weight: profile.arsenal.counterWeight);
}

void main() {
  group('one enemy aircraft near the city (the soldiers of a campaign army cannot shoot at it)', () {
    for (final aircraft in [UnitType.bomber, UnitType.fighter]) {
      final intruder = unit(aircraft, 3, 3, owner: foe);

      test('${aircraft.name}: Hard and Very hard read the same threat as at ArsenalSkill.none (ratio, level, fightersClose, posture)', () {
        final s = world(units: [...army(UnitType.soldierTroop), intruder]);
        for (final level in [AiDifficulty.hardRules, AiDifficulty.mediumEnhanced]) {
          expect(level.profile.arsenal, ArsenalSkill.advanced);
          final none = assess(s, atNone(level));
          final counter = assess(s, level.profile);
          expect(counter.reasons, none.reasons, reason: '${level.name}: the ratio is part of the reasons');
          expect(counter.level, none.level, reason: level.name);
          expect(counter.fightersClose, none.fightersClose, reason: level.name);
          expect(counter.posture, none.posture, reason: level.name);
        }
      });

      test('${aircraft.name}: the plan of Hard and Very hard stays as calm and as big as at none (it was defensive and three times as big)', () {
        final s = world(units: [...army(UnitType.soldierTroop), intruder]);
        for (final level in [AiDifficulty.hardRules, AiDifficulty.mediumEnhanced]) {
          AiPlan planOf(AiProfile profile) => AiPlan.decide(AiView(s, me), AiMemory(), profile);
          final none = planOf(atNone(level));
          final counter = planOf(level.profile);
          expect(counter.posture, none.posture, reason: level.name);
          expect(counter.armyTarget, none.armyTarget, reason: level.name);
        }
      });

      test('${aircraft.name}: Medium pins as many defenders as at ArsenalSkill.none', () {
        final s = world(units: [...army(UnitType.soldierTroop), intruder]);
        final level = AiDifficulty.medium;
        expect(level.profile.arsenal, ArsenalSkill.basic);
        final none = defenders(s, atNone(level));
        expect(none, isNotEmpty, reason: 'a threat near home pins some units at all');
        expect(none.length, lessThan(16 ~/ 2), reason: 'and not most of the army');
        expect(defenders(s, level.profile), none);
      });
    }
  });

  group('the counter factor of ground against ground is unchanged', () {
    test('Medium pins fewer pikemen against cavalry than at none (the pikeman counters it x1.6, the rider is x0.6 against it)', () {
      final riders = [unit(UnitType.rider, 3, 3, owner: foe), unit(UnitType.rider, 4, 3, owner: foe), unit(UnitType.rider, 3, 4, owner: foe)];
      final s = world(units: [...army(UnitType.pikeman), ...riders]);
      final level = AiDifficulty.medium;
      final none = defenders(s, atNone(level));
      final counter = defenders(s, level.profile);
      expect(none.length, greaterThan(1));
      expect(counter.length, lessThan(none.length), reason: 'the counter side needs fewer units to answer the same cavalry');
    });

    test('Medium pins more cavalry against pikemen than at none', () {
      final s = world(units: [...army(UnitType.rider), unit(UnitType.pikeman, 3, 3, owner: foe), unit(UnitType.pikeman, 4, 3, owner: foe)]);
      final level = AiDifficulty.medium;
      expect(defenders(s, level.profile).length, greaterThan(defenders(s, atNone(level)).length));
    });

    test('Hard rates cavalry lower as a threat to pikemen than at none, and a pikeman higher as a threat to cavalry', () {
      final level = AiDifficulty.hardRules;
      final vsPikes = world(units: [...army(UnitType.pikeman), unit(UnitType.rider, 3, 3, owner: foe)]);
      expect(assess(vsPikes, level.profile).level, lessThan(assess(vsPikes, atNone(level)).level));
      final vsRiders = world(units: [...army(UnitType.rider), unit(UnitType.pikeman, 3, 3, owner: foe)]);
      expect(assess(vsRiders, level.profile).level, greaterThan(assess(vsRiders, atNone(level)).level));
    });

    test('matchupPower: ground against ground uses the factor of the table, at 1.0 and at 0.5', () {
      final s = world(units: [unit(UnitType.pikeman, 6, -6), unit(UnitType.rider, 3, 3, owner: foe)]);
      final v = AiView(s, me);
      final pike = v.myUnits.single;
      final power = AiView.powerOf(s, pike);
      final riders = v.enemyUnits;
      expect(v.matchupPower([pike], riders, weight: 1.0), closeTo(power * 1.6, 1e-9));
      expect(v.matchupPower([pike], riders, weight: 0.5), closeTo(power * 1.3, 1e-9));
      // and the other way round: the rider against the pikeman
      final rider = riders.single;
      expect(v.matchupPower([rider], [pike], weight: 1.0), closeTo(AiView.powerOf(s, rider) * 0.6, 1e-9));
    });
  });

  group('matchupPower against aircraft', () {
    test('a land unit without a row against aircraft counts its plain strength against them, at both weights', () {
      final s = world(units: [unit(UnitType.soldierTroop, 6, -6), unit(UnitType.pikeman, 6, -5), unit(UnitType.bomber, 3, 3, owner: foe), unit(UnitType.fighter, 4, 3, owner: foe)]);
      final v = AiView(s, me);
      final mine = v.myUnits.toList();
      final plain = mine.fold(0.0, (a, u) => a + AiView.powerOf(s, u));
      for (final weight in [0.5, 1.0]) {
        expect(v.matchupPower(mine, v.enemyUnits, weight: weight), closeTo(plain, 1e-9), reason: 'weight $weight');
      }
    });

    test('the unit that counters aircraft keeps its factor: the mobile flak counts x2.5 against a bomber, the soldier x1.0', () {
      final s = world(units: [unit(UnitType.mobileFlak, 6, -6), unit(UnitType.bomber, 3, 3, owner: foe)]);
      final v = AiView(s, me);
      final flak = v.myUnits.single;
      expect(v.matchupPower([flak], v.enemyUnits, weight: 1.0), closeTo(AiView.powerOf(s, flak) * 2.5, 1e-9));
      expect(v.matchupPower([flak], v.enemyUnits, weight: 0.5), closeTo(AiView.powerOf(s, flak) * 1.75, 1e-9));
    });

    test('the picker keeps its zero: nothing but flak can hit the bomber, so the mobile flak ranks first against it', () {
      final s = world(units: [unit(UnitType.bomber, 3, 3, owner: foe)], buildings: [Building.create(BuildingType.barracks, pos(-8, 3), ownerID: me)]);
      final v = AiView(s, me);
      for (final skill in [ArsenalSkill.basic, ArsenalSkill.advanced]) {
        final ranked = CounterPicker.rank(
          v,
          AiDifficulty.easy.profile.copyWith(arsenal: skill),
          const [UnitType.soldierTroop, UnitType.archer, UnitType.musketeer, UnitType.mobileFlak],
          costOf: (_) => 100,
          strengthOf: (_) => 10,
        );
        expect(ranked.first, UnitType.mobileFlak, reason: skill.name);
      }
    });
  });
}
