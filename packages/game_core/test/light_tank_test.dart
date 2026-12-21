import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The light tank (arsenal concept, D-35, K-27, stage 12; checklist 12): 15/5/90, range 2, **9 actions** (three times the driving range of
/// the tank), vision 3. It is weak when caught (defence 5, health 90: the armour counters hit it hard), and it captures like the other
/// combat units: a raid on a building that nobody guards is the risk (K-27). The 18 tiles it walks with the stride of `exoskeletons` are
/// tested in stage 14 (`light_tank_raid_test`).

Position pos(int x, int y) => Position(x: x, y: y);

/// Grass from x = -20 to 20 and y = -12 to 12, all players at war, 'player' to move.
GameState land({List<Building> buildings = const [], List<Unit> units = const []}) {
  var map = GameState.empty().map;
  for (var x = -20; x <= 20; x++) {
    for (var y = -12; y <= 12; y++) {
      final p = pos(x, y);
      map = map.withTile(Tile(position: p, type: TileType.grass, hasBuilding: buildings.any((b) => b.position == p)));
    }
  }
  // A city each, far away: a game with no city is over.
  final homes = [
    Building.create(BuildingType.cityCenter, pos(-19, 11), ownerID: 'player'),
    Building.create(BuildingType.cityCenter, pos(19, -11), ownerID: 'ai_player'),
  ];
  return GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        buildings: [...homes, ...buildings],
        units: units,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
        turn: 5,
      );
}

Unit unit(UnitType t, int x, int y, {String owner = 'player'}) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

void main() {
  setUp(() => GameRng.seed(1));

  group('the light tank', () {
    test('has the numbers of 6.3 and D-35: 15 / 5 / 90, range 2, 9 actions, vision 3, role armour, in the armour line', () {
      final u = unit(UnitType.lightTank, 0, 0);
      final cap = u.combatCapability!;
      expect((cap.attackValue, cap.defenseValue, cap.maxHealth, cap.attackRange, u.maxActions, u.actionsLeft), (15, 5, 90, 2, 9, 9));
      expect(UnitSpecs.of(UnitType.lightTank).vision, 3);
      expect(UnitSpecs.of(UnitType.lightTank).role, CombatRole.armour);
      expect(MasteryRules.lineOf(UnitType.lightTank), MasteryLine.armour);
    });

    test('drives three times as far as the tank, and farther than any other land unit (the armoured car of stage 11 has 5)', () {
      final tank = unit(UnitType.tank, 0, 0);
      expect(unit(UnitType.lightTank, 0, 0).maxActions, 3 * tank.maxActions);
      for (final t in UnitType.values) {
        if (t == UnitType.lightTank || UnitSpecs.of(t).domain != UnitDomain.land || t == UnitType.virtualTower) continue;
        expect(UnitSpecs.of(t).actions, lessThan(9), reason: t.name);
      }
    });

    test('walks 9 tiles in one round on open land and pays 9 actions; the tank reaches 3 tiles', () {
      final light = unit(UnitType.lightTank, 0, 0);
      final tank = unit(UnitType.tank, 0, 2);
      final s = land(units: [light, tank]);
      final reachLight = PathFinder.reachable(s, light, light.actionsLeft);
      expect(reachLight.keys, contains(pos(9, 0)));
      expect(reachLight.keys, isNot(contains(pos(10, 0))));
      final reachTank = PathFinder.reachable(s, tank, tank.actionsLeft);
      expect(reachTank.keys, contains(pos(3, 2)));
      expect(reachTank.keys, isNot(contains(pos(4, 2))));
      final moved = executeCommand(s, MoveUnit('player', light.id, pos(9, 0)));
      expect(moved.ok, isTrue);
      final after = moved.state.units.firstWhere((u) => u.id == light.id);
      expect((after.position, after.actionsLeft), (pos(9, 0), 0));
    });

    test('captures like the other combat units: it takes a building that nobody guards by ending its walk on it', () {
      expect(UnitSpecs.of(UnitType.lightTank).captures, isTrue);
      final library = Building.create(BuildingType.library, pos(8, 0), ownerID: 'ai_player');
      final light = unit(UnitType.lightTank, 0, 0);
      final s = land(buildings: [library], units: [light]);
      final r = executeCommand(s, MoveUnit('player', light.id, pos(8, 0)));
      expect(r.ok, isTrue, reason: r.error?.name);
      expect(r.state.buildings.firstWhere((b) => b.id == library.id).ownerID, 'player', reason: '8 tiles in one round: the raid of K-27');
      // The tank (3 actions) cannot get there in one round.
      final tank = unit(UnitType.tank, 0, 0);
      expect(executeCommand(land(buildings: [library], units: [tank]), MoveUnit('player', tank.id, pos(8, 0))).ok, isFalse);
    });

    test('does not take a city (K-27, Appendix C): range 2 makes it a ranged unit, so a breached city centre only holds on by a thread', () {
      final city = Building.create(BuildingType.cityCenter, pos(6, 0), ownerID: 'ai_player');
      final light = unit(UnitType.lightTank, 5, 0);
      final s = land(buildings: [city], units: [light]);
      // A city centre is never entered: it is attacked (breached, then taken by a melee unit or left at 1 health by anything else).
      expect(executeCommand(s, MoveUnit('player', light.id, pos(6, 0))).error, ActionError.occupied);
      final breached = city.copyWith(currentHealth: 1);
      final r = executeCommand(land(buildings: [breached], units: [light]), Attack('player', light.id, pos(6, 0)));
      expect(r.ok, isTrue, reason: r.error?.name);
      final left = r.state.buildings.firstWhere((b) => b.id == city.id);
      expect(left.ownerID, 'ai_player', reason: 'a unit with range 2 cannot take a city centre');
      expect(left.currentHealth, 1);
      // A soldier does take the same breached city.
      final soldier = unit(UnitType.soldierTroop, 5, 0);
      final taken = executeCommand(land(buildings: [breached], units: [soldier]), Attack('player', soldier.id, pos(6, 0)));
      expect(taken.state.buildings.firstWhere((b) => b.id == city.id).ownerID, 'player');
    });

    test('is weak when caught: the armour counters hit it hard, a tank hits it three times as hard as it hits the tank', () {
      final light = unit(UnitType.lightTank, 0, 0, owner: 'player');
      final s = land(units: [light]);
      for (final counter in [UnitType.tankDestroyer, UnitType.antiTankGun]) {
        final c = unit(counter, 1, 0, owner: 'ai_player');
        final hit = CombatSystem.attackDamage(s.copyWith(units: [light, c]), c, light);
        final plain = (UnitSpecs.of(counter).attack * (1 - 5 * 0.05)).round();
        expect(hit, greaterThan(plain), reason: '${counter.name}: x1.8 against armour');
      }
      final tank = unit(UnitType.tank, 1, 0, owner: 'ai_player');
      final both = s.copyWith(units: [light, tank]);
      final tankHits = CombatSystem.attackDamage(both, tank, light);
      final lightHits = CombatSystem.attackDamage(both, light, tank);
      expect((light.maxHealth / tankHits).ceil(), 5, reason: 'five strikes of a tank finish it (health 90, 18 a strike)');
      expect(tankHits, greaterThanOrEqualTo(lightHits * 3), reason: 'it hits the tank far less than the tank hits it (defence 5 against 12)');
    });
  });
}
