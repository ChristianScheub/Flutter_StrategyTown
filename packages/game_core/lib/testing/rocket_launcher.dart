// Small worlds and helpers of the tests (`rocket_launcher_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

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
