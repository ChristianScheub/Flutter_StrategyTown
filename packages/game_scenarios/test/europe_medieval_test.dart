// The proof scenario "Europe, Middle Ages" (concept PR 9): a second scenario is a file. Realms that group several regions, a
// start in the Middle Ages (research, libraries), a faction an era ahead, a start alliance and two old wars, on the same map as
// Europe 2020. Every faction starts and the computer players play on (the catalog test does that for the first rounds).
import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/scenario/start/land_filler.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';
import 'package:game_ai/internals.dart';

void main() {
  CentralAi.install();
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

  setUp(() => CentralPlayers.verbose = false);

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

  test('a city founded nearer to a site does not take the real name from the city that has it', () {
    // One realm alone on the map of Europe: a city a few tiles off a real site, then one right on it.
    var s = GameState.empty().copyWith(
        map: TileMap.fixed(start.mapId, seed: 5),
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
        scenario: ScenarioState(id: europeMedieval.id, regions: start.regions));
    bool free(Position p) => BuildRules.citySiteError(s, 'player', p) == null;
    void found(Position p) {
      final settler = UnitFactory.createUnit(UnitType.settler, p, ownerID: 'player');
      final r = executeCommand(s.copyWith(units: [...s.units, settler]), FoundCity('player', settler.id));
      expect(r.ok, isTrue, reason: '${r.error}');
      s = r.state;
    }

    // A place whose nearest site is that one, so a city there is called after it.
    final sites = [for (final r in layer.regions) for (final at in r.sites) (layer.nameOfSite(at), Position(x: at.x, y: at.y))];
    final (name, site, off) = [
      for (final (name, site) in sites)
        for (final off in [Position(x: site.x + 8, y: site.y), Position(x: site.x - 8, y: site.y)])
          if (free(site) && free(off) && sites.every((o) => o.$2 == site || o.$2.manhattanDistance(off) > 8)) (name, site, off),
    ].first;
    found(off);
    final old = CityArea.of(s).cityAt(off)!.id;
    expect(CityArea.of(s).nameOf(old), name);
    found(site);
    final area = CityArea.of(s);
    expect(area.nameOf(old), name);
    expect(area.nameOf(area.cityAt(site)!.id), isNot(name));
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

  test('the land of the realms is built up with buildings: each realm holds most of its land, the neighbours hold almost none (concept D-91)', () {
    final s = startOf('FRA');
    final territory = FactionTerritory(layer, factions);
    final land = Territory.of(s);
    final f = layer.frame;
    final tiles = List<int>.filled(factions.length, 0), own = List<int>.filled(factions.length, 0), foreign = List<int>.filled(factions.length, 0);
    for (var y = f.minY; y <= f.maxY; y++) {
      for (var x = f.minX; x <= f.maxX; x++) {
        final h = territory.factionIndexAt(x, y);
        if (h < 0 || s.map.getTileAt(x, y).type == TileType.water) continue;
        tiles[h]++;
        final o = land.ownerIdAt(x, y);
        if (o == null) continue;
        if (o == idOf(s, factions[h].id)) {
          own[h]++;
        } else {
          foreign[h]++;
        }
      }
    }
    final all = tiles.fold<int>(0, (a, b) => a + b);
    expect(own.fold<int>(0, (a, b) => a + b), greaterThan(all * 0.85), reason: 'the realms hold their land (7 % before the land was built up)');
    expect(foreign.fold<int>(0, (a, b) => a + b), lessThan(all * 0.02), reason: 'no claim reaches far over a border');
    for (var h = 0; h < factions.length; h++) {
      expect(own[h], greaterThan(tiles[h] * 0.6), reason: '${factions[h].id} holds its land');
    }
  });

  test('the outposts that fill the land: level 5, outside every core, and their claims stay inside the realm', () {
    final s = startOf('FRA');
    final area = CityArea.of(s);
    final territory = FactionTerritory(layer, factions);
    var outposts = 0;
    for (final b in s.buildings) {
      if (b.level != 5 || (b.type != BuildingType.farm && b.type != BuildingType.lumberCamp && b.type != BuildingType.mine)) continue;
      outposts++;
      expect(area.cityAt(b.position), isNull, reason: '${b.type.name} on a core at ${b.position.x},${b.position.y}');
      final home = territory.factionIndexAt(b.position.x, b.position.y);
      expect(idOf(s, factions[home].id), b.ownerID);
      for (var dy = -2; dy <= 2; dy++) {
        for (var dx = -(2 - dy.abs()); dx <= 2 - dy.abs(); dx++) {
          expect(territory.factionIndexAt(b.position.x + dx, b.position.y + dy), home,
              reason: 'the claim of the ${b.type.name} at ${b.position.x},${b.position.y} reaches over the border of the realm');
        }
      }
    }
    expect(outposts, greaterThan(2000), reason: 'the land is filled');
  });

  test('a wall runs along the border of every realm: the free tiles that touch land of another realm hold a building (not along a border inside a realm)', () {
    final s = startOf('HRE');
    final area = CityArea.of(s);
    final territory = FactionTerritory(layer, factions);
    final at = {for (final b in s.buildings) b.position: b};
    final allies = {for (final a in europeMedieval.alliances) for (final m in a.members) m};
    final f = layer.frame;
    var border = 0, built = 0;
    for (var y = f.minY; y <= f.maxY; y++) {
      for (var x = f.minX; x <= f.maxX; x++) {
        final h = territory.factionIndexAt(x, y);
        if (h < 0) continue;
        final p = Position(x: x, y: y);
        final t = s.map.getTile(p);
        if (!t.isWalkable || t.resourceType == ResourceType.iron || area.cityAt(p) != null) continue;
        // (not along the border of allies: no wall runs there, see the test below)
        final touches = [(1, 0), (-1, 0), (0, 1), (0, -1)].any((d) {
          final g = territory.factionIndexAt(x + d.$1, y + d.$2);
          return g >= 0 && g != h && s.map.getTileAt(x + d.$1, y + d.$2).type != TileType.water && !(allies.contains(factions[h].id) && allies.contains(factions[g].id));
        });
        if (!touches) continue;
        border++;
        if (at[p] != null) built++;
      }
    }
    // (That no wall runs along a border inside a realm is the test 'a wall off the ring runs along the border of the REALM'.)
    expect(border, greaterThan(500), reason: 'the realms have long borders');
    expect(built, greaterThan(border * 0.95), reason: 'the border is closed');
  });

  test('no wall runs along the border of allies (their units must be able to help each other); every other border has its wall', () {
    final s = startOf('FRA');
    final area = CityArea.of(s);
    final territory = FactionTerritory(layer, factions);
    final index = {for (var i = 0; i < factions.length; i++) factions[i].id: i};
    final allies = {for (final a in europeMedieval.alliances) for (final m in a.members) m};
    final at = {for (final b in s.buildings) b.position: b};
    final f = layer.frame;
    // Per pair of neighbours: the free walkable border tiles (iron and cores left out as the filler leaves them) and how many are built.
    final border = <(int, int), int>{}, built = <(int, int), int>{};
    for (var y = f.minY; y <= f.maxY; y++) {
      for (var x = f.minX; x <= f.maxX; x++) {
        final h = territory.factionIndexAt(x, y);
        if (h < 0) continue;
        final p = Position(x: x, y: y);
        final t = s.map.getTile(p);
        if ((at[p] == null && !t.canBuildDefenceOn) || t.resourceType == ResourceType.iron || area.cityAt(p) != null) continue;
        final others = <int>{
          for (final d in [(1, 0), (-1, 0), (0, 1), (0, -1)])
            if (territory.factionIndexAt(x + d.$1, y + d.$2) case final g when g >= 0 && g != h && s.map.getTileAt(x + d.$1, y + d.$2).type != TileType.water) g,
        };
        for (final g in others) {
          border[(h, g)] = (border[(h, g)] ?? 0) + 1;
          if (at[p] != null) built[(h, g)] = (built[(h, g)] ?? 0) + 1;
        }
      }
    }
    final pair = (index['ESP']!, index['PRT']!);
    expect(border[pair] ?? 0, greaterThan(10), reason: 'Spain and Portugal have a border');
    // (what stands there is a city ring or a farm of the countryside, never the line: nearly all of the border is open)
    expect((built[pair] ?? 0), lessThan((border[pair] ?? 0) * 0.5), reason: 'no wall along the border of the allies Spain and Portugal');
    expect((built[(index['PRT']!, index['ESP']!)] ?? 0), lessThan((border[(index['PRT']!, index['ESP']!)] ?? 0) * 0.5));
    final wall = (index['FRA']!, index['HRE']!);
    expect(allies.contains('HRE'), isFalse);
    expect((built[wall] ?? 0), greaterThan((border[wall] ?? 0) * 0.9), reason: 'a border of realms that are not allied is walled');
  });

  test('the outposts stand where the game lets them and where the cities do not hold the land (checked against the land before the fill)', () {
    GameRng.seed(5);
    final c0 = ProviderContainer();
    addTearDown(c0.dispose);
    final noLand = Scenario(
        id: 'europe_medieval_no_land', title: 'no land', start: europeMedieval.start,
        profile: StartProfile(era: 2, citiesByStrength: europeMedieval.profile.citiesByStrength),
        alliances: europeMedieval.alliances, wars: europeMedieval.wars, allianceLimit: europeMedieval.allianceLimit);
    expect(c0.read(gameStarterProvider).startNow(noLand, const GameSetup(levels: ['easy']), faction: 'FRA'), isA<GameStarted>());
    final s0 = c0.read(gameStateProvider);
    final owners = [for (final f in factions) idOf(s0, f.id)];
    final filled = LandFiller.fill(s0, FactionTerritory(layer, factions), owners, (_) => const LandPreset());
    final held = Territory.of(s0);
    var outposts = 0;
    for (final b in filled.buildings.sublist(s0.buildings.length)) {
      if (b.type == BuildingType.wall) continue;
      outposts++;
      expect(BuildRules.zoneError(s0, b.ownerID, b.type, b.position), isNull, reason: 'the ${b.type.name} at ${b.position.x},${b.position.y} may not stand there');
      var fresh = 0;
      for (var dy = -2; dy <= 2; dy++) {
        for (var dx = -(2 - dy.abs()); dx <= 2 - dy.abs(); dx++) {
          if (held.ownerIdAt(b.position.x + dx, b.position.y + dy) == null) fresh++;
        }
      }
      expect(fresh, greaterThanOrEqualTo(5), reason: 'the cities hold the land of the ${b.type.name} at ${b.position.x},${b.position.y} already');
    }
    expect(outposts, greaterThan(2000));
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
      print('Europe, Middle Ages: start $started ms, ten rounds ${watch.elapsedMilliseconds} ms');
      final s = c.read(gameStateProvider);
      expect(s.turn, 11);
      return jsonEncode(s.toJson(withMap: false));
    }

    expect(play(), play());
  });
}
