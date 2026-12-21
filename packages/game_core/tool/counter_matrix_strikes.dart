import 'package:game_core/game_core.dart';

import 'counter_matrix_rows.dart';

/// Rounds to reach the breach floor of a city centre or destroy a silo,
/// assuming a fresh equal-budget volley each round and no repairs.
List<Map<String, Object>> strikeRows(int budget) {
  const aim = Position(x: 0, y: 0);
  final city = CityCenter.create(aim, ownerID: 'defender');
  final silo = MissileSilo(id: 'target', position: aim, ownerID: 'defender');
  final rows = unitRows(
      only: {'v2Rocket', 'cruiseMissile', 'ballisticMissile', 'icbm', 'cannon'});
  return [
    for (final building in [city, silo])
      for (var batteries = 0;
          batteries <= StrikeRules.maxBatteries;
          batteries++)
        for (final row in rows)
          if (budget >= row.cost) _strike(building, batteries, row, budget),
  ];
}

Map<String, Object> _strike(
    Building target, int batteries, UnitRow row, int budget) {
  final state = GameState(
    map: TileMap.generated(seed: 1),
    units: const [],
    buildings: [
      target,
      for (var i = 1; i <= batteries; i++)
        CityBuilding.create(BuildingType.missileDefence, Position(x: i, y: 0),
            ownerID: target.ownerID),
    ],
    resources: ResourcesCollection.initial(),
    cameraPosition: target.position,
    turn: 1,
    playerManager: PlayerManager(),
  );
  final attacker = UnitFactory.createUnit(row.type, const Position(x: -1, y: 0),
      ownerID: 'attacker');
  final damage = CombatRules.damageToBuilding(state, attacker, target);
  final volley = (budget ~/ row.cost) * damage;
  final health = target.type == BuildingType.cityCenter
      ? target.currentHealth - 1
      : target.currentHealth;
  return {
    'target': target.type.name,
    'batteries': batteries,
    'unit': row.type.name,
    'targetHealth': health,
    'damagePerUnit': damage,
    'volley': volley,
    'rounds': (health + volley - 1) ~/ volley,
  };
}

String renderStrikeTable(List<Map<String, Object>> rows) => [
      '| Target | Batteries | Unit | Target HP | Damage per unit | Volley damage | Rounds |',
      '| --- | ---: | --- | ---: | ---: | ---: | ---: |',
      for (final row in rows) '| ${row.values.join(' | ')} |',
    ].join('\n');
