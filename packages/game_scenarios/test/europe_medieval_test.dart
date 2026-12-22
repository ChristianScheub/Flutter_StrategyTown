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

  test('is built up as it was: no walls and no harbours (the build-up of Europe 2020 with them is that scenario\'s own table)', () {
    final s = startOf('FRA');
    expect(s.buildings.where((b) => b.type == BuildingType.wall || b.type == BuildingType.harbour), isEmpty);
    expect(europeMedieval.profile.citiesByStrength, isNull);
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
