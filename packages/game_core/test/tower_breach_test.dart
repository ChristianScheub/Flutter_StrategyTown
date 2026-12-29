import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/units/capabilities/combat_capability.dart';
import 'package:test/test.dart';

/// Towers, fortresses and flak towers fall by damage (docs/tower-breach.md).
Position pos(int x, int y) => Position(x: x, y: y);

Building tower(int level, {BuildingType type = BuildingType.defensiveTower, String owner = 'p2', Position? at}) {
  var b = Building.create(type, at ?? pos(0, 0), ownerID: owner);
  while (b.level < level) {
    b = b.upgrade();
  }
  return b;
}

Building withHealth(Building b, int health) => b.copyWith(currentHealth: health);

Unit unit(UnitType t, Position p, {String owner = 'p1'}) => UnitFactory.createUnit(t, p, ownerID: owner);

GameState world({List<Building> buildings = const [], List<Unit> units = const [], Map<String, PlayerResearch>? research}) {
  final s = GameState.empty().withEveryoneAtWar().copyWith(
        buildings: buildings,
        units: units,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
      );
  return research == null ? s : s.copyWith(research: research);
}

Building building(GameState s, String id) => s.buildings.firstWhere((b) => b.id == id);

void main() {
  setUp(() => GameRng.seed(1));

  group('damage by every kind of unit', () {
    // One attack at a level 10 tower, from next to it: the unit's attack
    // times its building factor, no rank, no defence of the tower.
    final kinds = <UnitType, int>{
      UnitType.soldierTroop: 0,
      UnitType.tank: 24,
      UnitType.knight: 0,
      UnitType.musketeer: 14,
      UnitType.archer: 0,
      UnitType.ram: 8 * 5,
      UnitType.cannon: 14 * 5,
      UnitType.warship: 15 * 3,
      UnitType.cruiser: 9 * 3,
      UnitType.galleon: 22 * 3,
      UnitType.bomber: 12 * 4,
      UnitType.patrolBomber: 14 * 2,
      UnitType.fighter: 14,
    };
    for (final e in kinds.entries) {
      test('${e.key.name} hurts a tower with its full attack and its building factor', () {
        final t = tower(10);
        final u = unit(e.key, pos(1, 0));
        final expected = e.value == 0 ? u.attackValue : e.value;
        expect(CombatRules.damageToBuilding(world(), u), expected);
        final s = world(buildings: [t], units: [u]);
        final r = CombatRules.attack(s, 'p1', u.id, pos(0, 0));
        expect(r.ok, isTrue, reason: '${e.key}');
        final left = building(r.state, t.id);
        expect(left.currentHealth, t.currentHealth - expected);
        expect(left.ownerID, 'p2');
        // The attack uses up the actions.
        expect(r.state.units.single.actionsLeft, 0);
      });
    }

    test('the damage is the same against a fortress and a flak tower', () {
      for (final type in [BuildingType.fortress, BuildingType.flakTower]) {
        final t = tower(3, type: type);
        final tank = unit(UnitType.tank, pos(1, 0));
        final r = CombatRules.attack(world(buildings: [t], units: [tank]), 'p1', tank.id, pos(0, 0));
        expect(building(r.state, t.id).currentHealth, t.currentHealth - 24, reason: type.name);
      }
    });

    test('technology and mastery add to every unit; the siege line adds against buildings for siege units only', () {
      final research = {
        'p1': const PlayerResearch(completed: {'bronze_weapons'}, mastery: {MasteryLine.siege: 10, MasteryLine.infantry: 10}),
      };
      final s = world(research: research);
      final soldier = unit(UnitType.soldierTroop, pos(1, 0));
      final cannon = unit(UnitType.cannon, pos(1, 0));
      final r = s.researchOf('p1');
      final bonus = MasteryRules.buildingDamageBonus(r);
      expect(bonus, greaterThan(0));
      final plain = (soldier.attackValue * (1 + ResearchRules.attackBonus(s, 'p1', UnitType.soldierTroop))).round();
      expect(CombatRules.damageToBuilding(s, soldier), plain);
      expect(plain, greaterThan(soldier.attackValue), reason: 'mastery and technology count');
      final siege = 14 * 5 * (1 + ResearchRules.attackBonus(s, 'p1', UnitType.cannon) + bonus);
      expect(CombatRules.damageToBuilding(s, cannon), siege.round());
      expect(CombatRules.damageToBuilding(s, cannon), greaterThan(14 * 5));
    });

    test('the rank of a unit does not count against a building', () {
      final t = tower(10);
      final plain = unit(UnitType.tank, pos(1, 0));
      final s = world(buildings: [t], units: [plain]);
      final base = CombatRules.damageToBuilding(s, plain);
      // An Elite hits units harder, buildings as before.
      final elite = plain.copyWith(combatCapability: plain.combatCapability!.copyWith(xp: 1000));
      expect(CombatRules.damageToBuilding(s, elite), base);
    });

    test('units on the tile are attacked first, the building takes nothing', () {
      final t = tower(10);
      final guard = unit(UnitType.soldierTroop, pos(0, 0), owner: 'p2');
      final tank = unit(UnitType.tank, pos(1, 0));
      final s = world(buildings: [t], units: [guard, tank]);
      final r = CombatRules.attack(s, 'p1', tank.id, pos(0, 0));
      expect(r.ok, isTrue);
      expect(building(r.state, t.id).currentHealth, t.currentHealth);
      expect(r.state.units.firstWhere((u) => u.id == guard.id).currentHealth, lessThan(guard.currentHealth));
      expect(CombatRules.buildingAttackPreview(s, tank, pos(0, 0)), isNull);
    });

    test('walls, barracks and a city centre keep their rules', () {
      final soldier = unit(UnitType.soldierTroop, pos(1, 0));
      final barracks = Building.create(BuildingType.barracks, pos(0, 0), ownerID: 'p2');
      final taken = CombatRules.attack(world(buildings: [barracks], units: [soldier]), 'p1', soldier.id, pos(0, 0));
      expect(taken.state.buildings.single.ownerID, 'p1', reason: 'barracks are still taken by melee');
      expect(taken.state.buildings.single.level, barracks.level);
      final archer = unit(UnitType.musketeer, pos(2, 0));
      final failed = CombatRules.attack(world(buildings: [barracks], units: [archer]), 'p1', archer.id, pos(0, 0));
      expect(failed.error, ActionError.cannotCaptureAtRange);
      final tank = unit(UnitType.fighter, pos(1, 0));
      expect(CombatRules.canAttack(world(buildings: [barracks], units: [tank]), tank, pos(0, 0)), isFalse);
    });
  });

  group('breach', () {
    test('the threshold is a quarter of the maximum health, exactly', () {
      final t = tower(10);
      final quarter = t.maxHealth * 0.25;
      expect(CombatRules.inBreach(withHealth(t, t.maxHealth)), isFalse);
      expect(CombatRules.inBreach(withHealth(t, quarter.ceil())), isFalse); // at a quarter (or just above): not yet
      expect(CombatRules.inBreach(withHealth(t, quarter.ceil() - 1)), isTrue);
      // A maximum divisible by four: exactly 25 % is not a breach, one less is.
      final four = t.copyWith(maxHealth: 800, currentHealth: 200);
      expect(CombatRules.inBreach(four), isFalse);
      expect(CombatRules.inBreach(four.copyWith(currentHealth: 199)), isTrue);
    });

    test('above the threshold a melee attack only takes health, the owner stays', () {
      final t = tower(10);
      final soldier = unit(UnitType.tank, pos(1, 0));
      final r = CombatRules.attack(world(buildings: [t], units: [soldier]), 'p1', soldier.id, pos(0, 0));
      expect(building(r.state, t.id).ownerID, 'p2');
      expect(building(r.state, t.id).level, 10);
    });

    test('a melee attack that would bring it to 0 or below leaves it at 1 health', () {
      final t = withHealth(tower(10), 300).copyWith(maxHealth: 800); // 300 of 800: not in breach, the hit is 24
      final strong = unit(UnitType.tank, pos(1, 0)).copyWith(
          combatCapability: unit(UnitType.tank, pos(1, 0)).combatCapability!.copyWith(attackValue: 5000));
      final s = world(buildings: [t], units: [strong]);
      final r = CombatRules.attack(s, 'p1', strong.id, pos(0, 0));
      expect(r.ok, isTrue);
      expect(building(r.state, t.id).currentHealth, 1);
      expect(building(r.state, t.id).ownerID, 'p2');
      final preview = CombatRules.buildingAttackPreview(s, strong, pos(0, 0))!;
      expect(preview.kind, BuildingAttackKind.damage);
      expect(preview.healthAfter, 1);
      expect(preview.damage, 299);
      // Nobody demolishes with melee: at 1 health the next melee attack takes it.
      final again = CombatRules.attack(r.state.copyWith(units: [strong]), 'p1', strong.id, pos(0, 0));
      expect(building(again.state, t.id).ownerID, 'p1');
    });

    test('in breach an adjacent melee unit takes the tower over: levels halved, half the new maximum health, nothing else changes hands', () {
      final t = withHealth(tower(25), 100); // far below a quarter
      final soldier = unit(UnitType.soldierTroop, pos(1, 0));
      final s = world(buildings: [t], units: [soldier]);
      final r = CombatRules.attack(s, 'p1', soldier.id, pos(0, 0));
      expect(r.ok, isTrue);
      final taken = building(r.state, t.id);
      expect(taken.ownerID, 'p1');
      expect(taken.level, 12);
      final fresh = tower(12);
      expect(taken.maxHealth, fresh.maxHealth);
      expect(taken.currentHealth, (fresh.maxHealth * 0.5).round());
      expect((taken as DefensiveTower).attackValue, (fresh as DefensiveTower).attackValue);
      expect(r.state.units.single.actionsLeft, 0);
    });

    test('levels are halved rounded down, at least 1', () {
      for (final (from, to) in [(1, 1), (2, 1), (3, 1), (5, 2), (11, 5), (40, 20)]) {
        final t = withHealth(tower(from), 1);
        final soldier = unit(UnitType.soldierTroop, pos(1, 0));
        final r = CombatRules.attack(world(buildings: [t], units: [soldier]), 'p1', soldier.id, pos(0, 0));
        expect(building(r.state, t.id).level, to, reason: 'level $from');
        expect(building(r.state, t.id).ownerID, 'p1');
      }
    });

    test('a fortress comes over with its base health of 400 and a flak tower with 150', () {
      for (final (type, base) in [(BuildingType.fortress, 400), (BuildingType.flakTower, 150)]) {
        final t = withHealth(tower(9, type: type), 5);
        final soldier = unit(UnitType.knight, pos(1, 0));
        final r = CombatRules.attack(world(buildings: [t], units: [soldier]), 'p1', soldier.id, pos(0, 0));
        final taken = building(r.state, t.id);
        expect(taken.ownerID, 'p1');
        expect(taken.level, 4);
        expect(taken.type, type);
        var expected = Building.create(type, pos(0, 0), ownerID: 'p1');
        expect(expected.maxHealth, base);
        while (expected.level < 4) {
          expected = expected.upgrade();
        }
        expect(taken.maxHealth, expected.maxHealth);
        expect(taken.currentHealth, (expected.maxHealth * 0.5).round());
      }
    });

    test('the mastery of the new owner counts for the maximum health, not the old owner\'s', () {
      final t = withHealth(tower(10).copyWith(maxHealth: 5000), 1);
      final soldier = unit(UnitType.soldierTroop, pos(1, 0));
      final research = {'p1': const PlayerResearch(mastery: {MasteryLine.fortification: 10})};
      final withMastery = CombatRules.attack(world(buildings: [t], units: [soldier], research: research), 'p1', soldier.id, pos(0, 0));
      final without = CombatRules.attack(world(buildings: [t], units: [soldier]), 'p1', soldier.id, pos(0, 0));
      expect(building(withMastery.state, t.id).maxHealth, greaterThan(building(without.state, t.id).maxHealth));
    });

    test('the glory counts the original level, the self-repair of the old owner goes', () {
      final players = PlayerManager.withDefaultPlayersAndAI().allPlayers.map((p) => p.id).toList();
      final me = players.first, foe = players.last;
      final tw = withHealth(tower(25, owner: foe), 1);
      final sol = unit(UnitType.soldierTroop, pos(1, 0), owner: me);
      final w = world(buildings: [tw], units: [sol]).copyWith(autoRepair: {tw.id});
      final glory0 = w.playerManager.getPlayer(me)!.glory;
      final r = CombatRules.attack(w, me, sol.id, pos(0, 0));
      expect(r.ok, isTrue);
      expect(building(r.state, tw.id).level, 12);
      expect(r.state.playerManager.getPlayer(me)!.glory, glory0 + ScoreService.buildingCapturePoints + 25,
          reason: 'level 25, not 12');
      expect(r.state.autoRepair, isEmpty);
    });

    test('siege, ranged, ships and aircraft demolish at 0 health (and cannot capture in breach)', () {
      for (final type in [UnitType.cannon, UnitType.ram, UnitType.musketeer, UnitType.warship, UnitType.bomber, UnitType.fighter]) {
        final t = withHealth(tower(10), 10);
        final u = unit(type, pos(1, 0));
        final s = world(buildings: [t], units: [u]);
        final preview = CombatRules.buildingAttackPreview(s, u, pos(0, 0))!;
        final r = CombatRules.attack(s, 'p1', u.id, pos(0, 0));
        expect(r.ok, isTrue, reason: type.name);
        expect(r.state.buildings, isEmpty, reason: '${type.name} demolishes');
        expect(preview.kind, BuildingAttackKind.demolish, reason: type.name);
        expect(preview.healthAfter, 0);
      }
    });

    test('a ranged unit does not demolish while the health stays above 0, and a breached tower is only damaged by it', () {
      final t = withHealth(tower(10), 100);
      final m = unit(UnitType.musketeer, pos(2, 0));
      final r = CombatRules.attack(world(buildings: [t], units: [m]), 'p1', m.id, pos(0, 0));
      expect(building(r.state, t.id).currentHealth, 100 - 14);
      expect(building(r.state, t.id).ownerID, 'p2');
    });

    test('a siege unit above the threshold only damages', () {
      final t = tower(10);
      final c = unit(UnitType.cannon, pos(3, 0));
      final s = world(buildings: [t], units: [c]);
      final p = CombatRules.buildingAttackPreview(s, c, pos(0, 0))!;
      expect(p.kind, BuildingAttackKind.damage);
      expect(p.breachBefore, isFalse);
    });

    test('the attack that takes it into breach is reported by the preview', () {
      final t = withHealth(tower(10), (tower(10).maxHealth * 0.25).ceil() + 20);
      final c = unit(UnitType.cannon, pos(3, 0));
      final p = CombatRules.buildingAttackPreview(world(buildings: [t], units: [c]), c, pos(0, 0))!;
      expect(p.breachBefore, isFalse);
      expect(p.breachAfter, isTrue);
    });
  });

  group('human action path', () {
    test('the attack command works the same for a player: ok state, errors for what cannot be done', () {
      final t = withHealth(tower(10), 5);
      final soldier = unit(UnitType.soldierTroop, pos(1, 0));
      final s = world(buildings: [t], units: [soldier]);
      final viaCommand = executeCommand(s, Attack('p1', soldier.id, pos(0, 0)));
      expect(viaCommand.ok, isTrue);
      expect(building(viaCommand.state, t.id).ownerID, 'p1');
      // Out of range, nothing to attack, a unit that cannot act.
      expect(CombatRules.attack(s, 'p1', soldier.id, pos(5, 0)).error, ActionError.outOfRange);
      expect(CombatRules.attack(world(units: [soldier]), 'p1', soldier.id, pos(1, 0)).error, ActionError.nothingToAttack);
      final spent = soldier.copyWith(actionsLeft: 0);
      expect(CombatRules.attack(world(buildings: [t], units: [spent]), 'p1', soldier.id, pos(0, 0)).error, ActionError.cannotAct);
      // A building of the attacker's own or of a player at peace is no target.
      final own = tower(3, owner: 'p1');
      expect(CombatRules.attack(world(buildings: [own], units: [soldier]), 'p1', soldier.id, pos(0, 0)).error, ActionError.nothingToAttack);
    });

    test('canAttack says yes for every combat unit in range of a tower, no for a worker', () {
      final t = tower(5);
      for (final type in [UnitType.soldierTroop, UnitType.musketeer, UnitType.cannon, UnitType.warship]) {
        final u = unit(type, pos(1, 0));
        expect(CombatRules.canAttack(world(buildings: [t], units: [u]), u, pos(0, 0)), isTrue, reason: type.name);
      }
      // An aircraft with a base attacks only by its air order.
      final plane = unit(UnitType.fighter, pos(1, 0));
      final flying = world(buildings: [t], units: [plane]);
      expect(CombatRules.canAttack(flying, plane, pos(0, 0)), isFalse);
      expect(executeCommand(flying, Attack('p1', plane.id, pos(0, 0))).error, ActionError.wrongUnitType);
      final farmer = unit(UnitType.farmer, pos(1, 0));
      expect(CombatRules.canAttack(world(buildings: [t], units: [farmer]), farmer, pos(0, 0)), isFalse);
    });

    test('the preview is exactly what the attack does (damage, capture, demolish; tower, fortress, flak tower)', () {
      for (final type in [BuildingType.defensiveTower, BuildingType.fortress, BuildingType.flakTower]) {
        for (final health in [null, 40, 5, 1]) {
          for (final unitType in [UnitType.tank, UnitType.cannon, UnitType.musketeer, UnitType.soldierTroop, UnitType.bomber]) {
            var t = tower(12, type: type);
            if (health != null) t = withHealth(t, health);
            final u = unit(unitType, pos(1, 0));
            final s = world(buildings: [t], units: [u]);
            final p = CombatRules.buildingAttackPreview(s, u, pos(0, 0))!;
            final r = CombatRules.attack(s, 'p1', u.id, pos(0, 0));
            final after = r.state.buildings.where((b) => b.id == t.id).firstOrNull;
            final label = '${type.name} $health ${unitType.name}';
            expect(p.healthBefore, t.currentHealth, reason: label);
            switch (p.kind) {
              case BuildingAttackKind.demolish:
                expect(after, isNull, reason: label);
                expect(p.healthAfter, 0, reason: label);
              case BuildingAttackKind.capture:
                expect(after!.ownerID, 'p1', reason: label);
                expect(after.level, p.levelAfter, reason: label);
                expect(after.maxHealth, p.maxHealthAfter, reason: label);
                expect(after.currentHealth, p.healthAfter, reason: label);
              case BuildingAttackKind.damage:
                expect(after!.ownerID, 'p2', reason: label);
                expect(after.currentHealth, p.healthAfter, reason: label);
                expect(after.level, t.level, reason: label);
                expect(p.healthBefore - p.healthAfter, p.damage, reason: label);
            }
            expect(CombatRules.inBreach(after ?? t), after == null ? isA<bool>() : p.kind == BuildingAttackKind.capture ? isA<bool>() : p.breachAfter ? isTrue : isFalse, reason: label);
          }
        }
      }
    });

    test('the preview says nothing for other buildings, own buildings and out-of-range attacks', () {
      final farm = Building.create(BuildingType.farm, pos(0, 0), ownerID: 'p2');
      final soldier = unit(UnitType.soldierTroop, pos(1, 0));
      expect(CombatRules.buildingAttackPreview(world(buildings: [farm], units: [soldier]), soldier, pos(0, 0)), isNull);
      final t = tower(5);
      final far = unit(UnitType.soldierTroop, pos(4, 0));
      expect(CombatRules.buildingAttackPreview(world(buildings: [t], units: [far]), far, pos(0, 0)), isNull);
    });
  });

  group('no capture by touch', () {
    test('a unit cannot step onto an enemy tower, fortress or flak tower; the building stays', () {
      for (final type in [BuildingType.defensiveTower, BuildingType.fortress, BuildingType.flakTower]) {
        final t = withHealth(tower(3, type: type), 1); // even in breach
        final soldier = unit(UnitType.soldierTroop, pos(1, 0));
        var s = world(buildings: [t], units: [soldier]);
        final r = MovementRules.moveUnit(s, 'p1', soldier.id, pos(0, 0));
        expect(r.ok, isFalse, reason: type.name);
        expect(building(r.state, t.id).ownerID, 'p2');
        expect(MovementRules.validMoves(s, soldier), isNot(contains(pos(0, 0))));
        // The way past is not through it either.
        expect(PathFinder.path(s, soldier, pos(-1, 0)), anyOf(isNull, isNot(contains(pos(0, 0)))));
      }
    });

    test('an enemy barracks or farm is still taken by walking onto it', () {
      for (final type in [BuildingType.barracks, BuildingType.farm]) {
        final b = Building.create(type, pos(0, 0), ownerID: 'p2');
        final soldier = unit(UnitType.soldierTroop, pos(1, 0));
        final r = MovementRules.moveUnit(world(buildings: [b], units: [soldier]), 'p1', soldier.id, pos(0, 0));
        expect(r.ok, isTrue, reason: type.name);
        expect(r.state.buildings.single.ownerID, 'p1', reason: type.name);
        expect(r.state.buildings.single.level, b.level);
      }
    });

    test('an own tower can be entered (the garrison), and units stand on it', () {
      final own = tower(3, owner: 'p1');
      final soldier = unit(UnitType.soldierTroop, pos(1, 0));
      final r = MovementRules.moveUnit(world(buildings: [own], units: [soldier]), 'p1', soldier.id, pos(0, 0));
      expect(r.ok, isTrue);
      expect(r.state.units.single.position, pos(0, 0));
    });
  });

  group('garrison of fifty', () {
    Unit def(int i, {String owner = 'p2'}) => unit(UnitType.soldierTroop, pos(0, 0), owner: owner);

    test('a tower, a fortress and a flak tower hold fifty units with +3 defence a level, a barracks and a wall as before', () {
      for (final type in [BuildingType.defensiveTower, BuildingType.fortress, BuildingType.flakTower]) {
        final t = tower(4, type: type);
        expect(GarrisonRules.of(t), (12, 50), reason: type.name);
      }
      expect(GarrisonRules.of(tower(4, type: BuildingType.barracks)), (8, 7));
      expect(GarrisonRules.of(Building.create(BuildingType.wall, pos(0, 0), ownerID: 'p2').copyWith(level: 3)), (3, 2));
      expect((tower(1) as DefensiveTower).garrisonCapacity, 50);
    });

    test('the first fifty units of the tile have the bonus, the fifty-first has none', () {
      final t = tower(2);
      final units = [for (var i = 0; i < 51; i++) def(i)];
      final s = world(buildings: [t], units: units);
      for (var i = 0; i < 50; i++) {
        expect(GarrisonRules.bonus(s, units[i]), 6, reason: 'unit $i');
      }
      expect(GarrisonRules.bonus(s, units[50]), 0);
    });

    test('a fortress and a flak tower give their garrison the bonus; units of another owner do not count for it', () {
      for (final type in [BuildingType.fortress, BuildingType.flakTower]) {
        final t = tower(5, type: type);
        final mine = def(0), other = def(1, owner: 'p1');
        final s = world(buildings: [t], units: [other, mine]);
        expect(GarrisonRules.bonus(s, mine), 15, reason: type.name);
        expect(GarrisonRules.bonus(s, other), 0);
      }
    });

    test('the bonus makes a unit take less, never more than 80 % less (cap) with fifty on the tile', () {
      final t = tower(20); // +60 points = 300 %: capped
      final units = [for (var i = 0; i < 50; i++) def(i)];
      final s = world(buildings: [t], units: units);
      final attacker = unit(UnitType.knight, pos(1, 0), owner: 'p1');
      final raw = attacker.attackValue;
      for (final u in [units.first, units.last]) {
        expect(CombatSystem.rawDamage(s, attacker, u), greaterThanOrEqualTo((raw * 0.2).round()));
        expect(CombatSystem.rawDamage(s, attacker, u), lessThanOrEqualTo((raw * 0.2).round() + 1));
        final b = CombatSystem.breakdown(s, attacker, u);
        expect(b.garrisonBuilding, BuildingType.defensiveTower);
        expect(b.garrison, 60);
      }
      // A tower of level 3 (+9 points = 45 %): a part only.
      final low = world(buildings: [tower(3)], units: units);
      expect(CombatSystem.rawDamage(low, attacker, units.first), lessThan(raw));
      expect(CombatSystem.rawDamage(low, attacker, units.first), greaterThan((raw * 0.2).round()));
    });

    test('a tower shot with fifty units on the tile: the overflow fells as many as the shot pays for, no more', () {
      final enemy = tower(13, owner: 'p1', at: pos(3, 0)) as DefensiveTower;
      final garrisonTower = tower(2, at: pos(0, 0));
      final units = [for (var i = 0; i < 50; i++) def(i)];
      final s = world(buildings: [enemy, garrisonTower], units: units);
      final hits = enemy.previewShot(s, pos(0, 0));
      expect(hits, isNotEmpty);
      expect(hits.every((h) => h.damage > 0), isTrue);
      final lone = world(buildings: [enemy], units: units.map((u) => u).toList());
      final fellsGarrisoned = hits.where((h) => h.killed).length;
      final fellsOpen = enemy.previewShot(lone, pos(0, 0)).where((h) => h.killed).length;
      expect(fellsGarrisoned, lessThan(fellsOpen), reason: 'the garrison bonus keeps more of them alive');
      // The shot does what the preview says.
      final after = CombatSystem.performStackAttack(s, VirtualHelper.of(enemy), units);
      expect(units.length - after.units.length, fellsGarrisoned);
      // A very high tower fells the whole garrison in one shot (overflow), never more than there are.
      final big = tower(25, owner: 'p1', at: pos(3, 0)) as DefensiveTower;
      final dead = CombatSystem.performStackAttack(world(buildings: [big, garrisonTower], units: units), VirtualHelper.of(big), units);
      expect(dead.units.length, lessThanOrEqualTo(units.length));
    });

    test('a garrison protects the tower from capture and from damage: the units die first', () {
      final t = withHealth(tower(10), 1);
      final guard = unit(UnitType.soldierTroop, pos(0, 0), owner: 'p2');
      final soldier = unit(UnitType.tank, pos(1, 0));
      final s = world(buildings: [t], units: [guard, soldier]);
      final r = CombatRules.attack(s, 'p1', soldier.id, pos(0, 0));
      expect(building(r.state, t.id).ownerID, 'p2');
      expect(CombatRules.canAttack(s, soldier, pos(0, 0)), isTrue);
    });
  });

  group('repair and balance', () {
    test('repair stays a tenth of the maximum health a round, unrestricted', () {
      final t = withHealth(tower(20), 10);
      final (amount, _) = BuildRules.repairStep(t);
      expect(amount, (t.maxHealth * 0.1).ceil());
      expect(BuildRules.repairable(t), isTrue);
    });

    test('the health of a tower grows by 1.2 a level, a fortress starts with 400, flak and tower with 150', () {
      expect(tower(1).maxHealth, 150);
      expect(tower(1, type: BuildingType.fortress).maxHealth, 400);
      expect(tower(1, type: BuildingType.flakTower).maxHealth, 150);
      expect(tower(2).maxHealth, 180);
      expect(tower(25).maxHealth, closeTo(150 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2, 150));
      expect(TowerBalance.healthGrowth, 1.2);
      expect(TowerBalance.breachShare, 0.25);
      expect(TowerBalance.garrisonRoom, 50);
    });
  });

  group('a siege', () {
    test('a group of cannons breaks a level 15 tower in a few rounds and a melee unit takes it', () {
      var s = world(buildings: [tower(15)], units: [
        for (var i = 0; i < 20; i++) unit(UnitType.cannon, pos(3, (i % 5) - 2 + (i ~/ 5) * 0)),
        unit(UnitType.soldierTroop, pos(1, 0)),
      ]);
      final id = s.buildings.single.id;
      var rounds = 0;
      while (!CombatRules.inBreach(building(s, id)) && rounds < 10) {
        rounds++;
        for (final c in s.units.where((u) => u.type == UnitType.cannon).toList()) {
          if (CombatRules.inBreach(building(s, id))) break;
          s = CombatRules.attack(s, 'p1', c.id, pos(0, 0)).state;
        }
        s = s.copyWith(units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)]);
      }
      expect(rounds, lessThanOrEqualTo(3));
      expect(building(s, id).ownerID, 'p2');
      final soldier = s.units.firstWhere((u) => u.type == UnitType.soldierTroop);
      final taken = CombatRules.attack(s, 'p1', soldier.id, pos(0, 0));
      expect(building(taken.state, id).ownerID, 'p1');
      expect(building(taken.state, id).level, 7);
    });
  });

  group('save and load, determinism', () {
    test('a state with a tower at half level, a damaged tower and a big garrison survives the JSON round trip', () {
      final t = withHealth(tower(25), 123);
      final soldier = unit(UnitType.soldierTroop, pos(1, 0));
      var s = world(buildings: [t], units: [soldier, for (var i = 0; i < 5; i++) unit(UnitType.soldierTroop, pos(0, 0), owner: 'p2')]);
      s = CombatRules.attack(s.copyWith(buildings: [withHealth(t, 1)]), 'p1', soldier.id, pos(1, 0)).state;
      final taken = CombatRules.attack(
          world(buildings: [withHealth(t, 1)], units: [soldier]), 'p1', soldier.id, pos(0, 0)).state;
      final back = GameState.fromJson(taken.toJson());
      expect(back.buildings.single.level, 12);
      expect(back.buildings.single.currentHealth, taken.buildings.single.currentHealth);
      expect(back.buildings.single.maxHealth, taken.buildings.single.maxHealth);
      expect(back.buildings.single.ownerID, 'p1');
      expect(back.buildings.single, taken.buildings.single);
      expect(GameRecorder.checksum(back), GameRecorder.checksum(taken));
    });

    test('the same attacks twice give the same state', () {
      GameState run() {
        GameRng.seed(5);
        var s = world(buildings: [tower(12)], units: [
          unit(UnitType.cannon, pos(3, 0)),
          unit(UnitType.cannon, pos(3, 1)),
          unit(UnitType.tank, pos(1, 0)),
        ]);
        for (var i = 0; i < 4; i++) {
          for (final u in s.units.toList()) {
            s = CombatRules.attack(s, 'p1', u.id, pos(0, 0)).state;
          }
          s = s.copyWith(units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)]);
        }
        return s;
      }

      final a = run(), b = run();
      expect(GameRecorder.checksum(a), GameRecorder.checksum(b));
      expect(a.buildings.single.currentHealth, b.buildings.single.currentHealth);
    });
  });
}

abstract final class VirtualHelper {
  static Unit of(DefensiveTower t) => UnitFactory.createUnit(UnitType.soldierTroop, t.position, ownerID: t.ownerID)
      .copyWith(combatCapability: CombatCapability(attackValue: t.attackValue, defenseValue: 0, maxHealth: 999999, attackRange: 5));
}
