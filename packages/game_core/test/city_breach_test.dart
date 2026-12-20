import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:game_core/src/rules/tower_balance.dart';
import 'package:test/test.dart';

/// City centres fall by damage like towers (docs/city-fall.md, docs/tower-breach.md).
Position pos(int x, int y) => Position(x: x, y: y);

GameState land(List<Building> buildings, List<Unit> units) {
  var map = TileMap(seed: 1);
  for (var x = -12; x <= 12; x++) {
    for (var y = -12; y <= 12; y++) {
      final p = pos(x, y);
      map = map.withTile(Tile(position: p, type: TileType.grass, hasBuilding: buildings.any((b) => b.position == p)));
    }
  }
  return GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        buildings: buildings,
        units: units,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
        turn: 5,
      );
}

Building city({int level = 1, String owner = 'ai_player', int? health}) {
  var b = Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: owner);
  for (var l = 1; l < level; l++) {
    b = b.upgrade();
  }
  return health == null ? b : b.copyWith(currentHealth: health);
}

Unit unit(UnitType t, int x, int y, {String owner = 'player'}) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

Building cityOf(GameState s) => s.buildings.firstWhere((b) => b.type == BuildingType.cityCenter);

void main() {
  setUp(() => GameRng.seed(1));

  test('a city centre falls by damage and has health that grows 1.2 per level', () {
    expect(CombatRules.fallsByDamage(city()), isTrue);
    expect(city(level: 3).maxHealth, closeTo(200 * 1.44, 2));
  });

  test('breach is below 25 %: at exactly a quarter a melee attack only damages', () {
    final c = city(level: 4).copyWith(maxHealth: 400, currentHealth: 400);
    final quarter = 100;
    final soldier = unit(UnitType.soldierTroop, 1, 0);
    final dmg = CombatRules.damageToBuilding(land([c], [soldier]), soldier);
    final atQuarter = c.copyWith(currentHealth: quarter);
    expect(CombatRules.inBreach(atQuarter), isFalse);
    var s = land([atQuarter], [soldier]);
    var r = CombatRules.attack(s, 'player', soldier.id, pos(0, 0));
    expect(r.ok, isTrue);
    expect(cityOf(r.state).ownerID, 'ai_player');
    expect(cityOf(r.state).currentHealth, quarter - dmg > 0 ? quarter - dmg : 1);

    final below = c.copyWith(currentHealth: quarter - 1);
    expect(CombatRules.inBreach(below), isTrue);
    s = land([below], [soldier]);
    r = CombatRules.attack(s, 'player', soldier.id, pos(0, 0));
    expect(cityOf(r.state).ownerID, 'player');
    expect(cityOf(r.state).level, 2);
  });

  test('a city centre is never demolished: every unit leaves it at 1 health', () {
    for (final t in [UnitType.cannon, UnitType.soldierTroop, UnitType.archer, UnitType.ram]) {
      final u = unit(t, t == UnitType.cannon || t == UnitType.archer ? 3 : 1, 0);
      final s = land([city(health: 3)], [u]);
      // At 3 health the city is in breach: melee units take it, the rest bring it to 1.
      final r = CombatRules.attack(s, 'player', u.id, pos(0, 0));
      expect(r.ok, isTrue, reason: t.name);
      final c = r.state.buildings.where((b) => b.type == BuildingType.cityCenter);
      expect(c.length, 1, reason: t.name);
      if (CombatRules.isMeleeCapturer(u)) {
        expect(c.single.ownerID, 'player', reason: t.name);
      } else {
        expect(c.single.ownerID, 'ai_player', reason: t.name);
        expect(c.single.currentHealth, 1, reason: t.name);
      }
    }
  });

  test('ranged and siege units cannot take a city in breach, melee units can', () {
    final c = city(level: 6, health: 5);
    for (final t in [UnitType.archer, UnitType.cannon]) {
      final u = unit(t, 2, 0);
      final p = CombatRules.buildingAttackPreview(land([c], [u]), u, pos(0, 0))!;
      expect(p.captures, isFalse, reason: t.name);
      expect(p.demolishes, isFalse, reason: t.name);
    }
    final m = unit(UnitType.soldierTroop, 1, 0);
    final p = CombatRules.buildingAttackPreview(land([c], [m]), m, pos(0, 0))!;
    expect(p.captures, isTrue);
    expect(p.levelBefore, 6);
    expect(p.levelAfter, 3);
    expect(p.healthAfter, (p.maxHealthAfter / 2).round());
    // The preview is what the attack does.
    final r = CombatRules.attack(land([c], [m]), 'player', m.id, pos(0, 0));
    expect(cityOf(r.state).level, p.levelAfter);
    expect(cityOf(r.state).currentHealth, p.healthAfter);
    expect(cityOf(r.state).maxHealth, p.maxHealthAfter);
  });

  test('no capture by touching or entering the city tile', () {
    final s = land([city(health: 1)], [unit(UnitType.soldierTroop, 1, 0)]);
    final soldier = s.units.single;
    final r = MovementRules.moveUnit(s, 'player', soldier.id, pos(0, 0));
    expect(r.ok, isFalse);
    expect(cityOf(r.state).ownerID, 'ai_player');
    expect(MovementRules.validMoves(s, soldier), isNot(contains(pos(0, 0))));
  });

  test('units on the city tile are attacked first; the city has a garrison of 50 with +2 per level', () {
    final c = city(level: 5);
    expect(GarrisonRules.of(c), (10, 50));
    final defenders = [for (var i = 0; i < 60; i++) unit(UnitType.soldierTroop, 0, 0, owner: 'ai_player')];
    final s = land([c], [...defenders, unit(UnitType.soldierTroop, 1, 0)]);
    expect(GarrisonRules.bonus(s, defenders[49]), 10);
    expect(GarrisonRules.bonus(s, defenders[50]), 0);
    final attacker = s.units.last;
    expect(CombatRules.buildingAttackPreview(s, attacker, pos(0, 0)), isNull, reason: 'units stand there');
    final r = CombatRules.attack(s, 'player', attacker.id, pos(0, 0));
    expect(cityOf(r.state).currentHealth, c.currentHealth);
  });

  test('a captured city takes what lies inside its new core, leaves what lies outside with its owner and loots the stores', () {
    final c = city(level: 10, health: 2);
    final inside = Building.create(BuildingType.mine, pos(2, 0), ownerID: 'ai_player');
    final outside = Building.create(BuildingType.farm, pos(0, 6), ownerID: 'ai_player');
    final m = unit(UnitType.soldierTroop, 1, 0);
    var s = land([c, inside, outside], [m]);
    final before = s.getPlayerResources('ai_player').getAmount(ResourceType.wood);
    final r = CombatRules.attack(s, 'player', m.id, pos(0, 0));
    expect(cityOf(r.state).level, 5);
    expect(r.state.buildings.firstWhere((b) => b.id == outside.id).ownerID, 'ai_player', reason: 'nothing is demolished');
    expect(r.state.buildings.firstWhere((b) => b.id == inside.id).ownerID, 'player');
    expect(r.state.getPlayerResources('ai_player').getAmount(ResourceType.wood), 0);
    expect(r.state.getPlayerResources('player').getAmount(ResourceType.wood) >= before, isTrue);
    expect(r.state.events.captures.length, 1);
  });

  test('the way to a hostile city ends next to it (for the computer players), but it cannot be entered', () {
    final s = land([city()], [unit(UnitType.soldierTroop, 5, 0)]);
    final route = PathFinder.path(s, s.units.single, pos(0, 0))!;
    expect(route.last, pos(0, 0));
    expect(route[route.length - 2].manhattanDistance(pos(0, 0)), 1);
    expect(PathFinder.reachable(s, s.units.single, 20).containsKey(pos(0, 0)), isFalse);
  });

  test('the breach share is the tower rule', () {
    expect(TowerBalance.breachShare, 0.25);
  });
}
