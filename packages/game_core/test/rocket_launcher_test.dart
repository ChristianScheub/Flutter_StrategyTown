import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The rocket launcher and the area attack (arsenal concept 6.2.1 rule 10, stage 12; checklist 12 "`rocketLauncher` splash test"):
/// `UnitSpec.splash` is the radius, in Manhattan tiles, of an area attack. The attack is aimed at one target as ever; then every other
/// unit within the radius of the target tile that belongs to a player the attacker's owner is at war with takes half of the damage
/// that `CombatSystem.attackDamage` gives for that unit. Own, allied and peaceful units and units aboard a boat are never hit,
/// buildings are never damaged by it, and the preview and the attack call one function (`CombatSystem.splashHits`).

Position pos(int x, int y) => Position(x: x, y: y);

/// Players a (the attacker), b (the enemy), c (an ally of a), d (at peace with a). Open land from -10 to 10 with a strip of water at x = 4.
GameState world({List<Unit> units = const [], List<Building> buildings = const [], Map<String, List<String>> cargo = const {}}) {
  var map = GameState.empty().map;
  for (var x = -10; x <= 10; x++) {
    for (var y = -10; y <= 10; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: x == 4 ? TileType.water : TileType.grass));
    }
  }
  var diplomacy = Diplomacy().copyWith(defaultStatus: DiplomaticStatus.war);
  diplomacy = diplomacy.withRelation('a', 'c', const Relation(DiplomaticStatus.alliance, since: 0));
  diplomacy = diplomacy.withRelation('a', 'd', const Relation(DiplomaticStatus.peace, since: 0));
  return GameState.empty().copyWith(
    map: map,
    units: units,
    buildings: buildings,
    cargo: cargo,
    diplomacy: diplomacy,
    playerManager: PlayerManager(players: {
      for (final id in ['a', 'b', 'c', 'd']) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
    }),
    currentPlayerId: 'a',
    turn: 5,
  );
}

Unit unit(UnitType t, int x, int y, String owner) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

int healthOf(GameState s, Unit u) => s.units.where((x) => x.id == u.id).map((x) => x.currentHealth).firstOrNull ?? 0;

