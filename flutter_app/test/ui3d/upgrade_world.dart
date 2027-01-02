import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

/// An army beside a barracks with old units of two kinds: three archers that can all become musketeers, and five riders of
/// whom the food pays for two. A farmer stands idle.
GameState upgradeWorld() {
  List<Unit> squad(UnitType type, int n, int x, int y) => [for (var i = 0; i < n; i++) unitAt(type, x, y, id: '${type.name}$i')];
  const city = Position(x: 4, y: 4);
  final food = 2 * UnitUpgradeRules.price(UnitType.rider, UnitType.dragoon)[ResourceType.food]!;
  return world(testMap(), [
    ...squad(UnitType.archer, 3, 5, 5),
    ...squad(UnitType.rider, 5, 6, 5),
    ...squad(UnitType.farmer, 1, 4, 5),
  ], buildings: [
    Building.create(BuildingType.cityCenter, city, ownerID: 'player'),
    Barracks(id: 'base', position: const Position(x: 5, y: 5), ownerID: 'player'),
  ]).copyWith(research: {
    'player': const PlayerResearch(completed: {'gunpowder', 'cavalry_tactics'}),
  }).updatePlayerResources('player', ResourcesCollection.empty().add(ResourceType.food, food).add(ResourceType.iron, 1000).add(ResourceType.wood, 1000));
}

/// The rows with the most to say: machine-gun teams that lose range and attack, legionaries that lose defence and health.
GameState lossesWorld() => world(testMap(), [
      for (var i = 0; i < 12; i++) unitAt(UnitType.machineGunTeam, 5, 5, id: 'gun$i'),
      for (var i = 0; i < 12; i++) unitAt(UnitType.legionary, 6, 5, id: 'legion$i'),
    ], buildings: [
      Building.create(BuildingType.cityCenter, const Position(x: 4, y: 4), ownerID: 'player'),
      Barracks(id: 'base', position: const Position(x: 5, y: 5), ownerID: 'player'),
    ]).copyWith(research: {
      'player': PlayerResearch(completed: {for (final t in TechTree.standard.technologies) if (t.era <= 5) t.id}),
    }).updatePlayerResources('player', ResourcesCollection.empty().addMultiple({for (final r in ResourceType.values) r: 10000}));
