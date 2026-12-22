// The proof scenario "Europe, Middle Ages" (concept PR 9): a second scenario is a file. Realms that group several regions, a
// start in the Middle Ages (research, libraries), a faction an era ahead, a start alliance and two old wars, on the same map as
// Europe 2020. Every faction starts and the computer players play on (the catalog test does that for the first rounds).
import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

void main() {
  final start = europeMedieval.start as SiteStart;
  final layer = Maps.layerOf(start.regions);
  final factions = start.factionsOn(layer);

  GameState startOf(String faction, {int seed = 5}) {
    GameRng.seed(seed);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final outcome = c.read(gameStarterProvider).startNow(europeMedieval, const GameSetup(levels: ['easy']), faction: faction);
    expect(outcome, isA<GameStarted>(), reason: outcome is StartFailed ? '${outcome.error}\n${outcome.trace}' : '');
    return c.read(gameStateProvider);
  }

  String idOf(GameState s, String faction) => s.scenario!.factionOf.entries.firstWhere((e) => e.value == faction).key;

  setUp(() => TurnOrchestrator.verbose = false);

  test('is in the catalog beside Europe 2020, on the same map, under another heading', () {
    expect(ScenarioCatalog.byId('europe_medieval'), same(europeMedieval));
    expect(start.mapId, (europe2020.start as SiteStart).mapId);
    expect(europeMedieval.group, isNot(europe2020.group));
    expect(ScenarioCatalog.all.map((s) => s.id).toSet().length, ScenarioCatalog.all.length);
  });

  test('groups every region of the layer into exactly one realm', () {
    final owner = <String, String>{};
    for (final f in factions) {
      for (final r in f.regions) {
        expect(owner.containsKey(r), isFalse, reason: '$r is in ${owner[r]} and in ${f.id}');
        owner[r] = f.id;
      }
    }
    expect(owner.keys.toSet(), {for (final r in layer.regions) r.id}, reason: 'every region has a realm');
    expect(factions.any((f) => f.regions.length > 1), isTrue);
  });

  test('starts in the Middle Ages: the research of era II, the Ottomans in era III', () {
    final s = startOf('FRA');
    for (final f in factions) {
      final id = idOf(s, f.id);
      final era = f.id == 'OTT' ? 3 : 2;
      expect(EraRules.eraOf(s, id), era, reason: f.id);
      expect(s.researchOf(id).completed, EraPresets.techsFor(era), reason: f.id);
    }
  });

  test('has libraries (at most three) and the research stays after a round', () {
    final s = startOf('FRA');
    for (final f in factions) {
      final id = idOf(s, f.id);
      final libraries = s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.library).length;
      expect(libraries, inInclusiveRange(1, 3), reason: f.id);
    }
    // The capital of a big realm has room for the university beside its library.
    final hre = idOf(s, 'HRE');
    expect(s.buildings.where((b) => b.ownerID == hre && b.type == BuildingType.university), isNotEmpty);
    final after = ResearchRules.advance(s);
    for (final f in factions) {
      expect(EraRules.eraOf(after, idOf(s, f.id)), f.id == 'OTT' ? 3 : 2, reason: f.id);
    }
  });

  test('founds the cities of a realm on its own land, the capital in its first region', () {
    final s = startOf('HRE');
    final territory = FactionTerritory(layer, factions);
    final hre = factions.indexWhere((f) => f.id == 'HRE');
    final mine = s.buildings.where((b) => b.ownerID == ScenarioStart.humanId && b.type == BuildingType.cityCenter).toList();
    expect(mine.length, greaterThan(5));
    for (final b in mine) {
      expect(territory.factionIndexAt(b.position.x, b.position.y), hre, reason: '${b.position}');
    }
    expect(layer.regions[layer.regionIndexAt(mine.first.position.x, mine.first.position.y)].id, 'DEU', reason: 'the capital is at the first site of the first region');
  });

  test('is built up with walls, harbours and more round every city, by the strength of the realm (concept D-89)', () {
    final s = startOf('FRA');
    final area = CityArea.of(s);
    final territory = FactionTerritory(layer, factions);
    final walls = s.buildings.where((b) => b.type == BuildingType.wall).toList();
    expect(walls.length, greaterThan(area.cities.length * 5), reason: 'a ring of walls round every city');
    for (final w in walls) {
      // Outside every core, or on a core tile of its own city at the border (the wall along the border, D-88).
      final core = area.cityAt(w.position);
      final city = area.homeCityOf(w.ownerID, w.position)!;
      expect(core == null || core.id == city.id, isTrue, reason: 'a wall stands on no core of another city');
      expect(s.map.getTile(w.position).isWalkable, isTrue);
      final home = area.homeCityOf(w.ownerID, w.position)!;
      expect(territory.factionIndexAt(w.position.x, w.position.y), territory.factionIndexAt(home.position.x, home.position.y),
          reason: 'a wall stands in the realm of its city');
    }
    final harbours = s.buildings.where((b) => b.type == BuildingType.harbour).toList();
    expect(harbours.length, greaterThan(10), reason: 'Europe has a long coast');
    for (final h in harbours) {
      expect(BuildRules.touchesWater(s, h.position), isTrue, reason: 'a harbour at the water');
      expect(BuildRules.zoneError(s, h.ownerID, BuildingType.harbour, h.position), isNull);
    }
    double perCity(String faction, BuildingType type) {
      final owner = idOf(s, faction);
      final mine = s.buildings.where((b) => b.ownerID == owner).toList();
      return mine.where((b) => b.type == type).length / mine.where((b) => b.type == BuildingType.cityCenter).length;
    }

    // The Holy Roman Empire is in the strongest tier, Portugal in the smallest.
    expect(perCity('HRE', BuildingType.farm), greaterThan(perCity('PRT', BuildingType.farm) + 2));
    expect(perCity('HRE', BuildingType.housing), greaterThan(perCity('PRT', BuildingType.housing)));
    // Every city is still a town (no village for lack of room), and a realm has at most the three libraries the game allows.
    expect(area.cities.where((c) => c.level < 3).length, lessThan(area.cities.length * 0.05));
  });

  test('a wall off the ring runs along the border of the REALM, not along a border between two of its lands (grouped realms)', () {
    final s = startOf('HRE'); // Germany, Austria, Czechia, Switzerland, the Netherlands, Belgium and Slovenia are one realm
    final area = CityArea.of(s);
    final territory = FactionTerritory(layer, factions);
    bool foreignLand(int x, int y, int home) {
      final f = territory.factionIndexAt(x, y);
      return f >= 0 && f != home && s.map.getTileAt(x, y).type != TileType.water;
    }

    // The ring distance of every city: one step beyond the farthest tile of its core.
    final ringOf = <String, int>{};
    for (final city in area.cities) {
      var reach = 0;
      for (final p in area.coreOf(city.id)) {
        final d = p.manhattanDistance(city.position);
        if (d > reach) reach = d;
      }
      ringOf[city.id] = reach + 1;
    }
    var offRing = 0;
    for (final w in s.buildings.where((b) => b.type == BuildingType.wall)) {
      // On the ring of some city of its owner (the rings of neighbouring cities overlap)?
      final onRing = area.cities.any((c) => c.ownerID == w.ownerID && w.position.manhattanDistance(c.position) == ringOf[c.id]);
      if (onRing) continue;
      offRing++;
      final city = area.homeCityOf(w.ownerID, w.position)!;
      final home = territory.factionIndexAt(city.position.x, city.position.y);
      final touches = [(1, 0), (-1, 0), (0, 1), (0, -1)].any((d) => foreignLand(w.position.x + d.$1, w.position.y + d.$2, home));
      expect(touches, isTrue, reason: 'a wall inside the rings at ${w.position.x},${w.position.y} touches no land of another realm');
    }
    expect(offRing, greaterThan(0), reason: 'the realm has cities at its border');
  });

  test('every realm has iron it can mine near its capital, whatever the seed (a game draws its own)', () {
    final territory = FactionTerritory(layer, factions);
    for (final seed in [1, 2, 4, 7, 8, 16, 19, 21, 29, 30, 33, 56]) {
      final s = startOf('FRA', seed: seed);
      final at = {for (final b in s.buildings) b.position: b};
      for (final f in factions) {
        final owner = idOf(s, f.id);
        final capital = s.buildings.firstWhere((b) => b.ownerID == owner && b.type == BuildingType.cityCenter).position;
        final home = territory.factionIndexAt(capital.x, capital.y);
        var minable = 0;
        for (var dy = -12; dy <= 12; dy++) {
          for (var dx = -12; dx <= 12; dx++) {
            final p = Position(x: capital.x + dx, y: capital.y + dy);
            if (territory.factionIndexAt(p.x, p.y) != home || s.map.getTile(p).resourceType != ResourceType.iron) continue;
            final b = at[p];
            if (b == null ? BuildRules.zoneError(s, owner, BuildingType.mine, p) == null : b.type == BuildingType.mine) minable++;
          }
        }
        expect(minable, greaterThan(0), reason: 'seed $seed: ${f.id} has no iron left to mine near its capital');
      }
    }
  });

  test('builds no land: no outposts of level 5 (the land preset of Europe 2020 is not on)', () {
    final s = startOf('FRA');
    expect(s.buildings.where((b) => b.level == 5 && (b.type == BuildingType.farm || b.type == BuildingType.lumberCamp || b.type == BuildingType.mine)), isEmpty);
  });

  test('has the alliance of the west and the two wars from the first round', () {
    final s = startOf('FRA');
    final d = s.diplomacy;
    final fra = idOf(s, 'FRA'), esp = idOf(s, 'ESP'), prt = idOf(s, 'PRT');
    expect(d.status(fra, esp), DiplomaticStatus.alliance);
    expect(d.status(esp, prt), DiplomaticStatus.alliance);
    expect(d.status(fra, prt), DiplomaticStatus.alliance);
    expect(d.status(fra, idOf(s, 'ENG')), DiplomaticStatus.war);
    expect(d.status(idOf(s, 'OTT'), idOf(s, 'BYZ')), DiplomaticStatus.war);
    expect(d.status(idOf(s, 'HRE'), fra), DiplomaticStatus.peace);
    expect(s.scenario!.allianceLimit, 4);
  });

  test('the computer players play ten rounds without errors, and the same game twice is the same', () {
    String play() {
      GameRng.seed(7);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final watch = Stopwatch()..start();
      expect(c.read(gameStarterProvider).startNow(europeMedieval, const GameSetup(levels: ['easy']), faction: 'FRA'), isA<GameStarted>());
      final started = watch.elapsedMilliseconds;
      // The human plays on as a computer player would: the rounds are ended by the notifier.
      final notifier = c.read(gameStateProvider.notifier);
      watch.reset();
      for (var i = 0; i < 10; i++) {
        notifier.nextTurn();
      }
      // ignore: avoid_print
      print('Europe, Middle Ages: start ${started} ms, ten rounds ${watch.elapsedMilliseconds} ms');
      final s = c.read(gameStateProvider);
      expect(s.turn, 11);
      return jsonEncode(s.toJson(withMap: false));
    }

    expect(play(), play());
  });
}
