import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_service.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_city_frontend/services/auto_harvest/worker_autopilot.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/settler_runner.dart';
import 'package:flutter_city_frontend/services/rally/rally_runner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';
import 'package:game_ai/internals.dart';

const me = 'player';
const cityAt = Position(x: 10, y: 10);
const barracksAt = Position(x: 12, y: 10);
const goal = Position(x: 16, y: 10);

/// The order runner, the rally points and the settler autopilot wired as the providers wire them.
class Rig {
  GameState state;
  late final AutoHarvestRunner harvest;
  late final RallyRunner rally;
  late final SettlerRunner settlers;
  final notices = <AutoNotice>[];
  final departures = <RallyDeparture>[];
  bool computer = false;
  bool ownSettlers = false;

  Rig(this.state) {
    harvest = AutoHarvestRunner(read: () => state, dispatch: _go, schedule: (f) => f())..onNotices = notices.addAll;
    rally = RallyRunner(
      read: () => state,
      send: harvest.sendToRally,
      turnsOf: harvest.travelTurns,
      trainedIn: () => switch (applying) { final TrainUnit c => c.buildingId, _ => null },
      computerPlays: () => computer,
      ownAutopilot: (u) => u.type == UnitType.settler && ownSettlers || harvest.autopilot.modeOf(u.type) != WorkerMode.off,
      schedule: (f) => f(),
    )
      ..onDeparture = departures.add
      ..onNotices = notices.addAll;
    settlers = SettlerRunner(
      read: () => state,
      dispatch: _go,
      hasOrder: (id) => harvest.orderOf(id) != null && !harvest.onRally(id),
      destinationOf: (id) => harvest.orderOf(id)?.destination,
      onRally: harvest.onRally,
      endRally: harvest.endRally,
    )..paused = true;
  }

  GameCommand? applying;

  ActionResult _go(GameCommand c) {
    final before = state;
    final r = executeCommand(state, c);
    if (r.ok) {
      state = r.state;
      applying = c;
      _observe(before);
      applying = null;
    }
    return r;
  }

  // In the order the screen calls them.
  void _observe(GameState before) {
    harvest.observe(before, state);
    settlers.observe(before, state);
    rally.observe(before, state);
  }

  /// Trains in the building at [at]; returns the new unit's id (the rally runs once the command is in).
  String train(Position at, UnitType type) {
    final known = {for (final u in state.units) u.id};
    final building = state.getBuildingAt(at)!;
    final result = _go(TrainUnit(me, building.id, type));
    expect(result.ok, isTrue, reason: "${result.error}");
    return state.units.firstWhere((u) => !known.contains(u.id)).id;
  }

  void newRound() {
    final before = state;
    state = state.copyWith(
        turn: state.turn + 1, units: [for (final u in state.units) u.copyWith(actionsLeft: u.maxActions)]);
    _observe(before);
  }

  Unit unit(String id) => GameState.unitById(state.units, id)!;
  String idAt(Position p) => state.getBuildingAt(p)!.id;

  void arrive(String id) {
    for (var i = 0; i < 12 && !harvest.isWaitingAtRally(id); i++) {
      newRound();
    }
    expect(harvest.isWaitingAtRally(id), isTrue);
  }
}

Rig game({List<Unit> units = const [], List<Building> more = const [], TileMap? map}) {
  var s = world(map ?? testMap(size: 40), units, buildings: [
    Building.create(BuildingType.cityCenter, cityAt, ownerID: me),
    Building.create(BuildingType.barracks, barracksAt, ownerID: me),
    ...more,
  ]);
  s = s.updatePlayerResources(
      me, ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: 100000)}));
  return Rig(s);
}