void main() {
  setUp(() => GameRng.seed(1));

  group('the rocket launcher', () {
    test('has the numbers of 6.3: 14 / 1 / 60, range 5, one action, building damage 3, splash 1, role siege, no capture', () {
      final u = unit(UnitType.rocketLauncher, 0, 0, 'a');
      final cap = u.combatCapability!;
      expect((cap.attackValue, cap.defenseValue, cap.maxHealth, cap.attackRange, u.maxActions), (14, 1, 60, 5, 1));
      final spec = UnitSpecs.of(UnitType.rocketLauncher);
      expect((spec.splash, spec.buildingDamage, spec.captures, spec.role), (1, 3, false, CombatRole.siege));
      expect(UnitSpecs.of(UnitType.cannon).splash, 0, reason: 'the area attack changes no unit that exists (default 0)');
    });

    test('the aimed target takes all of the damage and every enemy unit within one tile takes half of what it would take from a strike of its own', () {
      final rl = unit(UnitType.rocketLauncher, 0, 0, 'a');
      final target = unit(UnitType.soldierTroop, 3, 0, 'b'); // the aimed unit
      final beside = unit(UnitType.musketeer, 3, 1, 'b'); // one tile away
      final stacked = unit(UnitType.mercenary, 3, 0, 'b'); // on the tile of the target
      final far = unit(UnitType.archer, 3, 2, 'b'); // two tiles away: out of the area
      final s = world(units: [rl, target, beside, stacked, far]);
      final r = CombatRules.attack(s, 'a', rl.id, pos(3, 0));
      expect(r.ok, isTrue, reason: r.error?.name);
      final after = r.state;
      // The aimed unit is the first of its tile in the order of the shot (`targetAt`); the other one on the tile is in the area.
      final aimedId = CombatRules.targetAt(s, rl, pos(3, 0))!.id;
      final aimed = [target, stacked].firstWhere((u) => u.id == aimedId);
      final other = aimed.id == target.id ? stacked : target;
      expect(healthOf(after, aimed), aimed.currentHealth - CombatSystem.attackDamage(s, rl, aimed));
      for (final u in [other, beside]) {
        final half = (CombatSystem.attackDamage(s, rl, u) * 0.5).round().clamp(1, u.currentHealth);
        expect(healthOf(after, u), u.currentHealth - half, reason: u.type.name);
      }
      expect(healthOf(after, far), far.currentHealth, reason: 'two tiles away is out of the area of radius 1');
      // It uses up the action, like every attack.
      expect(after.units.firstWhere((u) => u.id == rl.id).actionsLeft, 0);
    });

    test('own units, allied units, units of a player at peace and units aboard a boat are never hit; an aircraft that it cannot shoot at is not either', () {
      final rl = unit(UnitType.rocketLauncher, 0, 0, 'a');
      final target = unit(UnitType.soldierTroop, 3, 0, 'b');
      final own = unit(UnitType.soldierTroop, 3, 1, 'a');
      final ally = unit(UnitType.soldierTroop, 2, 0, 'c');
      final peace = unit(UnitType.soldierTroop, 3, -1, 'd');
      final boat = unit(UnitType.scoutBoat, 4, 0, 'b'); // on the water strip
      final passenger = unit(UnitType.musketeer, 4, 0, 'b');
      final plane = unit(UnitType.fighter, 3, 1, 'b');
      final s = world(units: [rl, target, own, ally, peace, boat, passenger, plane], cargo: {boat.id: [passenger.id]});
      final r = CombatRules.attack(s, 'a', rl.id, pos(3, 0));
      expect(r.ok, isTrue, reason: r.error?.name);
      for (final u in [own, ally, peace, passenger, plane]) {
        expect(healthOf(r.state, u), u.currentHealth, reason: '${u.type.name} of ${u.ownerID}');
      }
      expect(healthOf(r.state, boat), lessThan(boat.currentHealth), reason: 'the boat is in the area, the passenger is not');
      expect(CombatSystem.splashTargets(s, rl, target).map((u) => u.id), [boat.id]);
    });

    test('a unit that the attack kills falls, and the units of the area that survive keep what is left', () {
      final rl = unit(UnitType.rocketLauncher, 0, 0, 'a');
      final target = unit(UnitType.soldierTroop, 3, 0, 'b');
      final weak = unit(UnitType.archer, 3, 1, 'b');
      final weakened = weak.copyWith(combatCapability: weak.combatCapability!.copyWith(currentHealth: 1));
      final s = world(units: [rl, target, weakened]);
      final after = CombatRules.attack(s, 'a', rl.id, pos(3, 0)).state;
      expect(after.units.where((u) => u.id == weakened.id), isEmpty, reason: 'at 1 health it falls to half of the attack');
      expect(after.units.where((u) => u.id == rl.id), isNotEmpty);
    });

    test('a building is never damaged by the area: an attack on a building hurts only that building, and the units beside it stay unhurt', () {
      final rl = unit(UnitType.rocketLauncher, 0, 0, 'a');
      final library = Building.create(BuildingType.library, pos(3, 0), ownerID: 'b');
      final farm = Building.create(BuildingType.farm, pos(3, 1), ownerID: 'b');
      final guard = unit(UnitType.soldierTroop, 3, 1, 'b');
      final s = world(units: [rl, guard], buildings: [library, farm]);
      final r = CombatRules.attack(s, 'a', rl.id, pos(3, 0));
      expect(r.ok, isTrue, reason: r.error?.name);
      expect(healthOf(r.state, guard), guard.currentHealth, reason: 'there is no aimed unit: the area belongs to an attack on a unit');
      expect(r.state.buildings.firstWhere((b) => b.id == farm.id).currentHealth, farm.currentHealth);
    });

    test('a unit without a splash hits its target only, and a stealth unit that the area hits is exposed for two rounds (6.2.2 rule 8)', () {
      final cannon = unit(UnitType.cannon, 0, 0, 'a');
      final target = unit(UnitType.soldierTroop, 3, 0, 'b');
      final beside = unit(UnitType.musketeer, 3, 1, 'b');
      final s = world(units: [cannon, target, beside]);
      expect(CombatSystem.splashTargets(s, cannon, target), isEmpty);
      expect(CombatSystem.splashHits(s, cannon, target), isEmpty);
      expect(healthOf(CombatRules.attack(s, 'a', cannon.id, pos(3, 0)).state, beside), beside.currentHealth);

      final rl = unit(UnitType.rocketLauncher, 0, 0, 'a');
      final sub = unit(UnitType.submarine, 4, 0, 'b'); // on the water, within one tile of the aimed unit
      final t = world(units: [rl, target, sub]);
      final r = CombatRules.attack(t, 'a', rl.id, pos(3, 0));
      final hurt = r.state.units.firstWhere((u) => u.id == sub.id);
      expect(hurt.currentHealth, lessThan(sub.currentHealth));
      expect(hurt.combatCapability!.exposedRound, t.turn + StealthRules.exposeRounds);
      expect(StealthRules.isExposed(r.state, hurt), isTrue);
    });

    test('the preview and the attack agree: AttackBreakdown.splash lists the units the attack hurts, with the damage each takes, and says so in a line', () {
      final rl = unit(UnitType.rocketLauncher, 0, 0, 'a');
      final target = unit(UnitType.soldierTroop, 3, 0, 'b');
      final beside = unit(UnitType.tank, 3, 1, 'b');
      final other = unit(UnitType.archer, 2, 0, 'b');
      final s = world(units: [rl, target, beside, other]);
      final preview = CombatSystem.breakdown(s, rl, target);
      expect(preview.damage, CombatSystem.attackDamage(s, rl, target));
      expect(preview.splash.map((h) => h.unit.id), unorderedEquals([beside.id, other.id]));
      final after = CombatRules.attack(s, 'a', rl.id, pos(3, 0)).state;
      for (final h in preview.splash) {
        expect(healthOf(after, h.unit), h.unit.currentHealth - h.damage, reason: h.unit.type.name);
        expect(h.damage, greaterThanOrEqualTo(1));
      }
      expect(preview.lines.map((l) => l.key), contains('splash'));
      expect(preview.lines.firstWhere((l) => l.key == 'splash').label, 'Also hits 2 units');
      expect(preview.lines.firstWhere((l) => l.key == 'splash').active, isFalse, reason: 'informative: it changes no factor of the aimed target');
      // A unit without a splash has no such line.
      final cannon = unit(UnitType.cannon, 0, 1, 'a');
      expect(CombatSystem.breakdown(s.copyWith(units: [cannon, target]), cannon, target).lines.map((l) => l.key), isNot(contains('splash')));
    });

    test('the same attack twice on the same state gives the same state (no draw, no order that depends on anything but the unit list)', () {
      final rl = unit(UnitType.rocketLauncher, 0, 0, 'a');
      final units = [rl, unit(UnitType.soldierTroop, 3, 0, 'b'), unit(UnitType.musketeer, 3, 1, 'b'), unit(UnitType.archer, 2, 0, 'b')];
      final s = world(units: units);
      final one = CombatRules.attack(s, 'a', rl.id, pos(3, 0)).state;
      final two = CombatRules.attack(s, 'a', rl.id, pos(3, 0)).state;
      expect(one.units.map((u) => (u.id, u.currentHealth, u.actionsLeft)).toList(), two.units.map((u) => (u.id, u.currentHealth, u.actionsLeft)).toList());
    });
  });
}
