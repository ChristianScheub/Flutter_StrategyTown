import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/observation.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/tactics.dart';
import 'package:game_core/src/models/combat/combat_system.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

GameState world({List<Building> buildings = const [], List<Unit> units = const []}) {
  var map = TileMap(seed: 1);
  for (var x = -6; x <= 6; x++) {
    for (var y = -6; y <= 6; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass, hasBuilding: buildings.any((b) => b.position == pos(x, y))));
    }
  }
  return GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        units: units,
        buildings: [...buildings, Building.create(BuildingType.cityCenter, pos(-6, -6), ownerID: 'ai_player')],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
      );
}

Unit make(UnitType type, int x, int y, {String owner = 'player', int xp = 0, int? health, int? defence}) {
  final u = UnitFactory.createUnit(type, pos(x, y), ownerID: owner);
  final cap = u.combatCapability;
  if (cap == null) return u;
  return u.copyWith(combatCapability: cap.copyWith(xp: xp, currentHealth: health, defenseValue: defence));
}

Unit unitIn(GameState s, Unit u) => s.units.firstWhere((x) => x.id == u.id);
Unit? maybeIn(GameState s, Unit u) => s.units.where((x) => x.id == u.id).firstOrNull;

void main() {
  setUp(() => GameRng.seed(1));

  group('ranks', () {
    test('thresholds and the XP to the next rank', () {
      expect(VeteranRules.rankFor(0), UnitRank.recruit);
      expect(VeteranRules.rankFor(7), UnitRank.recruit);
      expect(VeteranRules.rankFor(8), UnitRank.veteran);
      expect(VeteranRules.rankFor(31), UnitRank.veteran);
      expect(VeteranRules.rankFor(32), UnitRank.elite);
      expect(VeteranRules.rankFor(500), UnitRank.elite);
      expect(VeteranRules.xpToNext(make(UnitType.knight, 0, 0)), 8);
      expect(VeteranRules.xpToNext(make(UnitType.knight, 0, 0, xp: 10)), 22);
      expect(VeteranRules.xpToNext(make(UnitType.knight, 0, 0, xp: 32)), isNull);
      expect(VeteranRules.rankOf(make(UnitType.knight, 0, 0, xp: 9)), UnitRank.veteran);
      expect(UnitRank.recruit.next, UnitRank.veteran);
      expect(UnitRank.elite.next, isNull);
    });

    test('bonuses: +8 % attack for a Veteran, +15 % and one defence point for an Elite', () {
      expect(VeteranRules.attackFactor(make(UnitType.knight, 0, 0)), 1.0);
      expect(VeteranRules.attackFactor(make(UnitType.knight, 0, 0, xp: 8)), closeTo(1.08, 1e-9));
      expect(VeteranRules.attackFactor(make(UnitType.knight, 0, 0, xp: 32)), closeTo(1.15, 1e-9));
      expect(VeteranRules.defencePoints(make(UnitType.knight, 0, 0, xp: 8)), 0);
      expect(VeteranRules.defencePoints(make(UnitType.knight, 0, 0, xp: 32)), 1);
      // A civilian has no rank and no bonus.
      final farmer = UnitFactory.createUnit(UnitType.farmer, pos(0, 0), ownerID: 'player');
      expect(VeteranRules.rankOf(farmer), UnitRank.recruit);
      expect(VeteranRules.attackFactor(farmer), 1.0);
    });

    test('combat-capable: units with an attack, not civilians, scouts, boats, commanders have no rank', () {
      expect(VeteranRules.isCombatCapable(make(UnitType.knight, 0, 0)), isTrue);
      expect(VeteranRules.isCombatCapable(UnitFactory.createUnit(UnitType.farmer, pos(0, 0), ownerID: 'player')), isFalse);
      expect(VeteranRules.isCombatCapable(UnitFactory.createUnit(UnitType.scoutBoat, pos(0, 0), ownerID: 'player')), isFalse);
      expect(VeteranRules.isCombatCapable(UnitFactory.createUnit(UnitType.fishingBoat, pos(0, 0), ownerID: 'player')), isFalse);
      expect(VeteranRules.isCombatCapable(UnitFactory.createUnit(UnitType.settler, pos(0, 0), ownerID: 'player')), isFalse);
      final commander = UnitFactory.createUnit(UnitType.commander, pos(0, 0), ownerID: 'player');
      expect(VeteranRules.isCombatCapable(commander), isTrue);
      expect(VeteranRules.canRank(commander), isFalse);
    });
  });

  group('experience', () {
    test('a hit on a fighter gives the attacker 1 XP and the defender 1 XP for standing guard', () {
      final k = make(UnitType.knight, 1, 0, owner: 'ai_player');
      final d = make(UnitType.soldierTroop, 0, 0);
      final s = CombatSystem.performAttack(world(units: [k, d]), k, d);
      expect(unitIn(s, k).xp, VeteranRules.hitXp);
      expect(unitIn(s, d).xp, VeteranRules.guardXp);
      expect(unitIn(s, d).currentHealth, lessThan(d.currentHealth));
    });

    test('a kill gives the hit and the kill XP; the dead one is gone with its XP', () {
      final k = make(UnitType.knight, 1, 0, owner: 'ai_player');
      final d = make(UnitType.soldierTroop, 0, 0, health: 1, xp: 30);
      final s = CombatSystem.performAttack(world(units: [k, d]), k, d);
      expect(unitIn(s, k).xp, VeteranRules.hitXp + VeteranRules.killXp);
      expect(maybeIn(s, d), isNull);
    });

    test('no XP for hitting civilians (and none to them), nor for a target that cannot hit back', () {
      final k = make(UnitType.knight, 1, 0, owner: 'ai_player');
      final farmer = UnitFactory.createUnit(UnitType.farmer, pos(0, 0), ownerID: 'player');
      final s = CombatSystem.performAttack(world(units: [k, farmer]), k, farmer);
      expect(unitIn(s, k).xp, 0);
      // A fighter bombing ground troops that cannot shoot at the sky.
      final plane = make(UnitType.fighter, 1, 0, owner: 'ai_player');
      final ground = make(UnitType.soldierTroop, 0, 0);
      expect(VeteranRules.retaliates(plane, ground), isFalse);
      final s2 = CombatSystem.performAttack(world(units: [plane, ground]), plane, ground);
      expect(unitIn(s2, plane).xp, 0, reason: 'aircraft against troops that cannot reach them: no XP');
      expect(unitIn(s2, ground).xp, VeteranRules.guardXp, reason: 'but the one that is attacked still stands guard');
      // Fighter against fighter: both can shoot at the sky.
      final enemyPlane = make(UnitType.fighter, 0, 1);
      expect(VeteranRules.retaliates(plane, enemyPlane), isTrue);
    });

    test('a tower shot gives its target guard XP, and the tower nothing', () {
      final tower = Building.create(BuildingType.defensiveTower, pos(0, 0), ownerID: 'ai_player') as DefensiveTower;
      final d = make(UnitType.soldierTroop, 2, 0);
      final s = world(buildings: [tower], units: [d]);
      final after = tower.performAutoAttack(s);
      expect(unitIn(after, d).currentHealth, lessThan(d.currentHealth));
      expect(unitIn(after, d).xp, VeteranRules.guardXp);
    });

    test('defending: once per round, only up to Veteran, never an Elite by guarding', () {
      final d = make(UnitType.tank, 0, 0, health: 5000);
      final big = d.copyWith(combatCapability: d.combatCapability!.copyWith(maxHealth: 5000));
      final attackers = [for (var i = 0; i < 5; i++) make(UnitType.knight, 1, 0, owner: 'ai_player')];
      var s = world(units: [big, ...attackers]);
      // Five hits in the same round: 1 XP.
      for (final a in attackers) {
        s = CombatSystem.performAttack(s, unitIn(s, a), unitIn(s, big));
      }
      expect(unitIn(s, big).xp, 1);
      // One more each round: 8 XP after eight rounds, then no more.
      for (var round = 0; round < 12; round++) {
        s = s.copyWith(turn: s.turn + 1);
        s = CombatSystem.performAttack(s, unitIn(s, attackers[0]), unitIn(s, big));
      }
      expect(unitIn(s, big).xp, VeteranRules.guardLimit);
      expect(VeteranRules.rankOf(unitIn(s, big)), UnitRank.veteran);
    });

    test('a unit attacks once a round: the same pair cannot be farmed', () {
      final k = make(UnitType.knight, 1, 0, owner: 'ai_player');
      final d = make(UnitType.soldierTroop, 0, 0);
      var s = world(units: [k, d]);
      final first = CombatRules.attack(s, 'ai_player', k.id, pos(0, 0));
      expect(first.ok, isTrue);
      s = first.state;
      expect(unitIn(s, k).actionsLeft, 0);
      final again = CombatRules.attack(s, 'ai_player', k.id, pos(0, 0));
      expect(again.ok, isFalse);
      expect(unitIn(again.state, k).xp, VeteranRules.hitXp);
      // The next round it may strike again.
      final next = again.state.nextTurn();
      final k2 = unitIn(next, k);
      expect(k2.actionsLeft, k2.maxActions);
    });

    test('no XP for attacks on buildings and walls', () {
      final k = make(UnitType.knight, 0, 0, owner: 'ai_player');
      final wall = Building.create(BuildingType.wall, pos(1, 0), ownerID: 'player');
      final s = world(buildings: [wall], units: [k]);
      final r = CombatRules.attack(s, 'ai_player', k.id, pos(1, 0));
      expect(r.ok, isTrue);
      expect(unitIn(r.state, k).xp, 0);
      final ram = make(UnitType.ram, 0, 1, owner: 'ai_player');
      final tower = Building.create(BuildingType.defensiveTower, pos(1, 1), ownerID: 'player');
      final r2 = CombatRules.attack(world(buildings: [tower], units: [ram]), 'ai_player', ram.id, pos(1, 1));
      expect(unitIn(r2.state, ram).xp, 0);
    });

    test('promotions are recorded with unit, rank and place, and kept in the view JSON only', () {
      final k = make(UnitType.knight, 1, 0, owner: 'ai_player', xp: 7);
      final d = make(UnitType.soldierTroop, 0, 0);
      var s = world(units: [k, d]).copyWith(turn: 12);
      s = CombatSystem.performAttack(s, k, d);
      expect(unitIn(s, k).xp, 8);
      expect(s.events.promotions.length, 1);
      final p = s.events.promotions.single;
      expect(p.unitId, k.id);
      expect(p.rank, UnitRank.veteran);
      expect((p.x, p.y), (1, 0));
      expect(p.round, 12);
      expect(p.owner, 'ai_player');
      expect(VeteranRules.promotionsOf(s, 12), [p]);
      expect(VeteranRules.promotionsOf(s, 11), isEmpty);
      // In the view JSON, not in the checksum part.
      expect(jsonEncode(s.toJson(withMap: false)).contains('"promotions"'), isTrue);
      expect(jsonEncode(s.toJson(withMap: false, withView: false)).contains('"promotions"'), isFalse);
      final back = GameState.fromJson(s.toJson());
      expect(back.events.promotions, [p]);
      // A unit that goes up two ranks in one hit gets one entry per rank change seen: here Elite.
      final e = make(UnitType.knight, 1, 1, owner: 'ai_player', xp: 28);
      final weak = make(UnitType.soldierTroop, 0, 1, health: 1);
      final s2 = CombatSystem.performAttack(world(units: [e, weak]), e, weak);
      expect(unitIn(s2, e).xp, 32);
      expect(s2.events.promotions.single.rank, UnitRank.elite);
    });

    test('the promotion record keeps the newest entries only', () {
      var ev = GameEvents.none;
      for (var i = 0; i < VeteranRules.promotionLimit + 20; i++) {
        ev = ev.withPromotions([
          Promotion(round: i, unitId: 'u$i', unitType: UnitType.knight, owner: 'p', rank: UnitRank.veteran, x: 0, y: 0),
        ]);
      }
      expect(ev.promotions.length, VeteranRules.promotionLimit);
      expect(ev.promotions.last.unitId, 'u${VeteranRules.promotionLimit + 19}');
    });
  });

  group('fights', () {
    int hurt(GameState s, Unit a, Unit d) {
      final after = CombatSystem.performAttack(s, a, d);
      return d.currentHealth - (maybeIn(after, d)?.currentHealth ?? 0);
    }

    test('a Veteran hits 8 % harder, an Elite 15 % harder', () {
      Unit hp(Unit u) => u.copyWith(combatCapability: u.combatCapability!.copyWith(maxHealth: 5000, currentHealth: 5000));
      // A knight: the counter table has no entry of armour against cavalry, so the damage is the plain 24.
      final d = hp(make(UnitType.knight, 0, 0, defence: 0));
      Unit att(int xp) => make(UnitType.tank, 1, 0, owner: 'ai_player', xp: xp);
      final base = hurt(world(units: [att(0), d]), att(0), d);
      final vet = hurt(world(units: [att(8), d]), att(8), d);
      final elite = hurt(world(units: [att(32), d]), att(32), d);
      expect(vet, (24 * 1.08).round());
      expect(elite, (24 * 1.15).round());
      expect(base, 24);
    });

    test('the rank bonus is not lost in the rounding of a small damage', () {
      Unit hp(Unit u) => u.copyWith(combatCapability: u.combatCapability!.copyWith(maxHealth: 5000, currentHealth: 5000));
      final d = hp(make(UnitType.soldierTroop, 0, 0, defence: 0));
      for (final attack in [4, 5, 6, 7, 9, 12, 15, 24]) {
        Unit att(int xp) {
          final u = make(UnitType.knight, 1, 0, owner: 'ai_player', xp: xp);
          return u.copyWith(combatCapability: u.combatCapability!.copyWith(attackValue: attack));
        }
        final s = world(units: [att(0), d]);
        final base = hurtOf(s, att(0), d), vet = hurtOf(s, att(8), d), elite = hurtOf(s, att(32), d);
        expect(vet, greaterThan(base), reason: 'attack $attack: Veteran must hit harder than a Recruit');
        expect(elite, greaterThanOrEqualTo(vet), reason: 'attack $attack');
        expect(vet, lessThanOrEqualTo((base * 1.08).ceil() + 1));
      }
    });

    test('an Elite takes less: its defence point is one of the 5 % points', () {
      final a = make(UnitType.tank, 1, 0, owner: 'ai_player');
      Unit hp(Unit u) => u.copyWith(combatCapability: u.combatCapability!.copyWith(maxHealth: 5000, currentHealth: 5000));
      final recruit = hp(make(UnitType.soldierTroop, 0, 0));
      final elite = hp(make(UnitType.soldierTroop, 0, 0, xp: 32));
      expect(CombatSystem.rawDamage(world(units: [a, recruit]), a, recruit), (24 * 0.75).round());
      expect(CombatSystem.rawDamage(world(units: [a, elite]), a, elite), (24 * 0.70).round());
    });

    test('the 80 % cap holds with the rank point, garrison and era gap together', () {
      final tower = Building.create(BuildingType.defensiveTower, pos(0, 0), ownerID: 'player').copyWith(level: 20);
      final a = make(UnitType.tank, 1, 0, owner: 'ai_player');
      final d = make(UnitType.tank, 0, 0, xp: 32, defence: 14);
      final s = world(buildings: [tower], units: [a, d]);
      expect(CombatSystem.totalExtraDefence(s, a, d), greaterThan(50));
      expect(CombatSystem.rawDamage(s, a, d), (a.attackValue * 0.2).round());
      final b = CombatSystem.breakdown(s, a, d);
      expect(b.defenceCapped, isTrue);
      expect(b.damage, hurtOf(s, a, d));
    });

    test('the fight preview (breakdown) equals the real fight, for every pair, rank and garrison', () {
      final types = [UnitType.knight, UnitType.archer, UnitType.musketeer, UnitType.tank, UnitType.cannon, UnitType.soldierTroop, UnitType.fighter];
      final tower = Building.create(BuildingType.defensiveTower, pos(0, 0), ownerID: 'player').copyWith(level: 3);
      var checked = 0;
      for (final at in types) {
        for (final dt in types) {
          for (final ax in [0, 8, 32]) {
            for (final dx in [0, 8, 32]) {
              for (final inTower in [false, true]) {
                final a = make(at, 1, 0, owner: 'ai_player', xp: ax);
                var d = make(dt, 0, 0, xp: dx);
                d = d.copyWith(combatCapability: d.combatCapability!.copyWith(maxHealth: 5000, currentHealth: 5000));
                final s = world(buildings: inTower ? [tower] : [], units: [a, d]);
                if (!CombatSystem.canHit(a, d)) continue;
                final b = CombatSystem.breakdown(s, a, d);
                expect(b.damage, hurtOf(s, a, d), reason: '$at($ax) -> $dt($dx) tower $inTower');
                expect(b.attackerRank, VeteranRules.rankFor(ax));
                expect(b.defenderRank, VeteranRules.rankFor(dx));
                checked++;
              }
            }
          }
        }
      }
      expect(checked, greaterThan(300));
    });

    test('the breakdown lists base, defence, rank and garrison as lines', () {
      final tower = Building.create(BuildingType.defensiveTower, pos(0, 0), ownerID: 'player');
      final a = make(UnitType.tank, 1, 0, owner: 'ai_player', xp: 32);
      final d = make(UnitType.tank, 0, 0, xp: 32);
      final b = CombatSystem.breakdown(world(buildings: [tower], units: [a, d]), a, d);
      final keys = [for (final l in b.lines) l.key];
      expect(keys, containsAll(['base', 'defence', 'garrison', 'defender_rank', 'rank']));
      expect(b.lines.firstWhere((l) => l.key == 'rank').factor, closeTo(1.15, 1e-9));
      expect(b.lines.firstWhere((l) => l.key == 'defender_rank').points, 1);
      expect(b.lines.firstWhere((l) => l.key == 'garrison').points, 3);
      expect(b.garrisonBuilding, BuildingType.defensiveTower);
      expect(b.defencePoints, d.defenseValue + 3 + 1);
      expect(b.baseAttack, a.attackValue);
      // A plain fight has no extra lines.
      final plain = CombatSystem.breakdown(world(units: [make(UnitType.tank, 1, 0, owner: 'ai_player'), make(UnitType.tank, 0, 0)]),
          make(UnitType.tank, 1, 0, owner: 'ai_player'), make(UnitType.tank, 0, 0));
      expect([for (final l in plain.lines) l.key], ['base', 'defence']);
    });

    test('the rank factor comes after the technology bonus (which keeps its own cap)', () {
      final tech = TechTree.standard.technologies.firstWhere((t) => (t.attackBonus[UnitType.soldierTroop] ?? 0) > 0);
      final a = make(UnitType.soldierTroop, 1, 0, owner: 'ai_player', xp: 8);
      final d = make(UnitType.musketeer, 0, 0, defence: 0);
      var s = world(units: [a, d]);
      s = s.copyWith(research: {...s.research, 'ai_player': PlayerResearch(completed: {tech.id})});
      final b = CombatSystem.breakdown(s, a, d);
      expect(b.techAttack, greaterThan(0));
      expect(b.rankAttack, closeTo(1.08, 1e-9));
      expect(b.damage, VeteranRules.roundWithRank(b.raw * (1 + b.techAttack), b.raw * (1 + b.techAttack) * 1.08));
      expect(b.damage, hurtOf(s, a, d));
    });
  });

  group('lifetime', () {
    test('healing and research keep the rank', () {
      final k = make(UnitType.knight, 0, -5, xp: 30, health: 20);
      final city = Building.create(BuildingType.cityCenter, pos(0, -6), ownerID: 'player');
      var s = world(buildings: [city], units: [k]);
      s = s.nextTurn();
      final healed = unitIn(s, k);
      expect(healed.currentHealth, greaterThan(20));
      expect(healed.xp, 30);
    });

    test('capture and a changed position keep the XP of the unit itself', () {
      final k = make(UnitType.knight, 0, 0, xp: 12);
      final moved = k.move(pos(0, 1));
      expect(moved.xp, 12);
      expect(k.copyWith(ownerID: 'ai_player').xp, 12);
    });

    test('merging and splitting troops: weighted average rounded down, a split keeps the XP', () {
      expect(VeteranRules.mergedXp([(32, 50), (0, 50)]), 16);
      expect(VeteranRules.mergedXp([(32, 10), (0, 90)]), 3);
      expect(VeteranRules.mergedXp([(8, 80)]), 8);
      expect(VeteranRules.mergedXp(const []), 0);
      expect(VeteranRules.splitXp(30), 30);
      // Nobody gains a rank by merging.
      expect(VeteranRules.mergedXp([(7, 40), (7, 40), (23, 1)]), lessThanOrEqualTo(8));
    });

    test('JSON: XP is written only when above 0, and read back (with health)', () {
      final plain = make(UnitType.knight, 0, 0);
      expect(plain.toJson().containsKey('xp'), isFalse);
      final k = make(UnitType.knight, 1, 0, xp: 13, health: 40);
      final withGuard = k.copyWith(combatCapability: k.combatCapability!.copyWith(guardRound: 5));
      final json = withGuard.toJson();
      expect(json['xp'], 13);
      expect(json['guardRound'], 5);
      final back = UnitFactory.fromJson(jsonDecode(jsonEncode(json)) as Map<String, dynamic>);
      expect(back.xp, 13);
      expect(back.combatCapability!.guardRound, 5);
      expect(back.currentHealth, 40);
      expect(back, withGuard);
      // Through a whole state.
      final s = world(units: [withGuard, plain]);
      final again = GameState.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
      expect(unitIn(again, withGuard).xp, 13);
      expect(unitIn(again, plain).xp, 0);
      // An old save without the fields gives a recruit.
      final old = Map<String, dynamic>.from(plain.toJson())..remove('xp');
      expect(UnitFactory.fromJson(old).xp, 0);
    });

    test('the checksum sees XP, and the fast hash equals the one of the JSON text', () {
      final k = make(UnitType.knight, 1, 0, xp: 13);
      final g = k.copyWith(combatCapability: k.combatCapability!.copyWith(xp: 13, guardRound: 4));
      final a = world(units: [k, make(UnitType.archer, 2, 2, owner: 'ai_player')]);
      final b = a.copyWith(units: [g, a.units[1]]);
      final c = a.copyWith(units: [make(UnitType.knight, 1, 0, xp: 5).copyWith(id: k.id), a.units[1]]);
      for (final s in [a, b, c]) {
        expect(GameRecorder.checksum(s), GameRecorder.checksumOfText(s));
      }
      expect(GameRecorder.checksum(a), isNot(GameRecorder.checksum(c)));
      expect(GameRecorder.checksum(b), isNot(GameRecorder.checksum(c)));
    });
  });

  group('overview', () {
    test('army ranks by rank and by group', () {
      final units = [
        make(UnitType.knight, 0, 0),
        make(UnitType.knight, 0, 1, xp: 9),
        make(UnitType.archer, 0, 2, xp: 40),
        make(UnitType.archer, 0, 3, xp: 32),
        make(UnitType.soldierTroop, 0, 4, xp: 8),
        make(UnitType.commander, 0, 5, xp: 99),
        UnitFactory.createUnit(UnitType.farmer, pos(1, 1), ownerID: 'player'),
        make(UnitType.tank, 1, 1, owner: 'ai_player', xp: 50),
      ];
      final s = world(units: units);
      final r = VeteranRules.armyRanks(s, 'player');
      expect(r.total, const RankCounts(1, 2, 2));
      expect(r.total.total, 5);
      expect(r.total.share(UnitRank.elite), closeTo(0.4, 1e-9));
      expect(r.byGroup[ArmyGroup.cavalry], const RankCounts(1, 1, 0));
      expect(r.byGroup[ArmyGroup.ranged], const RankCounts(0, 0, 2));
      expect(r.byGroup[ArmyGroup.infantry], const RankCounts(0, 1, 0));
      expect(r.byGroup.containsKey(ArmyGroup.armour), isFalse);
      expect(VeteranRules.armyRanks(s, 'ai_player').byGroup[ArmyGroup.armour], const RankCounts(0, 0, 1));
    });
  });

  group('computer players', () {
    test('strength estimates see the rank, the net and the score do not', () {
      final r = make(UnitType.knight, 0, 0);
      final v = make(UnitType.knight, 0, 0, xp: 8);
      final e = make(UnitType.knight, 0, 0, xp: 32);
      final s0 = world();
      expect(AiView.powerOf(s0, r), AiView.strengthOf(r));
      expect(AiView.powerOf(s0, v), greaterThan(AiView.powerOf(s0, r)));
      expect(AiView.powerOf(s0, e), greaterThan(AiView.powerOf(s0, v)));
      expect(AiView.strengthOf(e), AiView.strengthOf(r), reason: 'the base strength ignores ranks');
      // Modest: an Elite is worth well under +20 %.
      expect(AiView.powerOf(s0, e) / AiView.powerOf(s0, r), lessThan(1.2));
    });

    test('the neural observation does not change with ranks', () {
      GameRng.seed(2);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 3);
      final s = c.read(gameStateProvider);
      final ranked = s.copyWith(units: [
        for (final u in s.units)
          u.combatCapability == null ? u : u.copyWith(combatCapability: u.combatCapability!.copyWith(xp: 40)),
      ]);
      final a = Observation.encode(s, 'ai_player_1', AiMemory(), null);
      final b = Observation.encode(ranked, 'ai_player_1', AiMemory(), null);
      expect(b, a);
    });

    test('the tactics damage estimate equals the real fight, with ranks', () {
      for (final ax in [0, 8, 32]) {
        for (final dx in [0, 8, 32]) {
          final a = make(UnitType.tank, 1, 0, owner: 'ai_player', xp: ax);
          var d = make(UnitType.knight, 0, 0, xp: dx);
          d = d.copyWith(combatCapability: d.combatCapability!.copyWith(maxHealth: 5000, currentHealth: 5000));
          final s = world(units: [a, d]);
          final t = Tactics(s, 'ai_player');
          expect(t.damage(a, d), hurtOf(s, a, d), reason: 'attacker $ax defender $dx');
        }
      }
    });

    test('a short game of computer players runs, fights and promotes units without errors', () {
      TurnOrchestrator.verbose = false;
      GameRng.seed(3);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 2, distance: StartDistance.near);
      c.read(gameStateProvider.notifier).setAiProfile(AiDifficulty.medium.profile);
      final ctl = c.read(gameControllerProvider);
      final before = TurnOrchestrator.agentErrors;
      var promoted = 0;
      for (var i = 0; i < 160 && !c.read(gameStateProvider).isGameOver; i++) {
        ctl.endTurn();
        promoted += c.read(gameStateProvider).events.promotions.where((p) => p.round == c.read(gameStateProvider).turn - 1).length;
      }
      expect(TurnOrchestrator.agentErrors, before);
      final s = c.read(gameStateProvider);
      expect(s.units.any((u) => u.xp > 0) || promoted > 0, isTrue, reason: 'fights give experience');
      // Everything is consistent: every unit of a rank above Recruit has the XP for it.
      for (final u in s.units) {
        expect(VeteranRules.rankOf(u) == UnitRank.recruit || u.xp >= VeteranRules.veteranXp, isTrue);
        if (u.xp > 0) expect(VeteranRules.canRank(u), isTrue, reason: '${u.type} has XP');
      }
    }, timeout: const Timeout(Duration(minutes: 3)));
  });
}

int hurtOf(GameState s, Unit a, Unit d) {
  final after = CombatSystem.performAttack(s, a, d);
  return d.currentHealth - (after.units.where((u) => u.id == d.id).firstOrNull?.currentHealth ?? 0);
}
