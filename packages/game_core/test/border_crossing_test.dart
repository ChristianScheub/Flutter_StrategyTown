import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

/// The crossing rules of the borders (concept ConceptBorder.md 6.2, D-23): the land of a player at peace or in a pact is closed
/// to every unit, war, an alliance and unclaimed land are open, a unit left on closed land is moved out.
Position pos(int x, int y) => Position(x: x, y: y);

const me = 'player';
const rival = 'ai_player';
const third = 'ai_player_2';

/// Grass from x -20 to 20 (and y -8 to 8), a river of water at [water]. The rival's city stands at (10, 0) (its land reaches 5
/// tiles: x 5 to 15); [mine] is my city at (-10, 0).
GameState world({
  List<Unit> units = const [],
  List<Building> extra = const [],
  Set<Position> water = const {},
  DiplomaticStatus status = DiplomaticStatus.peace,
  bool mine = true,
  int turn = 20,
}) {
  var map = TileMap(seed: 1);
  map = map.withTiles([
    for (var x = -20; x <= 20; x++)
      for (var y = -8; y <= 8; y++) Tile(position: pos(x, y), type: water.contains(pos(x, y)) ? TileType.water : TileType.grass),
  ]);
  var s = GameState.empty().copyWith(
    map: map,
    units: units,
    buildings: [
      if (mine) Building.create(BuildingType.cityCenter, pos(-10, 0), ownerID: me),
      Building.create(BuildingType.cityCenter, pos(10, 0), ownerID: rival),
      ...extra,
    ],
    playerManager: PlayerManager(players: {
      ...PlayerManager.withDefaultPlayersAndAI().players,
      third: Player.ai(id: third, name: 'Third', resources: ResourcesCollection.initial()),
    }),
    currentPlayerId: me,
    turn: turn,
  );
  s = s.copyWith(diplomacy: s.diplomacy.withRelation(me, rival, Relation(status, since: 1)));
  return s;
}

Unit unit(UnitType t, int x, int y, {String owner = me}) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

