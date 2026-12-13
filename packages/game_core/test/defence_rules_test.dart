import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/combat/combat_system.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

GameState world({List<Building> buildings = const [], List<Unit> units = const []}) {
  var map = TileMap(seed: 1);
  for (var x = -6; x <= 6; x++) {
    for (var y = -6; y <= 6; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass, hasBuilding: buildings.any((b) => b.position == pos(x, y))));
    }
  }
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        units: units,
        buildings: [...buildings, Building.create(BuildingType.cityCenter, pos(-6, -6), ownerID: 'ai_player')],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
      );
  var res = s.getPlayerResources('player');
  for (final t in ResourceType.values) {
    res = res.add(t, 5000);
  }
  return s.updatePlayerResources('player', res);
}

Unit soldier(int x, int y, {String owner = 'player'}) => UnitFactory.createUnit(UnitType.soldierTroop, pos(x, y), ownerID: owner);

void main() {
  setUp(() => GameRng.seed(1));

  group('garrison', () {
    num hit(GameState s, Unit attacker, Unit defender) =>
        defender.currentHealth -
        CombatSystem.performAttack(s, attacker, defender).units.firstWhere((u) => u.id == defender.id).currentHealth;

    test('units in a tower, a barracks or on a wall take less; the tower most, the wall least (all level 2)', () {
      // A strong attacker, so the differences survive the rounding.
      final enemy = UnitFactory.createUnit(UnitType.knight, pos(1, 0), ownerID: 'ai_player');
      final open = soldier(0, 0);
      final plain = hit(world(units: [open, enemy]), enemy, open);
      num inside(BuildingType t) {
        final b = Building.create(t, pos(0, 0), ownerID: 'player').copyWith(level: 2);
        return hit(world(buildings: [b], units: [open, enemy]), enemy, open);
      }
      final tower = inside(BuildingType.defensiveTower), barracks = inside(BuildingType.barracks), wall = inside(BuildingType.wall);
      expect(tower, lessThan(barracks));
      expect(barracks, lessThan(wall));
      expect(wall, lessThan(plain));
    });

    test('only as many units as the building holds; never more than 80 % less', () {
      final tower = Building.create(BuildingType.defensiveTower, pos(0, 0), ownerID: 'player');
      final units = [for (var i = 0; i < 51; i++) soldier(0, 0)];
      final s = world(buildings: [tower], units: units);
      expect(GarrisonRules.bonus(s, units[0]), 3);
      expect(GarrisonRules.bonus(s, units[49]), 3);
      expect(GarrisonRules.bonus(s, units[50]), 0, reason: 'a tower holds fifty');
      final big = world(buildings: [tower.copyWith(level: 20)], units: [units[0]]);
      final enemy = soldier(1, 0, owner: 'ai_player');
      expect(CombatSystem.rawDamage(big, enemy, units[0]), greaterThanOrEqualTo((enemy.combatCapability!.attackValue * 0.2).round()));
    });
  });

  group('repair', () {
    test('towers and barracks can be repaired, a city centre not', () {
      final tower = Building.create(BuildingType.defensiveTower, pos(0, 0), ownerID: 'player');
      final hurt = tower.copyWith(currentHealth: tower.maxHealth ~/ 2);
      final city = Building.create(BuildingType.cityCenter, pos(2, 2), ownerID: 'player');
      final s = world(buildings: [hurt, city.copyWith(currentHealth: 10)]);
      expect(BuildRules.repair(s, 'player', hurt.id).ok, isTrue);
      expect(BuildRules.repair(s, 'player', city.id).error, ActionError.wrongUnitType);
    });

    test('self-repair: a tenth each round while the stores allow, and off when the building is taken', () {
      final tower = Building.create(BuildingType.defensiveTower, pos(0, 0), ownerID: 'player');
      final hurt = tower.copyWith(currentHealth: tower.maxHealth ~/ 2);
      var s = world(buildings: [hurt]);
      s = executeCommand(s, SetAutoRepair('player', hurt.id, true)).state;
      expect(s.autoRepair, {hurt.id});
      final step = BuildRules.repairStep(hurt).$1;
      s = s.nextTurn();
      expect(s.buildings.firstWhere((b) => b.id == hurt.id).currentHealth, hurt.currentHealth + step);
      // That was the round's repair: none more by hand.
      expect(BuildRules.repair(s, 'player', hurt.id).error, ActionError.repairedThisRound);
      s = s.nextTurn();
      expect(s.buildings.firstWhere((b) => b.id == hurt.id).currentHealth, hurt.currentHealth + 2 * step);
      final again = GameState.fromJson(s.toJson());
      expect(again.autoRepair, {hurt.id});
      final taken = CombatRules.captureBuilding(s, s.buildings.firstWhere((b) => b.id == hurt.id), 'ai_player');
      expect(taken.autoRepair, isEmpty);
    });
  });
}
