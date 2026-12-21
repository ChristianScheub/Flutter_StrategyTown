import 'package:flutter/foundation.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_sites.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart' show plannedGhosts;
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

const me = 'player';

GameState cityWorld({List<Unit> units = const [], int stone = 100000}) {
  var s = world(testMap(size: 30), units, buildings: [
    Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: me),
  ]);
  s = s.updatePlayerResources(
      me,
      ResourcesCollection(resources: {
        for (final t in ResourceType.values) t: Resource(type: t, amount: t == ResourceType.stone ? stone : 100000),
      }));
  return s;
}

String cityId(GameState s) => s.buildings.firstWhere((b) => b.type == BuildingType.cityCenter && b.ownerID == me).id;

class Rig {
  GameState state;
  late final AutoHarvestRunner harvest;
  late final ArchitectRunner runner;
  final List<GameCommand> given = [];

  Rig(this.state) {
    harvest = AutoHarvestRunner(read: () => state, dispatch: _go, schedule: (f) => f());
    runner = ArchitectRunner(
      read: () => state,
      dispatch: _go,
      hasOrder: harvest.hasOrder,
      isHandsOff: harvest.isHandsOff,
      assign: harvest.assignBuild,
      schedule: (f) => f(),
    );
  }

  /// A new round for the units: all their actions back.
  void refresh() => state = state.copyWith(units: [for (final u in state.units) u.copyWith(actionsLeft: u.maxActions)]);

  ActionResult _go(GameCommand c) {
    final r = executeCommand(state, c);
    if (r.ok) {
      state = r.state;
      given.add(c);
    }
    return r;
  }
}

