import 'package:game_core/game_core.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// The ids of the technologies of [era] (implemented ones).
List<String> eraIds(int era) => [
      for (final t in TechTree.standard.technologies)
        if (t.era == era && t.implemented) t.id,
    ];

Set<String> upToEra(int era) => {for (var e = 1; e <= era; e++) ...eraIds(e)};

/// A small game for the era screens: 'h' is the person, 'a', 'b' and 'c' are
/// computer players. Everybody has a city and a library, the person also two
/// universities, and a lot of resources. [research] gives the finished
/// technologies per player (default: the first two eras).
GameState eraWorld({
  int turn = 7,
  Map<String, Set<String>> research = const {},
  bool fog = false,
  bool deep = true,
  List<TechTransfer> transfers = const [],
}) {
  final ids = ['h', 'a', 'b', 'c'];
  final rich = ResourcesCollection.initial()
      .add(ResourceType.wood, 5000000)
      .add(ResourceType.stone, 5000000)
      .add(ResourceType.iron, 5000000)
      .add(ResourceType.food, 5000000);
  var s = GameState.empty().copyWith(
    diplomacyDeep: deep,
    fogOfWar: fog,
    playerManager: PlayerManager(players: {
      'h': Player.human(id: 'h', name: 'You', resources: rich),
      'a': Player.ai(id: 'a', name: 'Rival 1', resources: rich),
      'b': Player.ai(id: 'b', name: 'Rival 2', resources: rich),
      'c': Player.ai(id: 'c', name: 'Rival 3', resources: rich),
    }),
    currentPlayerId: 'h',
    turn: turn,
    buildings: [
      for (var i = 0; i < ids.length; i++) ...[
        Building.create(BuildingType.cityCenter, pos(i * 100, 100), ownerID: ids[i]),
        Building.create(BuildingType.library, pos(i * 100 + 1, 100), ownerID: ids[i]),
      ],
      Building.create(BuildingType.university, pos(2, 100), ownerID: 'h'),
      Building.create(BuildingType.university, pos(3, 100), ownerID: 'h'),
    ],
    units: [
      for (var i = 0; i < ids.length; i++)
        for (var n = 0; n < 3; n++) UnitFactory.createUnit(UnitType.soldierTroop, pos(i * 100 + n, 90), ownerID: ids[i]),
    ],
    research: {
      for (final id in ids) id: PlayerResearch(completed: research[id] ?? upToEra(2)),
    },
  );
  if (transfers.isNotEmpty) s = s.copyWith(diplomacy: s.diplomacy.copyWith(techTransfers: transfers));
  return s;
}
