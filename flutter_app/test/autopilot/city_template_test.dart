import 'package:flutter_city_frontend/services/autopilot/architect_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/city_template.dart';
import 'package:flutter_city_frontend/ui3d/hud/city_template_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

const me = 'player';
const centre = Position(x: 10, y: 10);

Building at(BuildingType type, int x, int y, {int level = 1}) {
  var b = Building.create(type, Position(x: x, y: y), ownerID: me);
  if (level > 1) b = b.copyWith(level: level);
  return b;
}

GameState cityWorld({int level = 5, List<Building> also = const [], bool researched = true, List<Position> water = const []}) {
  var map = testMap(size: 30);
  for (final p in water) {
    map = map.withTile(Tile(position: p, type: TileType.water, hasBuilding: false));
  }
  var s = world(map, const [], buildings: [at(BuildingType.cityCenter, 10, 10, level: level), ...also]);
  if (researched) {
    final r = s.researchOf(me);
    s = s.copyWith(research: {...s.research, me: r.copyWith(completed: {for (final t in TechTree.standard.technologies) t.id})});
  }
  return s;
}

String cityId(GameState s) => s.buildings.firstWhere((b) => b.type == BuildingType.cityCenter).id;

List<TemplateLine> plan(GameState s, CityTemplate t) => TemplatePlanner.plan(s, me, cityId(s), t);

Map<BuildingType, List<TemplateLine>> byType(List<TemplateLine> lines) =>
    {for (final l in lines) l.type: lines.where((o) => o.type == l.type).toList()};

