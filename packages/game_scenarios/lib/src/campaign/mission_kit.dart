import 'package:game_core/game_core.dart';

import 'age_kit.dart';

/// What every mission file says the same way.

/// The side the player leads.
const you = 'you';

/// A mission: a placed scenario with objectives. Its texts are in the app under `campaign:<id>`.
Scenario mission({
  required String id,
  required String title,
  required List<String> rows,
  required List<Side> sides,
  required Objectives objectives,
  List<War> wars = const [],
  List<Alliance> alliances = const [],
  List<(int, int)> ruins = const [],
  bool fogOfWar = false,
  int age = 1,
}) {
  // What the directed sides say for themselves belongs to the objectives.
  final briefs = {for (final side in sides) if (side.brief case final brief?) side.seat.id!: brief};
  assert(!briefs.keys.any(objectives.briefs.containsKey), '$id writes a brief twice');
  return Scenario(
    id: id,
    title: title,
    group: 'Campaign',
    objectives: briefs.isEmpty ? objectives : objectives.withBriefs({...objectives.briefs, ...briefs}),
    wars: wars,
    alliances: alliances,
    start: PlacedStart(mapId: id, rows: rows, sides: inAge(age, rows, sides), ruins: ruins, fogOfWar: fogOfWar),
  );
}

/// The player's side.
Side player(List<Piece> pieces, {Set<String> techs = const {}, Map<ResourceType, int>? stock}) =>
    Side(const Seat.human('You', id: you), pieces, techs: techs, stock: stock);

/// A side that follows a script; it never runs out of food ([food] must cover its army up to the round limit). One with
/// [techs] needs a library among its [pieces].
Side scripted(String id, String name, SeatRole role,
        [List<Piece> pieces = const [], Set<String> techs = const {}, int food = 99999]) =>
    Side(Seat.ai(name, id: id), pieces, role: role, techs: techs, stock: {ResourceType.food: food});

/// A side the computer player plays for the mission: it follows the orders of the mission, and where none applies its
/// brief (see `SideBrief`). It gets the dials of its [level] but no head start, and never negotiates. Without an
/// [economy] and a [stock] of its own it never runs out of food, like a scripted side.
Side directed(
  String id,
  String name,
  List<Piece> pieces, {
  String level = 'medium',
  String? style,
  int quietRounds = 8,
  int near = 5,
  Behaviour otherwise = const Free(),
  bool economy = false,
  Set<String> techs = const {},
  Map<ResourceType, int>? stock,
}) =>
    Side(Seat.ai(name, id: id, level: level, style: style), pieces,
        role: SeatRole.directed,
        brief: SideBrief(quietRounds: quietRounds, near: near, otherwise: otherwise, economy: economy),
        techs: techs,
        stock: stock ?? (economy ? null : const {ResourceType.food: 99999}));

/// A side played by the computer player, with its level and play style (names of `AiDifficulty` and `Doctrine`).
Side rival(String id, String name, String level, List<Piece> pieces,
        {String? style, Set<String> techs = const {}, Map<ResourceType, int>? stock}) =>
    Side(Seat.ai(name, id: id, level: level, style: style), pieces, techs: techs, stock: stock);

/// A body that holds its [post] and does not let itself be shot from afar: once the trigger [struck] has fired (give the
/// mission `Trigger(struck, GroupStruck({group}), [])`) it goes for the enemy while a unit of the player stands [near]
/// (left out: as far around its post as no gun shoots), and goes back to its post when none does.
///
/// On a `directed` side a group without an order goes free after the quiet start: with [fromStart] it holds its post
/// before [struck] too. A scripted side does that by its role, and would march to the post instead.
List<Order> sally(String side, String group, String struck, {required Area post, Area? near, bool fromStart = false}) => [
      Order(side, const Assault(), groups: {group}, when: AllOf([
        Fired(struck),
        Units(area: near ?? Area(post.left - _beyondGuns, post.top - _beyondGuns, post.right + _beyondGuns, post.bottom + _beyondGuns)),
      ])),
      Order(side, Hold(post), groups: {group}, when: fromStart ? null : Fired(struck)),
    ];

const _beyondGuns = 8;

/// War between the player and each of [sides] from the first round.
List<War> warWith(List<String> sides) => [for (final side in sides) War([you, side])];

/// Stock of the four resources.
Map<ResourceType, int> stock({int wood = 500, int stone = 200, int iron = 100, int food = 200}) =>
    {ResourceType.wood: wood, ResourceType.stone: stone, ResourceType.iron: iron, ResourceType.food: food};

Piece city(int x, int y, {int level = 1}) => Piece.building(BuildingType.cityCenter, x, y, level: level);
Piece farm(int x, int y) => Piece.building(BuildingType.farm, x, y);
Piece barracks(int x, int y) => Piece.building(BuildingType.barracks, x, y);
Piece tower(int x, int y) => Piece.building(BuildingType.defensiveTower, x, y);
Piece wall(int x, int y) => Piece.building(BuildingType.wall, x, y);
Piece fortress(int x, int y) => Piece.building(BuildingType.fortress, x, y);
Piece library(int x, int y) => Piece.building(BuildingType.library, x, y);
Piece house(int x, int y) => Piece.building(BuildingType.housing, x, y);
Piece unit(UnitType type, int x, int y, [String? tag]) => Piece.unit(type, x, y, tag: tag);

/// Chapter 2 is set before the middle ages: what comes later in the tree stays closed.
final Set<String> laterTechs = {for (final t in TechTree.standard.technologies) if (t.era > 2) t.id};

/// What every mission of chapter 2 closes. Training and building stay open: the player may buy their way through.
final Locks antiquity = Locks(techs: laterTechs);

/// What a Roman army of chapter 2 knows. A mission that adds to it takes something out: with nine technologies of
/// antiquity a side would start in the Middle Ages (`campaign_test.dart`).
const romanTechs = {'bronze_weapons', 'legions', 'horseback_riding', 'archery', 'tools', 'writing', 'mathematics'};

Piece legion(int x, int y, [String? tag]) => Piece.unit(UnitType.legionary, x, y, tag: tag);
Piece troop(int x, int y, [String? tag]) => Piece.unit(UnitType.soldierTroop, x, y, tag: tag);
Piece bowman(int x, int y, [String? tag]) => Piece.unit(UnitType.archer, x, y, tag: tag);
Piece harbour(int x, int y) => Piece.building(BuildingType.harbour, x, y);