void main() {
  setUp(() => GameRng.seed(1));

  group('whose land is closed', () {
    test('the land of a player at peace or in a pact; war, an alliance and unclaimed land are open', () {
      expect(TerritoryRules.closedOwners(world(), me), {rival});
      expect(TerritoryRules.closedOwners(world(status: DiplomaticStatus.pact), me), {rival});
      expect(TerritoryRules.closedOwners(world(status: DiplomaticStatus.war), me), isEmpty);
      expect(TerritoryRules.closedOwners(world(status: DiplomaticStatus.alliance), me), isEmpty);
      expect(TerritoryRules.closedOwners(world(), rival), {me}, reason: 'it goes both ways');
    });

    test('a player without buildings owns no land, so nobody is kept out of it', () {
      expect(TerritoryRules.closedOwners(world(), me), isNot(contains(third)));
      expect(TerritoryRules.closedOwners(world(), third), {me, rival});
    });
  });

  group('the path finder', () {
    test('a walker at peace does not enter the land of the rival, at war it does', () {
      final walker = unit(UnitType.soldierTroop, 0, 0);
      final open = world(units: [walker], status: DiplomaticStatus.war);
      expect(PathFinder.path(open, walker, pos(8, 0)), isNotNull);
      final peace = world(units: [walker]);
      expect(PathFinder.path(peace, walker, pos(8, 0)), isNull, reason: '(8,0) is land of the rival');
      expect(PathFinder.path(peace, walker, pos(3, 0)), isNotNull, reason: 'land nobody holds is free');
      expect(PathFinder.reachable(peace, walker, 20).keys.every((p) => Territory.of(peace).ownerAt(p) != rival), isTrue);
    });

    test('a pact closes it as peace does; an alliance opens it', () {
      final walker = unit(UnitType.soldierTroop, 0, 0);
      expect(PathFinder.path(world(units: [walker], status: DiplomaticStatus.pact), walker, pos(8, 0)), isNull);
      expect(PathFinder.path(world(units: [walker], status: DiplomaticStatus.alliance), walker, pos(8, 0)), isNotNull);
    });

    test('all helicopters respect closed borders and may enter at war', () {
      for (final type in [UnitType.attackHelicopter, UnitType.aswHelicopter, UnitType.transportHelicopter]) {
        final helicopter = unit(type, 0, 1);
        final peace = world(units: [helicopter]);
        expect(PathFinder.path(peace, helicopter, pos(3, 1)), isNotNull);
        expect(PathFinder.path(peace, helicopter, pos(8, 1)), isNull);
        final war = world(units: [helicopter], status: DiplomaticStatus.war);
        expect(PathFinder.path(war, helicopter, pos(8, 1)), isNotNull);
      }
    });

    test('every kind of unit: settlers, aircraft and boats are kept out as troops are', () {
      final settler = unit(UnitType.settler, 0, 0);
      final plane = unit(UnitType.fighter, 0, 1);
      final s = world(units: [settler, plane]);
      expect(PathFinder.path(s, settler, pos(8, 0)), isNull);
      expect(PathFinder.path(s, plane, pos(8, 1)), isNull);
      expect(PathFinder.path(s, plane, pos(3, 1)), isNotNull);
      final water = {for (var x = -20; x <= 20; x++) for (var y = 3; y <= 4; y++) pos(x, y)};
      final boat = unit(UnitType.galleon, 0, 3);
      final sea = world(units: [boat], water: water);
      expect(PathFinder.path(sea, boat, pos(3, 3)), isNotNull);
      expect(PathFinder.path(sea, boat, pos(8, 3)), isNull, reason: 'the water near the city of the rival is its land');
    });

    test('the route goes round the land of the rival when it can, and a war declared on the way opens it again', () {
      final walker = unit(UnitType.soldierTroop, 4, 0);
      final s = world(units: [walker]);
      final round = PathFinder.path(s, walker, pos(4, 8));
      expect(round, isNotNull);
      expect(round!.every((p) => Territory.of(s).ownerAt(p) != rival), isTrue);
      expect(PathFinder.path(s, walker, pos(14, 0)), isNull, reason: 'the far side is land of the rival too');
      final war = DiplomacyRules.declareWar(s, me, rival).state;
      expect(PathFinder.path(war, war.units.single, pos(8, 0)), isNotNull);
    });

    test('the routes remembered during a turn do not survive a declaration of war', () {
      final walker = unit(UnitType.soldierTroop, 0, 0);
      var s = world(units: [walker]);
      PathFinder.clearMemo();
      PathFinder.memoize = true;
      addTearDown(() {
        PathFinder.memoize = false;
        PathFinder.clearMemo();
      });
      expect(PathFinder.path(s, walker, pos(8, 0)), isNull);
      s = executeCommand(s, const DeclareWar(me, rival)).state;
      expect(PathFinder.path(s, s.units.single, pos(8, 0)), isNotNull);
    });
  });

  group('MoveUnit', () {
    test('answers borderClosed when only the border is in the way, noPath when nothing would help', () {
      final walker = unit(UnitType.soldierTroop, 4, 0);
      final s = world(units: [walker]);
      expect(MovementRules.moveUnit(s, me, walker.id, pos(6, 0)).error, ActionError.borderClosed);
      // Behind a river at war too: no way, whatever the diplomacy says.
      final river = {for (var y = -8; y <= 8; y++) pos(2, y)};
      final cut = world(units: [unit(UnitType.soldierTroop, 1, 0)], water: river);
      expect(MovementRules.moveUnit(cut, me, cut.units.single.id, pos(3, 0)).error, ActionError.noPath);
    });

    test('the same move works after a declaration of war', () {
      final walker = unit(UnitType.soldierTroop, 4, 0);
      var s = world(units: [walker]);
      s = executeCommand(s, const DeclareWar(me, rival)).state;
      expect(executeCommand(s, MoveUnit(me, walker.id, pos(6, 0))).ok, isTrue);
    });
  });

  group('ownersToCross', () {
    test('names the player at peace whose land the way leads over; nobody when the way is free', () {
      final walker = unit(UnitType.soldierTroop, 4, 0);
      final s = world(units: [walker]);
      expect(BorderCrossing.ownersToCross(s, walker, pos(6, 0)), {rival});
      expect(BorderCrossing.ownersToCross(s, walker, pos(2, 0)), isEmpty);
    });

    test('a trip over many turns: the search is as big as the caller says (the app sends units a few hundred tiles)', () {
      // A strip of grass 9000 tiles long, the rival's city at its far end: the default search of a move gives up on the way, a
      // search sized for a trip finds that only the rival's land stands in the way.
      var map = TileMap(seed: 1);
      map = map.withTiles([
        for (var x = -20; x <= 9000; x++)
          for (var y = -2; y <= 2; y++) Tile(position: pos(x, y), type: TileType.grass),
      ]);
      final walker = unit(UnitType.soldierTroop, -15, 0);
      var s = GameState.empty().copyWith(
        map: map,
        units: [walker],
        buildings: [Building.create(BuildingType.cityCenter, pos(8990, 0), ownerID: rival)],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: me,
        turn: 20,
      );
      s = s.copyWith(diplomacy: s.diplomacy.withRelation(me, rival, Relation(DiplomaticStatus.peace, since: 1)));
      expect(BorderCrossing.ownersToCross(s, walker, pos(8990, 0)), isEmpty, reason: 'the default search is for a move of this round');
      expect(BorderCrossing.ownersToCross(s, walker, pos(8990, 0), maxNodes: 200000), {rival});
    });

    test('nobody for a pact (no war can be declared), nobody for the peace lock after a treaty', () {
      final walker = unit(UnitType.soldierTroop, 4, 0);
      expect(BorderCrossing.ownersToCross(world(units: [walker], status: DiplomaticStatus.pact), walker, pos(6, 0)), isEmpty);
      var locked = world(units: [walker]);
      locked = locked.copyWith(diplomacy: locked.diplomacy.withRelation(me, rival, Relation(DiplomaticStatus.peace, since: 18, lockUntil: 28)));
      expect(BorderCrossing.ownersToCross(locked, walker, pos(6, 0)), isEmpty);
      expect(MovementRules.moveUnit(locked, me, walker.id, pos(6, 0)).error, ActionError.borderClosed, reason: 'the border is the reason all the same');
    });

    test('now: only when the move works this round at war, and not by the way of a pact partner', () {
      final walker = unit(UnitType.soldierTroop, 4, 0);
      final s = world(units: [walker]);
      expect(BorderCrossing.ownersToCrossNow(s, walker, pos(6, 0)), {rival});
      // Too far for this round even at war: the question would start a war for nothing.
      expect(BorderCrossing.ownersToCross(s, walker, pos(14, 0)), {rival});
      expect(BorderCrossing.ownersToCrossNow(s, walker, pos(14, 0)), isEmpty);
    });

    test('now: the short way over the land of a pact partner does not make a war worth declaring', () {
      // The third (a pact with me) holds x -7 to 3 around its city at (-2,0), the rival x 5 to 15. From (-9,0) to (6,0) the straight
      // way (15 steps) crosses the land of both, the way around the land of the third is 27 steps.
      final c3 = Building.create(BuildingType.cityCenter, pos(-2, 0), ownerID: third);
      var s = world(units: [unit(UnitType.soldierTroop, -9, 0)], extra: [c3], mine: false);
      s = s.copyWith(diplomacy: s.diplomacy.withRelation(me, third, const Relation(DiplomaticStatus.pact, since: 15)));
      final walker = s.units.single.copyWith(actionsLeft: 20);
      s = s.copyWith(units: [walker]);
      expect(BorderCrossing.closesTheWay(s, walker, pos(6, 0)), isTrue, reason: 'at war with both it would be 15 steps');
      expect(BorderCrossing.ownersToCross(s, walker, pos(6, 0)), {rival}, reason: 'the pact stays closed: the long way is the way');
      expect(BorderCrossing.ownersToCrossNow(s, walker, pos(6, 0)), isEmpty, reason: '27 steps are more than the 20 of this round');
      final fit = s.copyWith(units: [walker.copyWith(actionsLeft: 30)]);
      expect(BorderCrossing.ownersToCrossNow(fit, fit.units.single, pos(6, 0)), {rival});
    });

    test('a route over the land of two players needs a war with each', () {
      // The third city at (-2, 0) holds x -7 to 3, the rival's x 5 to 15: a walker at (-9, 0) that wants to go to (8, 0) crosses both.
      final c3 = Building.create(BuildingType.cityCenter, pos(-2, 0), ownerID: third);
      final s = world(units: [unit(UnitType.soldierTroop, -9, 0)], extra: [c3], mine: false);
      expect(s.diplomacy.status(me, third), DiplomaticStatus.peace);
      final walker = s.units.single;
      // Too far for one round, but the route is searched without the limit of the round.
      expect(BorderCrossing.ownersToCross(s, walker, pos(8, 0)), {third, rival});
      expect(BorderCrossing.ownersToCross(s, walker, pos(-5, 0)), {third});
    });
  });

  group('landing and launching', () {
    test('a passenger lands on free land, not on land that is closed to its owner', () {
      final s = world(units: [unit(UnitType.soldierTroop, 4, 0)]);
      expect(NavalRules.canLandOn(s, me, pos(3, 3)), isTrue);
      expect(NavalRules.canLandOn(s, me, pos(8, 3)), isFalse);
      final war = world(status: DiplomaticStatus.war);
      expect(NavalRules.canLandOn(war, me, pos(8, 3)), isTrue);
      final lands = NavalRules.landing(s, me);
      expect(lands(pos(3, 3)), isTrue);
      expect(lands(pos(8, 3)), isFalse);
    });

    test('a boat is launched on water of its own, never into the water of a player at peace', () {
      final water = {for (var x = 3; x <= 7; x++) for (var y = -2; y <= 2; y++) pos(x, y)};
      final harbour = Building.create(BuildingType.harbour, pos(2, 0), ownerID: me);
      final s = world(extra: [harbour], water: water);
      final spawn = NavalRules.spawnTile(s, harbour.position, me)!;
      expect(Territory.of(s).ownerAt(spawn), isNot(rival));
      // Only water that the rival's city holds: no tile.
      final held = {for (var x = 6; x <= 7; x++) for (var y = -1; y <= 1; y++) pos(x, y)};
      final h2 = Building.create(BuildingType.harbour, pos(5, 0), ownerID: me);
      final closed = world(extra: [h2], water: held);
      expect(NavalRules.spawnTile(closed, h2.position, me), isNull);
    });
  });

  group('expulsion', () {
    test('a unit on land of a player it is at peace with is moved to the nearest tile it may stand on', () {
      final walker = unit(UnitType.soldierTroop, 8, 0);
      final s = world(units: [walker]);
      final (next, report) = TerritoryExpulsion.settle(s);
      expect(report, hasLength(1));
      final moved = next.units.single;
      expect(moved.position, isNot(walker.position));
      expect(TerritoryRules.isClosedAt(next, me, moved.position), isFalse);
      expect(report.single.landOwner, rival);
      expect(report.single.to, moved.position);
      expect(next.events.expulsions, report);
      // The nearest tiles outside the rival's land are four steps away; the ring search takes the one in the top row first.
      expect(moved.position, pos(8, -4));
      expect(moved.position.manhattanDistance(walker.position), 4);
    });

    test('nobody is moved at war, in an alliance or on land of their own; the state is the very same', () {
      for (final status in [DiplomaticStatus.war, DiplomaticStatus.alliance]) {
        final s = world(units: [unit(UnitType.soldierTroop, 8, 0)], status: status);
        expect(identical(TerritoryExpulsion.settle(s).$1, s), isTrue, reason: status.name);
      }
      final home = world(units: [unit(UnitType.soldierTroop, -9, 0)]);
      expect(identical(TerritoryExpulsion.settle(home).$1, home), isTrue);
    });

    test('a unit on a tile of its own in the land of the rival stays (an enclave)', () {
      final farm = Building.create(BuildingType.farm, pos(9, 3), ownerID: me);
      final s = world(units: [unit(UnitType.farmer, 9, 3)], extra: [farm]);
      expect(Territory.of(s).ownerAt(pos(9, 3)), me);
      expect(identical(TerritoryExpulsion.settle(s).$1, s), isTrue);
    });

    test('passengers go with their boat, a boat goes to water', () {
      final water = {for (var x = 3; x <= 9; x++) for (var y = -2; y <= 2; y++) pos(x, y)};
      final boat = unit(UnitType.galleon, 7, 0);
      final rider = unit(UnitType.soldierTroop, 7, 0);
      var s = world(units: [boat, rider], water: water);
      s = s.copyWith(cargo: {boat.id: [rider.id]});
      final (next, report) = TerritoryExpulsion.settle(s);
      expect(report.map((e) => e.unitId), [boat.id], reason: 'the passenger is not expelled by itself');
      final b = next.units.firstWhere((u) => u.id == boat.id), r = next.units.firstWhere((u) => u.id == rider.id);
      expect(next.map.getTile(b.position).type, TileType.water);
      expect(r.position, b.position);
    });

    test('a unit that has nowhere to go stays and is recorded', () {
      // The rival's city is the only land: a unit on an island of 3 tiles in its land.
      var map = TileMap(seed: 1).withTiles([
        for (var x = -40; x <= 50; x++)
          for (var y = -40; y <= 40; y++) Tile(position: pos(x, y), type: TileType.water),
      ]).withTile(Tile(position: pos(8, 0), type: TileType.grass));
      var s = world(units: [unit(UnitType.soldierTroop, 8, 0)], mine: false).copyWith(map: map);
      final (next, report) = TerritoryExpulsion.settle(s);
      expect(report.single.to, isNull);
      expect(next.units.single.position, pos(8, 0));
    });

    test('a peace treaty that ends a war moves the armies out (executeCommand), once a round the same for what is left', () {
      final walker = unit(UnitType.soldierTroop, 8, 0);
      var s = world(units: [walker], status: DiplomaticStatus.war);
      s = s.copyWith(diplomacy: s.diplomacy.copyWith(proposals: [Proposal(rival, me, ProposalKind.peace, 19)]));
      final signed = executeCommand(s, const Respond(me, rival, true));
      expect(signed.ok, isTrue, reason: '${signed.error}');
      expect(signed.state.diplomacy.status(me, rival), DiplomaticStatus.peace);
      expect(TerritoryRules.isClosedAt(signed.state, me, signed.state.units.single.position), isFalse);
      expect(signed.state.events.expulsions, hasLength(1));
    });

    test('a city founded around a unit moves it out; the end of a round settles what is left', () {
      final stranger = unit(UnitType.soldierTroop, 14, 0, owner: me);
      final s = world(units: [stranger], status: DiplomaticStatus.war);
      // At war the soldier stands in the land of the rival; peace comes by a state change that no command made.
      final peace = s.copyWith(diplomacy: s.diplomacy.withRelation(me, rival, const Relation(DiplomaticStatus.peace)));
      final next = peace.nextTurn();
      expect(TerritoryRules.isClosedAt(next, me, next.units.single.position), isFalse);
      expect(next.events.expulsions, hasLength(1));
    });
  });

  group('what the review of the first version found', () {
    test('while routes are remembered, the what-if searches neither give a wrong answer nor spoil the real ones', () {
      final walker = unit(UnitType.soldierTroop, 4, 0);
      final s = world(units: [walker]);
      PathFinder.clearMemo();
      PathFinder.memoize = true;
      addTearDown(() {
        PathFinder.memoize = false;
        PathFinder.clearMemo();
      });
      expect(BorderCrossing.ownersToCross(s, walker, pos(6, 0)), {rival}, reason: 'asked first, in a game that remembers routes');
      expect(PathFinder.path(s, walker, pos(6, 0)), isNull, reason: 'the real world stays closed');
      expect(BorderCrossing.closesTheWay(s, walker, pos(6, 0)), isTrue);
      expect(PathFinder.path(s, walker, pos(6, 0)), isNull);
      expect(PathFinder.path(s, walker, pos(2, 0)), isNotNull);
    });

    test('the what-if search leaves the context of the real game as it was', () {
      final walker = unit(UnitType.soldierTroop, 4, 0);
      final s = world(units: [walker]);
      PathFinder.reachable(s, walker, 4);
      BorderCrossing.closesTheWay(s, walker, pos(6, 0));
      expect(PathFinder.reachable(s, walker, 4).keys.every((p) => Territory.of(s).ownerAt(p) != rival), isTrue);
    });

    test('the record of expulsions survives a save', () {
      final s = world(units: [unit(UnitType.soldierTroop, 8, 0)]);
      final next = TerritoryExpulsion.settle(s).$1;
      expect(next.events.expulsions, hasLength(1));
      final back = GameState.fromJson(jsonDecode(jsonEncode(next.toJson())) as Map<String, dynamic>);
      expect(back.events.expulsions, next.events.expulsions);
    });

    test('a unit that cannot be moved is told of once, however often the borders are settled', () {
      var map = TileMap(seed: 1).withTiles([
        for (var x = -40; x <= 50; x++)
          for (var y = -40; y <= 40; y++) Tile(position: pos(x, y), type: TileType.water),
      ]).withTile(Tile(position: pos(8, 0), type: TileType.grass));
      var s = world(units: [unit(UnitType.soldierTroop, 8, 0)], mine: false).copyWith(map: map);
      for (var i = 0; i < 3; i++) {
        s = TerritoryExpulsion.settle(s).$1;
      }
      expect(s.events.expulsions, hasLength(1));
      expect(identical(TerritoryExpulsion.settle(s).$1, s), isTrue, reason: 'nothing new, nothing changed');
    });

    test('a city founded next to a unit of another player moves it out at once (executeCommand)', () {
      final settler = unit(UnitType.settler, -8, 0);
      final intruder = unit(UnitType.soldierTroop, -4, 0, owner: rival);
      final s = world(units: [settler, intruder], mine: false);
      expect(TerritoryRules.isClosedAt(s, rival, pos(-4, 0)), isFalse, reason: 'free land before the city');
      final founded = executeCommand(s, FoundCity(me, settler.id));
      expect(founded.ok, isTrue, reason: '${founded.error}');
      final moved = founded.state.units.firstWhere((u) => u.id == intruder.id);
      expect(TerritoryRules.isClosedAt(founded.state, rival, moved.position), isFalse);
      expect(moved.position, pos(-4, -2), reason: 'two steps, the first free tile of the ring');
      expect(founded.state.events.expulsions.single.landOwner, me);
    });

    test('units of two players stranded on one tile do not end on one tile; a tile with a building of another player is not one', () {
      final mine = unit(UnitType.soldierTroop, 8, 0), theirs = unit(UnitType.soldierTroop, 8, 0, owner: third);
      final wall = Building.create(BuildingType.wall, pos(7, -3), ownerID: rival);
      final s = world(units: [mine, theirs], extra: [wall]);
      final next = TerritoryExpulsion.settle(s).$1;
      final at = [for (final u in next.units) u.position];
      expect(at.toSet(), hasLength(2));
      expect(at, isNot(contains(pos(7, -3))), reason: 'a wall of another player stands there');
      expect(next.units.every((u) => !TerritoryRules.isClosedAt(next, u.ownerID, u.position)), isTrue);
    });

    test('an aircraft is moved only to a tile within the fuel range of an airfield of its own', () {
      final plane = unit(UnitType.fighter, 8, 0);
      expect(TerritoryExpulsion.settle(world(units: [plane])).$2.single.to, isNull, reason: 'no airfield: it stays');
      final field = Building.create(BuildingType.airfield, pos(-9, 0), ownerID: me);
      final next = TerritoryExpulsion.settle(world(units: [plane], extra: [field]));
      expect(next.$2.single.to, isNotNull);
      expect((AirRules.fuelSlack(next.$1, next.$1.units.single) ?? -1) >= 0, isTrue);
    });

    test('a passenger cannot land on closed land (borderClosed), and a boat cannot be launched into closed water', () {
      final water = {for (var x = 3; x <= 9; x++) for (var y = -2; y <= 2; y++) pos(x, y)};
      final boat = unit(UnitType.galleon, 4, 2), rider = unit(UnitType.soldierTroop, 4, 2);
      var s = world(units: [boat, rider], water: water);
      s = s.copyWith(cargo: {boat.id: [rider.id]});
      expect(NavalRules.disembark(s, me, rider.id, pos(4, 3)).ok, isTrue, reason: 'land nobody holds');
      final onShore = s.copyWith(units: [boat.copyWith(position: pos(9, 2)), rider.copyWith(position: pos(9, 2))]);
      expect(NavalRules.disembark(onShore, me, rider.id, pos(9, 3)).error, ActionError.borderClosed, reason: 'land of the rival');
      // A harbour whose water the rival holds is no place to build boats.
      final held = {for (var x = 6; x <= 7; x++) for (var y = -1; y <= 1; y++) pos(x, y)};
      final h = Building.create(BuildingType.harbour, pos(5, 0), ownerID: me);
      final closed = world(extra: [h], water: held);
      expect(NavalRules.seaIsClosed(closed, h.position, me), isTrue);
      expect(NavalRules.seaIsClosed(world(extra: [h], water: {pos(3, 0), pos(2, 0)}), h.position, me), isFalse);
      expect(NavalRules.seaIsClosed(world(extra: [h]), h.position, me), isFalse, reason: 'no water at all is no closed water');
    });

    test('who is closed to whom: war and an alliance open, peace and a pact close; the same classes are the same borders', () {
      final peace = world().diplomacy, pact = world(status: DiplomaticStatus.pact).diplomacy;
      final war = world(status: DiplomaticStatus.war).diplomacy, ally = world(status: DiplomaticStatus.alliance).diplomacy;
      expect(TerritoryRules.sameBorders(peace, pact), isTrue);
      expect(TerritoryRules.sameBorders(war, ally), isTrue);
      expect(TerritoryRules.sameBorders(peace, war), isFalse);
      expect(TerritoryRules.sameBorders(pact, ally), isFalse);
      expect(TerritoryRules.sameBorders(peace, peace), isTrue);
    });

    test('a command that changes nothing of the borders (a unit trained) does not search for stranded units', () {
      final s = world(units: [unit(UnitType.soldierTroop, 8, 0)]);
      // The unit stands on closed land from the start of this state (nobody settled it): a command that is not about the
      // borders leaves it alone, the next one that is (or the end of the round) moves it.
      final city = s.buildings.firstWhere((b) => b.ownerID == me);
      final trained = executeCommand(s, SetAutoRepair(me, city.id, true));
      expect(trained.ok, isTrue);
      expect(trained.state.units.single.position, pos(8, 0));
    });
  });

  test('the same crowd is moved to the same tiles, one after the other', () {
    final units = [for (var i = 0; i < 6; i++) unit(UnitType.soldierTroop, 7 + i % 3, i - 3)];
    final a = TerritoryExpulsion.settle(world(units: units)).$1;
    final b = TerritoryExpulsion.settle(world(units: units)).$1;
    expect([for (final u in a.units) u.position], [for (final u in b.units) u.position]);
    expect(a.units.every((u) => !TerritoryRules.isClosedAt(a, me, u.position)), isTrue);
  });
}