void main() {
  test('every line of every template gets a free tile of its own; the same game gives the same layout', () {
    final s = cityWorld(water: [for (var x = 5; x <= 15; x++) for (var y = 13; y <= 18; y++) Position(x: x, y: y)]);
    for (final t in CityTemplate.values) {
      final lines = plan(s, t);
      expect(lines.map((l) => l.type), t.entries.map((e) => e.type));
      final sites = [for (final l in lines) if (l.site != null) l.site!];
      expect(sites.toSet().length, sites.length, reason: t.name);
      expect(sites, isNot(contains(centre)));
      expect(plan(s, t).map((l) => l.site), lines.map((l) => l.site), reason: t.name);
    }
  });

  test('research: both universities stand beside a library and housing', () {
    final lines = byType(plan(cityWorld(), CityTemplate.research));
    for (final u in lines[BuildingType.university]!) {
      expect(u.status, TemplateStatus.next);
      expect(u.bonuses, contains(TemplateBonus.researchRound));
    }
    expect(lines[BuildingType.greatLibrary]!.single.status, TemplateStatus.next);
  });

  test('frontier: the barracks stands beside housing', () {
    final lines = byType(plan(cityWorld(), CityTemplate.frontier));
    expect(lines[BuildingType.barracks]!.single.bonuses, contains(TemplateBonus.cheaperTraining));
    final towers = lines[BuildingType.defensiveTower]!.map((l) => l.site!).toList();
    expect(towers[0].manhattanDistance(towers[1]), greaterThan(1));
  });

  test('economy: a workshop takes the edge near its farm, and housing stands together', () {
    final s = cityWorld(also: [at(BuildingType.farm, 14, 10)]);
    final lines = byType(plan(s, CityTemplate.economy));
    expect(lines[BuildingType.mill]!.single.bonuses, contains(TemplateBonus.workshopEdge));
    expect(lines[BuildingType.housing]!.where((l) => l.bonuses.contains(TemplateBonus.neighbourPeople)), isNotEmpty);
  });

  test('a small city without research: lines wait with their reason but show where they would go', () {
    final s = cityWorld(level: 2, researched: false);
    final lines = plan(s, CityTemplate.economy);
    final mill = lines.firstWhere((l) => l.type == BuildingType.mill);
    expect((mill.status, mill.waits, mill.tech), (TemplateStatus.waits, TemplateWait.research, 'milling'));
    expect(mill.site, isNotNull);
    final granary = lines.last;
    expect((granary.status, granary.waits, granary.level), (TemplateStatus.waits, TemplateWait.cityLevel, 5));
    final second = plan(s, CityTemplate.research).where((l) => l.type == BuildingType.university).last;
    expect((second.waits, second.level), (TemplateWait.cityLevel, 3));
  });

  test('what stands and what the player planned is not doubled', () {
    final s = cityWorld(also: [at(BuildingType.library, 11, 10)]);
    final lines = TemplatePlanner.plan(s, me, cityId(s), CityTemplate.research,
        planned: [const BuildJob(1, BuildingType.housing, site: Position(x: 9, y: 10), chosen: true)]);
    expect((lines[0].status, lines[0].site), (TemplateStatus.stands, const Position(x: 11, y: 10)));
    expect((lines[1].status, lines[1].site), (TemplateStatus.inPlan, const Position(x: 9, y: 10)));
    expect(lines[3].status, TemplateStatus.next);
    expect(lines.where((l) => l.site != null).map((l) => l.site).toSet().length, lines.length);
  });

  test('the limits of the realm: three libraries, each landmark once', () {
    final s = cityWorld(also: [
      for (var i = 0; i < 3; i++) at(BuildingType.library, 20 + i, 20),
      at(BuildingType.arena, 25, 25),
    ]);
    final library = plan(s, CityTemplate.research).first;
    expect((library.waits, library.site), (TemplateWait.limit, null));
    final arena = plan(s, CityTemplate.frontier).last;
    expect((arena.waits, arena.site), (TemplateWait.landmarkTaken, null));
  });

  test('a harbour and a lighthouse need open water', () {
    final dry = plan(cityWorld(), CityTemplate.harbour);
    expect(dry.first.waits, TemplateWait.noCoast);
    expect(dry.first.impossible, isTrue);
    expect(dry.last.waits, TemplateWait.noCoast);
    final s = cityWorld(water: [for (var x = 5; x <= 15; x++) for (var y = 13; y <= 18; y++) Position(x: x, y: y)]);
    final wet = plan(s, CityTemplate.harbour);
    expect(wet.first.site, isNotNull);
    expect(wet.last.site, isNotNull);
    expect(BuildRules.touchesWater(s, wet.first.site!), isTrue);
  });

  test('the preview draws no ids from the game', () {
    final lines = plan(cityWorld(), CityTemplate.frontier);
    final before = GameRng.idCalls;
    for (final l in lines) {
      expect(previewBuilding(l, me).type, l.type);
    }
    expect(GameRng.idCalls, before);
  });

  test('a city founded now gets the template for new cities, the others keep theirs', () {
    final before = cityWorld();
    var state = before;
    final runner = ArchitectRunner(
      read: () => state,
      dispatch: (c) => executeCommand(state, c),
      hasOrder: (_) => false,
      isHandsOff: (_) => false,
      assign: (_, __, ___) => false,
      schedule: (f) => f(),
    )..update(const ArchitectSettings(newCityTemplate: CityTemplate.research));
    final founded = Building.create(BuildingType.cityCenter, const Position(x: 22, y: 22), ownerID: me);
    state = before.copyWith(buildings: [...before.buildings, founded]);
    runner.observe(before, state);
    expect(runner.settings.templates, {founded.id: CityTemplate.research});
  });

  test('settings keep the templates', () {
    const s = ArchitectSettings(
        templates: {'c1': CityTemplate.harbour}, newCityTemplate: CityTemplate.economy, soldierInWar: true);
    expect(ArchitectSettings.fromJson(s.toJson()), s);
    expect(s.withTemplate('c1', null).templates, isEmpty);
    expect(s.copyWith(clearNewCityTemplate: true).newCityTemplate, isNull);
    expect(ArchitectSettings.fromJson({'templates': {'c': 'junk'}}), ArchitectSettings.off);
  });
}
