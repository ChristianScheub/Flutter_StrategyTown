import 'dart:io';
import 'sweep.dart';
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
  var placed = inAge(age, rows, sides);
  var goals = briefs.isEmpty ? objectives : objectives.withBriefs({...objectives.briefs, ...briefs});
  if (Platform.environment['GARRISON'] == '1' && sweepIds.contains(id)) (placed, goals) = sweep(placed, goals, wars);
  return Scenario(
    id: id,
    title: title,
    group: 'Campaign',
    objectives: goals,
    wars: wars,
    alliances: alliances,
    start: PlacedStart(mapId: id, rows: rows, sides: placed, ruins: ruins, fogOfWar: fogOfWar),
  );
}

/// The player's side.
Side player(List<Piece> pieces, {Set<String> techs = const {}, Map<ResourceType, int>? stock}) =>
    Side(const Seat.human('You', id: you), pieces, techs: techs, stock: stock);

/// A side the computer player plays for the mission: it follows the orders of the mission, and where none applies its
/// brief (see `SideBrief`). It gets the dials of its [level] but no head start, and never negotiates. Without an
/// [economy] and a [stock] of its own it never runs out of food.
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
/// It holds the post from the first round: without that it would go free after the quiet start.
List<Order> sally(String side, String group, String struck, {required Area post, Area? near}) => [
      Order(side, const Assault(), groups: {group}, when: AllOf([
        Fired(struck),
        Units(area: near ?? Area(post.left - _beyondGuns, post.top - _beyondGuns, post.right + _beyondGuns, post.bottom + _beyondGuns)),
      ])),
      Order(side, Hold(post), groups: {group}),
    ];

const _beyondGuns = 8;

/// Whoever guards something: the [groups] of [side] (all of it when null) stay on their [post], come out up to [leash]
/// tiles to an enemy who comes near or shoots at it, and go back. Draw the post round what is guarded, not only round
/// the guards. In the open give a [leash] one less than the longest range the player has (2 against archers), so that a guard
/// on its post answers; behind walls or on an island 1 does. A garrison that only strikes the next tile needs some
/// shooters of its time, or archers who step back after each shot wear it down for free. Give this instead of `Stand()`, which lets a fort be shot down beside them.
Order garrison(String side, Area post, {Set<String>? groups, int leash = 1}) =>
    Order(side, Hold(post, leash: leash, meets: true), groups: groups);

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
