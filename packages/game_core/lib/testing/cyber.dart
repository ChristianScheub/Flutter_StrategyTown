// Small worlds and helpers of the tests (`ai_cyber_module_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

Position pos(int x, int y) => Position(x: x, y: y);

const me = 'ai_player';

const known = {'computers', 'networks', 'cyber_warfare'};

/// The player 'ai_player' (a city, a library, two universities, a data centre when [dataCentre], the technologies [mine]) and the rivals
/// 'foe' and 'other' (cities far away, a library each, the technologies in [theirs], two universities researching for each of them), every
/// player at war with every other unless [peace]; round [turn].
GameState world({
  Set<String> mine = known,
  Map<String, Set<String>> theirs = const {'foe': {'networks'}, 'other': {'networks'}},
  bool dataCentre = true,
  bool peace = false,
  int turn = 40,
  List<Unit> units = const [],
  int stock = 100000000,
  Map<String, bool> idle = const {},
}) {
  final ids = [me, ...theirs.keys];
  final others = [for (var i = 0; i < theirs.length; i++) theirs.keys.elementAt(i)];
  final unis = {
    for (var i = 0; i < others.length; i++)
      others[i]: [for (var k = 0; k < 2; k++) Building.create(BuildingType.university, pos(60 + i * 40 + k, 3), ownerID: others[i])],
  };
  var s = GameState.empty().copyWith(
    playerManager: PlayerManager(players: {
      for (final id in ids) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
    }),
    currentPlayerId: me,
    turn: turn,
    units: units,
    buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: me),
      Building.create(BuildingType.library, pos(-2, -2), ownerID: me),
      Building.create(BuildingType.university, pos(-3, -2), ownerID: me),
      Building.create(BuildingType.university, pos(-4, -2), ownerID: me),
      Building.create(BuildingType.farm, pos(-3, 5), ownerID: me),
      Building.create(BuildingType.lumberCamp, pos(-4, 5), ownerID: me),
      Building.create(BuildingType.mine, pos(-5, 5), ownerID: me),
      if (dataCentre) Building.create(BuildingType.dataCentre, pos(2, -2), ownerID: me),
      for (var i = 0; i < others.length; i++) ...[
        Building.create(BuildingType.cityCenter, pos(60 + i * 40, 0), ownerID: others[i]),
        Building.create(BuildingType.library, pos(60 + i * 40, 2), ownerID: others[i]),
        ...unis[others[i]]!,
      ],
    ],
    research: {
      me: PlayerResearch(completed: mine),
      for (final o in others)
        o: PlayerResearch(
          completed: theirs[o]!,
          active: idle[o] == true ? const {} : {for (final u in unis[o]!) u.id: ActiveResearch('artificial_intelligence', 100)},
        ),
    },
  );
  if (!peace) s = s.withEveryoneAtWar();
  for (final id in ids) {
    var res = ResourcesCollection.empty();
    for (final t in ResourceType.values) {
      res = res.add(t, stock);
    }
    s = s.updatePlayerResources(id, res);
  }
  return s;
}
