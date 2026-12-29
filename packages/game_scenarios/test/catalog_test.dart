// The catalog smoke test (concept 17): one parametrised test over every scenario of the catalog - the map and the region layer
// it names are there, its factions and default faction exist, it starts, and the computer players play it without errors.
// A new scenario needs no test of its own: it is one more entry of the catalog.
import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:game_world/io.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';
import 'package:game_ai/internals.dart';

void main() {
  CentralAi.install();
  test('has scenarios with unique ids, and the free game is not among them', () {
    final ids = [for (final s in ScenarioCatalog.all) s.id];
    expect(ids, isNotEmpty);
    expect(ids.toSet().length, ids.length);
    expect(ids, isNot(contains('free')));
  });

  test('every map and layer a scenario names is a file of the app that decodes, bound to its terrain (or still built in)', () async {
    final files = await FileMapLoader.inRepository();
    for (final scenario in ScenarioCatalog.all) {
      final start = scenario.start;
      if (start is! SiteStart) continue;
      WorldCatalog.reset();
      final hasFiles = File('${files.folder}/${MapAssets.terrainKey(start.mapId)}').existsSync();
      expect(hasFiles || Maps.isBuiltIn(start.mapId), isTrue, reason: '${scenario.id}: the map ${start.mapId} is neither a file nor built in');
      if (!hasFiles) continue;
      await WorldCatalog.ensureLoaded(start.mapId, layerId: start.regions, loader: files.call);
      final terrain = WorldCatalog.terrain(start.mapId)!, layer = WorldCatalog.layer(start.regions)!;
      expect(layer.terrainId, start.mapId, reason: scenario.id);
      expect(layer.terrainHash, terrain.contentHash, reason: '${scenario.id}: the layer is made for this version of the map');
      expect(layer.frame, terrain.frame, reason: scenario.id);
      // The frame is inside what the engine can hold (+-16,383 per axis).
      for (final v in [terrain.frame.minX, terrain.frame.minY, terrain.frame.maxX, terrain.frame.maxY]) {
        expect(v.abs(), lessThanOrEqualTo(16383), reason: scenario.id);
      }
    }
    WorldCatalog.reset();
  });

  test('every file of the folder is a map file that decodes (the header hash verifies)', () async {
    final files = await FileMapLoader.inRepository();
    final names = Directory(files.folder).listSync().whereType<File>().map((f) => f.uri.pathSegments.last).where((n) => n.endsWith('.bin')).toList();
    expect(names, isNotEmpty);
    for (final n in names) {
      final header = MapCodec.readHeader(await files.call(n));
      expect(header.id, isNotEmpty, reason: n);
    }
  });

  test('finds a scenario by id', () {
    for (final s in ScenarioCatalog.all) {
      expect(ScenarioCatalog.byId(s.id), same(s));
    }
    expect(ScenarioCatalog.byId('nowhere'), isNull);
  });

  for (final scenario in ScenarioCatalog.all) {
    group('scenario ${scenario.id}', () {
      final start = scenario.start as SiteStart;

      test('names a map and a region layer that are there, bound to each other', () {
        expect(Maps.has(start.mapId), isTrue, reason: 'the map ${start.mapId}');
        final layer = Maps.layerOf(start.regions);
        expect(layer.terrainId, start.mapId);
        expect(layer.frame, Maps.worldOf(start.mapId).frame ?? layer.frame);
      });

      test('has factions on land of the layer and a default faction among them', () {
        final layer = Maps.layerOf(start.regions);
        final factions = start.factions ?? Factions.perRegion(layer);
        expect(factions.map((f) => f.id), contains(start.defaultFaction));
        expect(factions.map((f) => f.id).toSet().length, factions.length, reason: 'unique faction ids');
        for (final f in factions) {
          for (final r in f.regions) {
            expect(layer.indexOf(r), greaterThanOrEqualTo(0), reason: '${f.id} names the region $r');
          }
        }
      });

      test('starts for every faction, and the computer players play the first rounds', () {
        final layer = Maps.layerOf(start.regions);
        final factions = start.factions ?? Factions.perRegion(layer);
        CentralPlayers.verbose = false;
        // Every faction is started once (the human plays it); only the default one is played on.
        for (final f in factions) {
          GameRng.seed(5);
          final c = ProviderContainer();
          addTearDown(c.dispose);
          final outcome = c.read(gameStarterProvider).startNow(scenario, const GameSetup(levels: ['easy']), faction: f.id);
          expect(outcome, isA<GameStarted>(), reason: '${f.id}: ${outcome is StartFailed ? outcome.error : ''}');
          final s = c.read(gameStateProvider);
          expect(s.playerManager.humanPlayers.single.name, f.name);
          expect(s.scenario?.id, scenario.id);
          if (f.id == start.defaultFaction) {
            for (var i = 0; i < 3; i++) {
              c.read(gameControllerProvider).endTurn();
            }
            expect(c.read(gameStateProvider).turn, greaterThan(1));
          }
        }
      });
    });
  }
}