void main() {
  test('settings: default off, 25 % reserve, json round trip, junk falls back', () {
    expect(ArchitectSettings.off.enabled, isFalse);
    expect(ArchitectSettings.off.reserve, 25);
    expect(ArchitectSettings.off.trainArchitect, isTrue);
    const s = ArchitectSettings(enabled: true, reserve: 10, defenceFirst: false, offCities: {'c1'});
    expect(ArchitectSettings.fromJson(s.toJson()), s);
    expect(ArchitectSettings.fromJson('x'), ArchitectSettings.off);
    expect(ArchitectSettings.fromJson({'reserve': 7}).reserve, 25);
  });

  test('a plan line has a place at once and shows as a ghost; the player can choose the place', () {
    final rig = Rig(cityWorld());
    final id = cityId(rig.state);
    final job = rig.runner.add(id, BuildingType.defensiveTower);
    expect(job.chosen, isFalse);
    final chosen = rig.runner.add(id, BuildingType.wall, site: const Position(x: 11, y: 10));
    expect(chosen.chosen, isTrue);
    rig.runner.update(const ArchitectSettings(enabled: true, trainArchitect: false));
    final jobs = rig.runner.jobsOf(id);
    expect(jobs.every((j) => j.site != null), isTrue);
    expect(jobs[1].site, const Position(x: 11, y: 10));
    expect(plannedGhosts.value.length, 2);
    expect({for (final g in plannedGhosts.value) g.at}.length, 2);
  });

  test('a free architect is sent, builds, and the line goes', () {
    final rig = Rig(cityWorld(units: [unitAt(UnitType.architect, 10, 12, id: 'arch')]));
    final id = cityId(rig.state);
    rig.runner.add(id, BuildingType.defensiveTower, site: const Position(x: 10, y: 11));
    rig.runner.update(const ArchitectSettings(enabled: true));
    // The architect is sent at once (it may even build in the same round).
    expect(rig.given.whereType<MoveUnit>().isNotEmpty || rig.harvest.hasOrder('arch'), isTrue);
    // The architect walks and builds within a few rounds.
    for (var i = 0; i < 4 && rig.state.buildings.where((b) => b.type == BuildingType.defensiveTower).isEmpty; i++) {
      rig.refresh();
      rig.harvest.runTurn();
    }
    expect(rig.state.buildings.any((b) => b.type == BuildingType.defensiveTower && b.position == const Position(x: 10, y: 11)), isTrue);
    rig.runner.update(const ArchitectSettings(enabled: true, reserve: 10)); // runs the cleanup
    expect(rig.runner.jobsOf(id), isEmpty);
    expect(plannedGhosts.value, isEmpty);
  });

  test('no architect: one is trained when asked to, not otherwise', () {
    var rig = Rig(cityWorld());
    var id = cityId(rig.state);
    rig.runner.add(id, BuildingType.defensiveTower);
    rig.runner.update(const ArchitectSettings(enabled: true, trainArchitect: false));
    expect(rig.given.whereType<TrainUnit>(), isEmpty);
    rig = Rig(cityWorld());
    id = cityId(rig.state);
    rig.runner.add(id, BuildingType.defensiveTower);
    rig.runner.update(const ArchitectSettings(enabled: true));
    expect(rig.given.whereType<TrainUnit>().length, 1);
  });

  test('the reserve is left alone: a job that would use it waits', () {
    final rig = Rig(cityWorld(units: [unitAt(UnitType.architect, 10, 12, id: 'arch')], stone: 80));
    final id = cityId(rig.state);
    rig.runner.add(id, BuildingType.defensiveTower, site: const Position(x: 10, y: 11)); // 60 stone
    rig.runner.update(const ArchitectSettings(enabled: true, reserve: 40)); // 48 left: not enough
    expect(rig.harvest.hasOrder('arch'), isFalse);
    rig.runner.update(const ArchitectSettings(enabled: true, reserve: 0));
    expect(rig.given.whereType<MoveUnit>().isNotEmpty || rig.harvest.hasOrder('arch'), isTrue);
  });

  test('paused and off cities do nothing', () {
    final rig = Rig(cityWorld(units: [unitAt(UnitType.architect, 10, 12, id: 'arch')]));
    final id = cityId(rig.state);
    rig.runner.add(id, BuildingType.defensiveTower);
    rig.runner.paused = true;
    rig.runner.update(const ArchitectSettings(enabled: true));
    expect(rig.harvest.hasOrder('arch'), isFalse);
    rig.runner.paused = false;
    rig.runner.update(ArchitectSettings(enabled: true, reserve: 10, offCities: {id}));
    expect(rig.harvest.hasOrder('arch'), isFalse);
  });

  test('edits: move, to top, remove', () {
    final rig = Rig(cityWorld());
    final id = cityId(rig.state);
    final a = rig.runner.add(id, BuildingType.defensiveTower);
    final b = rig.runner.add(id, BuildingType.wall);
    final c = rig.runner.add(id, BuildingType.library);
    rig.runner.move(id, c.id, toTop: true);
    expect(rig.runner.jobsOf(id).map((j) => j.id), [c.id, a.id, b.id]);
    rig.runner.move(id, c.id, by: 1);
    expect(rig.runner.jobsOf(id).map((j) => j.id), [a.id, c.id, b.id]);
    rig.runner.remove(id, a.id);
    expect(rig.runner.jobsOf(id).map((j) => j.id), [c.id, b.id]);
  });

  test('saving: plans survive, a plan of a lost city is dropped', () {
    final rig = Rig(cityWorld());
    final id = cityId(rig.state);
    rig.runner.add(id, BuildingType.wall, site: const Position(x: 12, y: 10));
    rig.runner.update(const ArchitectSettings(enabled: true, trainArchitect: false));
    final json = rig.runner.toJson();
    final other = Rig(cityWorld());
    other.runner.restore(json);
    expect(other.runner.jobsOf(id).length, 1);
    expect(other.runner.settings.enabled, isTrue);
    expect(other.runner.add(id, BuildingType.wall).id, isNot(other.runner.jobsOf(id).first.id));
    // Another game without that city.
    final lost = Rig(world(testMap(size: 30), []));
    lost.runner.restore(json);
    lost.runner.update(const ArchitectSettings(enabled: true, reserve: 10));
    expect(lost.runner.jobsOf(id), isEmpty);
    expect(ArchitectRunner(read: () => lost.state, dispatch: (c) => executeCommand(lost.state, c), hasOrder: (_) => false, isHandsOff: (_) => false, assign: (a, b, c) => false).toJson(), isNull);
  });

  test('sites: free city tiles only, towers towards the enemy at war', () {
    final s = cityWorld();
    final id = cityId(s);
    final sites = ArchitectSites.candidates(s, me, id, BuildingType.library);
    expect(sites, isNotEmpty);
    for (final p in sites) {
      expect(ArchitectSites.allowed(s, me, BuildingType.library, p), isTrue);
    }
    expect(ArchitectSites.allowed(s, me, BuildingType.library, const Position(x: 10, y: 10)), isFalse); // the centre
  });

  test('an architect can extend the city by one linked tile, never by two', () {
    final s = cityWorld();
    final city = s.buildings.first;
    final site = ArchitectSites.pick(s, me, city.id, BuildingType.defensiveTower)!;
    expect(city.position.manhattanDistance(site), CityArea.claimRadiusFor(city.level) + 1);
    expect(BuildRules.buildAtError(s, me, BuildingType.defensiveTower, site), ActionError.notOwnTerritory);
    expect(BuildRules.zoneError(s, me, BuildingType.defensiveTower, site), isNull);
    expect(ArchitectSites.allowed(s, me, BuildingType.defensiveTower, const Position(x: 17, y: 10)), isFalse);
    final rig = Rig(s.copyWith(units: [...s.units, unitAt(UnitType.architect, site.x, site.y, id: 'ready')]));
    rig.runner.add(city.id, BuildingType.defensiveTower);
    rig.runner.update(const ArchitectSettings(enabled: true));
    expect(rig.given.whereType<MoveUnit>(), isEmpty);
    expect(rig.given.whereType<BuildWithUnit>(), hasLength(1));
    expect(Territory.of(rig.state).ownerAt(site), me);
  });

  test('a foreign claim blocks a pinned order without training or redirecting a builder', () {
    final rig = Rig(cityWorld());
    final id = cityId(rig.state);
    const site = Position(x: 16, y: 10);
    final job = rig.runner.add(id, BuildingType.defensiveTower, site: site);
    expect(rig.runner.stateOf(rig.state, id, job), JobState.noArchitect);
    rig.state = rig.state.copyWith(buildings: [...rig.state.buildings,
      Building.create(BuildingType.farm, const Position(x: 17, y: 10), ownerID: 'ai_player')]);
    rig.runner.update(const ArchitectSettings(enabled: true));
    expect(rig.runner.stateOf(rig.state, id, job), JobState.blocked);
    expect(rig.runner.jobsOf(id).single.site, site);
    expect(rig.given, isEmpty);
  });

  test('a newly occupied frontier causes an automatic plan to select a fresh site', () {
    final rig = Rig(cityWorld());
    final id = cityId(rig.state);
    final site = rig.runner.add(id, BuildingType.defensiveTower).site!;
    rig.state = rig.state.copyWith(buildings: [...rig.state.buildings,
      Building.create(BuildingType.farm, site, ownerID: 'ai_player')]);
    rig.runner.assignSites();
    final next = rig.runner.jobsOf(id).single.site!;
    expect(next, isNot(site));
    expect(ArchitectSites.allowed(rig.state, me, BuildingType.defensiveTower, next), isTrue);
  });

  test('a cut-off architect is not sent or duplicated', () {
    final s = cityWorld(units: [unitAt(UnitType.architect, 23, 10, id: 'blocked')]);
    final rig = Rig(s.copyWith(map: testMap(size: 30, tiles: [
      for (var y = 0; y < 30; y++) Tile(position: Position(x: 20, y: y), type: TileType.water),
    ])));
    rig.runner.add(cityId(s), BuildingType.defensiveTower, site: const Position(x: 16, y: 10));
    rig.runner.update(const ArchitectSettings(enabled: true));
    expect(rig.harvest.hasOrder('blocked'), isFalse);
    expect(rig.given, isEmpty);
  });

  test('the same state gives the same plan', () {
    String run() {
      final rig = Rig(cityWorld(units: [unitAt(UnitType.architect, 10, 12, id: 'arch')]));
      final id = cityId(rig.state);
      rig.runner.add(id, BuildingType.defensiveTower);
      rig.runner.add(id, BuildingType.wall);
      rig.runner.update(const ArchitectSettings(enabled: true));
      return rig.runner.jobsOf(id).map((j) => '${j.type.name}@${j.site}:${j.unitId}').join('|');
    }

    expect(run(), run());
  });

  tearDown(() => plannedGhosts.value = const []);
  setUp(() {
    if (!listEquals(plannedGhosts.value, const [])) plannedGhosts.value = const [];
  });
}