void main() {
  setUpAll(() => CentralPlayers.verbose = false);

  test('a unit trained in a building with a point walks there and waits', () {
    final rig = game();
    expect(rig.rally.set(rig.idAt(barracksAt), goal), isNotNull);
    final id = rig.train(barracksAt, UnitType.soldierTroop);
    expect(rig.harvest.orderOf(id), isNotNull);
    expect(rig.harvest.orderOf(id)!.rally, isTrue);
    expect(rig.departures.single.unitIds, [id]);
    rig.arrive(id);
    expect(rig.unit(id).position, goal);
    expect(rig.harvest.orderOf(id), isNull);
    expect(rig.notices.where((n) => n.kind == AutoNoticeKind.arrived), hasLength(1));
  });

  test('only the building with the point sends its units', () {
    final rig = game();
    rig.rally.set(rig.idAt(barracksAt), goal);
    final id = rig.train(cityAt, UnitType.farmer);
    expect(rig.harvest.orderOf(id), isNull);
    expect(rig.unit(id).position, cityAt);
  });

  test('"also for the other buildings of the city" sets them too', () {
    final rig = game();
    rig.rally.set(rig.idAt(barracksAt), goal, wholeCity: true);
    expect(rig.rally.pointOf(rig.idAt(cityAt)), goal);
    final id = rig.train(cityAt, UnitType.farmer);
    expect(rig.harvest.orderOf(id)?.destination, goal);
  });

  test('a waiting unit is free again once the player moves or releases it', () {
    final rig = game();
    rig.rally.set(rig.idAt(barracksAt), goal);
    final a = rig.train(barracksAt, UnitType.soldierTroop);
    final b = rig.train(barracksAt, UnitType.soldierTroop);
    rig.arrive(a);
    rig.arrive(b);
    rig.newRound();
    expect(rig.harvest.waitingAtRally, {a, b});
    expect(rig._go(MoveUnit(me, a, Position(x: goal.x, y: goal.y + 1))).ok, isTrue);
    expect(rig.harvest.waitingAtRally, {b});
    rig.harvest.endRally([b]);
    expect(rig.harvest.waitingAtRally, isEmpty);
  });

  test('a unit moved by hand on its way is the player\'s', () {
    final rig = game();
    rig.rally.set(rig.idAt(barracksAt), goal);
    final id = rig.train(barracksAt, UnitType.soldierTroop);
    rig.newRound();
    // (the order walked at the start of the round; a fresh round without it leaves actions for the player)
    rig.state = rig.state.copyWith(units: [for (final u in rig.state.units) u.id == id ? u.copyWith(actionsLeft: u.maxActions) : u]);
    final from = rig.unit(id).position;
    expect(rig._go(MoveUnit(me, id, Position(x: from.x, y: from.y + 1))).ok, isTrue);
    expect(rig.harvest.onRally(id), isFalse);
  });

  test('an autopilot of the unit\'s own goes before the point', () {
    final rig = game();
    rig.rally.set(rig.idAt(cityAt), goal);
    rig.harvest.setAutopilot(const WorkerAutopilot({UnitType.farmer: WorkerMode.harvest}));
    final id = rig.train(cityAt, UnitType.farmer);
    expect(rig.harvest.onRally(id), isFalse);
  });

  test('switching the worker autopilot on takes a waiting worker', () {
    final rig = game();
    rig.rally.set(rig.idAt(cityAt), goal);
    final id = rig.train(cityAt, UnitType.farmer);
    rig.arrive(id);
    rig.harvest.setAutopilot(const WorkerAutopilot({UnitType.farmer: WorkerMode.harvest}));
    expect(rig.harvest.isWaitingAtRally(id), isFalse);
  });

  test('a settler on its way to the point is not taken as moved by hand, and the settler autopilot gets it', () {
    final rig = game();
    rig.settlers.paused = false;
    rig.settlers.setEnabled(true);
    rig.settlers.paused = true; // "Stop all": the point applies
    rig.rally.set(rig.idAt(cityAt), goal);
    final id = rig.train(cityAt, UnitType.settler);
    expect(rig.harvest.orderOf(id)?.rally, isTrue);
    rig.newRound();
    expect(rig.settlers.isByHand(id), isFalse);
    rig.settlers.paused = false;
    rig.newRound();
    rig.settlers.startTurn(me);
    expect(rig.settlers.isByHand(id), isFalse);
    expect(rig.harvest.onRally(id), isFalse);
  });

  test('nothing is sent while the computer player plays', () {
    final rig = game();
    rig.rally.set(rig.idAt(barracksAt), goal);
    rig.computer = true;
    final id = rig.train(barracksAt, UnitType.soldierTroop);
    expect(rig.harvest.onRally(id), isFalse);
  });

  test('"Stop all" does not stop the way to a point', () {
    final rig = game();
    rig.harvest.paused = true;
    rig.rally.set(rig.idAt(barracksAt), goal);
    final id = rig.train(barracksAt, UnitType.soldierTroop);
    rig.arrive(id);
  });

  test('a point goes with its building when it is taken or destroyed', () {
    final rig = game();
    final barracks = rig.idAt(barracksAt);
    rig.rally.set(barracks, goal);
    final before = rig.state;
    rig.state = rig.state.copyWith(buildings: [
      for (final b in rig.state.buildings)
        if (b.id != barracks) b,
    ]);
    rig.rally.observe(before, rig.state);
    expect(rig.rally.pointOf(barracks), isNull);
  });

  test('refused tiles say why', () {
    final rig = game(
        map: testMap(size: 40, tiles: [water(20, 10)]),
        more: [Building.create(BuildingType.harbour, const Position(x: 19, y: 10), ownerID: me)]);
    Building at(Position p) => rig.state.getBuildingAt(p)!;
    expect(RallyRunner.check(rig.state, at(barracksAt), const Position(x: 20, y: 10)), RallyRefusal.needsLand);
    expect(RallyRunner.check(rig.state, at(barracksAt), barracksAt), RallyRefusal.here);
    expect(RallyRunner.check(rig.state, at(const Position(x: 19, y: 10)), goal), RallyRefusal.needsWater);
    expect(rig.rally.set(rig.idAt(barracksAt), barracksAt), isNull);
  });

  test('an unreachable point at training time is told, and the unit stays', () {
    final rig = game();
    rig.rally.set(rig.idAt(barracksAt), goal);
    // The tile turns into water after the point was set.
    rig.state = rig.state.copyWith(map: rig.state.map.withTile(water(goal.x, goal.y)));
    final id = rig.train(barracksAt, UnitType.soldierTroop);
    expect(rig.unit(id).position, barracksAt);
    expect(rig.notices.where((n) => n.kind == AutoNoticeKind.blocked), isNotEmpty);
  });

  test('enemies in reach make the unit wait; "Go anyway" goes on', () {
    final rig = game(units: [unitAt(UnitType.knight, 14, 11, owner: 'ai_player', id: 'foe')]);
    rig.state = rig.state.withEveryoneAtWar();
    rig.rally.set(rig.idAt(barracksAt), goal);
    final id = rig.train(barracksAt, UnitType.soldierTroop);
    rig.newRound();
    expect(rig.harvest.orderOf(id), isNotNull);
    expect(rig.notices.where((n) => n.kind == AutoNoticeKind.enemyNear), isNotEmpty);
    rig.harvest.goAnyway(id);
    expect(rig.harvest.orderOf(id)?.rally ?? rig.harvest.isWaitingAtRally(id), isTrue);
  });

  test('points and waiting units come back from their JSON', () {
    final rig = game();
    rig.rally.set(rig.idAt(barracksAt), goal);
    final id = rig.train(barracksAt, UnitType.soldierTroop);
    rig.arrive(id);
    final json = rig.rally.toJson(rig.harvest.waitingAtRally, rig.state);
    final other = Rig(rig.state);
    other.harvest.restoreWaiting(other.rally.restore(json), rig.state);
    expect(other.rally.pointOf(rig.idAt(barracksAt)), goal);
    expect(other.harvest.waitingAtRally, {id});
    expect(AutoOrder.fromJson(const AutoOrder.travel(goal, rallyFrom: 'b').toJson())!.rallyFrom, 'b');
  });

  test('moving a point for the whole city takes the units still on their way along', () {
    final rig = game();
    final barracks = rig.idAt(barracksAt);
    rig.rally.set(barracks, goal, wholeCity: true);
    final id = rig.train(barracksAt, UnitType.soldierTroop);
    const next = Position(x: 12, y: 16);
    final before = rig.rally.set(barracks, next, wholeCity: true)!;
    expect(before.keys, {barracks, rig.idAt(cityAt)});
    expect(rig.harvest.orderOf(id)!.rallyFrom, barracks);
    rig.rally.revert(before);
    expect(rig.rally.pointOf(barracks), goal);
    expect(rig.rally.pointOf(rig.idAt(cityAt)), goal);
  });

  test('undoing one change leaves a newer point of another building', () {
    final rig = game();
    final first = rig.rally.set(rig.idAt(barracksAt), goal)!;
    rig.rally.set(rig.idAt(cityAt), goal);
    rig.rally.revert(first);
    expect(rig.rally.pointOf(rig.idAt(barracksAt)), isNull);
    expect(rig.rally.pointOf(rig.idAt(cityAt)), goal);
  });

  test('the architect autopilot takes an architect over that walks to a point, and trains no second one', () {
    final rig = game();
    final architects = ArchitectRunner(
      read: () => rig.state,
      dispatch: rig._go,
      hasOrder: rig.harvest.hasOrder,
      isHandsOff: rig.harvest.isHandsOff,
      assign: rig.harvest.assignBuild,
      endRally: rig.harvest.endRally,
      schedule: (f) => f(),
    );
    rig.rally.set(rig.idAt(cityAt), goal);
    final id = rig.train(cityAt, UnitType.architect);
    expect(rig.harvest.onRally(id), isTrue);
    architects.update(const ArchitectSettings(enabled: true));
    architects.add(rig.idAt(cityAt), BuildingType.farm);
    rig.newRound();
    architects.startTurn(me);
    expect(rig.harvest.onRally(id), isFalse);
    expect(rig.state.units.where((u) => u.type == UnitType.architect), hasLength(1));
  });

  test('a worker setting changed while the autopilots rest leaves the walking worker on its way', () {
    final rig = game();
    rig.rally.set(rig.idAt(cityAt), goal);
    final id = rig.train(cityAt, UnitType.farmer);
    rig.harvest.paused = true;
    rig.harvest.setAutopilot(const WorkerAutopilot({UnitType.farmer: WorkerMode.harvest}));
    expect(rig.harvest.orderOf(id)?.destination, goal);
  });

  test('a boat follows the harbour it was built in, though another one launches onto the same water', () {
    const a = Position(x: 19, y: 10), b = Position(x: 21, y: 10), sea = Position(x: 20, y: 14);
    final rig = game(
        map: testMap(size: 40, tiles: [water(20, 10), for (var y = 11; y <= 14; y++) water(20, y)]),
        more: [
          Building.create(BuildingType.harbour, a, ownerID: me),
          Building.create(BuildingType.harbour, b, ownerID: me),
        ]);
    expect(rig.rally.set(rig.idAt(a), sea), isNotNull);
    rig.state = rig.state.copyWith(research: {
      ...rig.state.research,
      me: rig.state.researchOf(me).copyWith(completed: {for (final t in TechTree.standard.technologies) if (t.era <= 2) t.id}),
    });
    final boat = (rig.state.getBuildingAt(b)! as UnitTrainer)
        .trainableUnits
        .firstWhere((t) => ResearchRules.canTrain(rig.state, me, t), orElse: () => UnitType.fishingBoat);
    final other = rig.train(b, boat);
    expect(rig.harvest.onRally(other), isFalse);
  });

  test('a moved point leaves the walking unit of a player who is not at the screen on its way', () {
    final rig = game();
    rig.rally.set(rig.idAt(barracksAt), goal);
    final id = rig.train(barracksAt, UnitType.soldierTroop);
    rig.state = rig.state.copyWith(currentPlayerId: 'ai_player');
    rig.harvest.redirectRally(id, const Position(x: 12, y: 16), rig.idAt(barracksAt));
    expect(rig.harvest.orderOf(id)?.destination, goal);
  });

  test('a waiting unit is saved though the current player does not see it', () {
    final rig = game();
    rig.rally.set(rig.idAt(barracksAt), goal);
    final id = rig.train(barracksAt, UnitType.soldierTroop);
    rig.arrive(id);
    final real = rig.state;
    // What another player with fog of war knows: not this unit.
    final rally = RallyRunner(
      read: () => real.copyWith(units: [for (final u in real.units) if (u.id != id) u]),
      send: rig.harvest.sendToRally,
      turnsOf: rig.harvest.travelTurns,
      trainedIn: () => null,
    );
    expect(rally.toJson(rig.harvest.waitingAtRally, real)?['waiting'], [id]);
  });
}
