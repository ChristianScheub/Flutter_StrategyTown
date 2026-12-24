import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/hud/faction_colors.dart';
import 'package:flutter_city_frontend/ui3d/hud/faction_view.dart';
import 'package:flutter_city_frontend/ui3d/theme/ui3d_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/world_overview.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart' show OwnerColors;
import 'package:flutter_city_frontend/ui3d/render/territory_view.dart';
import 'package:flutter_city_frontend/ui3d/render/world_picture.dart' show WorldLand;
import 'package:flutter_city_frontend/ui3d/widgets/mini_map_3d.dart';
import 'package:flutter_city_frontend/widgets/explored_area.dart' show ExploredArea;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

/// The factions of a scenario (the countries of Europe 2020) on the maps: colours, borders, names with the number of their
/// cities, the player's own faction in gold, and nothing of it in any other game.
void main() {
  /// A started Europe scenario (the human plays Germany).
  GameState europe({bool fog = false, String nation = 'DEU'}) {
    GameRng.seed(5);
    final c = ProviderContainer();
    c.read(gameStarterProvider).startNow(europe2020, GameSetup(levels: const ['easy'], fogOfWar: fog), faction: nation);
    final state = c.read(gameStateProvider);
    c.dispose();
    return state;
  }

  final started = europe();
  final tables = FactionTables.of(europe2020, started.regionLayer!);
  final nations = tables.factions;
  int index(String id) => tables.indexOf(id);
  FactionView? viewOf(GameState s) => FactionView.of(s, tables);

  group('the countries', () {
    test('are nothing in a game without a scenario', () {
      expect(FactionView.of(GameState.empty(), tables), isNull);
      expect(FactionView.of(GameState.empty().copyWith(map: TileMap(seed: 3)), tables), isNull);
    });

    test('know their players, the player\'s own country and how many cities each holds', () {
      final v = viewOf(started)!;
      expect(v.own, index('DEU'));
      expect(v.players.every((p) => p != null), isTrue);
      expect(v.players[index('DEU')], ScenarioStart.humanId);
      for (var i = 0; i < nations.length; i++) {
        final held = started.buildings.where((b) => b.ownerID == v.players[i] && b.type == BuildingType.cityCenter).length;
        expect(v.cities[i], held, reason: nations[i].name);
        expect(v.cities[i], greaterThanOrEqualTo(6));
        expect(v.out[i], isFalse);
      }
    });

    test('say their name and, without fog of war, how many cities they hold', () {
      final v = viewOf(started)!;
      final n = v.cities[index('FRA')];
      expect(v.labelFor(index('FRA')), 'France\n$n cities');
      expect(v.labelFor(index('DEU')), startsWith('Germany\n'));
    });

    test('with fog of war say the number only for the player\'s own country', () {
      final v = viewOf(europe(fog: true))!;
      expect(v.labelFor(index('FRA')), 'France');
      expect(v.labelFor(index('DEU')), startsWith('Germany\n'));
    });

    test('follow the player: the own country is the one the player plays', () {
      expect(viewOf(europe(nation: 'FRA'))!.own, index('FRA'));
      expect(viewOf(europe(nation: 'ISL'))!.own, index('ISL'));
    });

    test('say when a country is out', () {
      final out = started.copyWith(buildings: started.buildings.where((b) => b.ownerID != 'ai_player_1').toList(), units: started.units.where((u) => u.ownerID != 'ai_player_1').toList(), turn: 5);
      final v = viewOf(out)!;
      final i = v.players.indexOf('ai_player_1');
      expect(v.out[i], isTrue);
      expect(v.labelFor(i), endsWith('out'));
    });
  });

  group('the colours', () {
    test('differ from country to country, and none is blue like the sea', () {
      final colours = {for (var i = 0; i < nations.length; i++) tables.colorOf(i).toARGB32()};
      expect(colours.length, nations.length);
      for (var i = 0; i < nations.length; i++) {
        final hue = HSLColor.fromColor(tables.colorOf(i)).hue;
        expect(hue < 180 || hue > 255, isTrue, reason: '${nations[i].name}: hue $hue');
      }
    });

    test('tell neighbours apart, in every scenario', () {
      for (final scenario in [europe2020, europeMedieval]) {
        final made = FactionTables.of(scenario, Maps.layerOf((scenario.start as SiteStart).regions));
        final layer = made.layer;
        final f = layer.frame;
        var closest = 9.0;
        var pair = '';
        for (var y = f.minY; y <= f.maxY; y++) {
          for (var x = f.minX; x < f.maxX; x++) {
            final i = made.indexAt(x, y);
            // (beside each other across a border to the east or to the south)
            for (final j in [made.indexAt(x + 1, y), made.indexAt(x, y + 1)]) {
              if (i < 0 || j < 0 || i == j) continue;
              final d = FactionColors.distance(made.colorOf(i), made.colorOf(j));
              if (d < closest) {
                closest = d;
                pair = '${made.factions[i].name} / ${made.factions[j].name}';
              }
            }
          }
        }
        // ignore: avoid_print
        print('${scenario.id}: the most alike neighbours $pair ${closest.toStringAsFixed(2)}');
        expect(closest, greaterThan(0.18), reason: '${scenario.id}: $pair');
        expect({for (var i = 0; i < made.factions.length; i++) made.colorOf(i)}, hasLength(made.factions.length), reason: 'no colour twice');
      }
    });

    test('the players of the countries get them, the own one stays blue', () {
      final view = viewOf(europe(nation: 'FRA'))!;
      final germany = view.players[index('DEU')]!;
      final colours = view.playerColours;
      expect(colours[germany], tables.colorOf(index('DEU')));
      OwnerColors.assigned = colours;
      addTearDown(() => OwnerColors.assigned = const {});
      final owners = OwnerColors.of(colours.keys);
      expect(owners.of(germany, own: false), tables.colorOf(index('DEU')));
      expect(owners.of(germany, own: true), Ui3dTheme.ownColor);
    });

    test('lay a country over the terrain, gold for the own country, darker on a border', () {
      const grass = Color(0xFF3E6B3F);
      final plain = FactionView.tint(grass, tables.colorOf(3));
      expect(plain, isNot(grass));
      expect(plain, isNot(FactionView.tint(grass, tables.colorOf(4))));
      final own = FactionView.tint(grass, tables.colorOf(3), own: true);
      expect(own.r, greaterThan(own.b), reason: 'gold: more red than blue');
      expect(own, isNot(plain));
      expect(FactionView.border(plain).computeLuminance(), lessThan(plain.computeLuminance()));
      expect(FactionView.border(own, own: true), FactionView.ownBorder);
    });

    test('have a place for the name inside the country', () {
      for (var i = 0; i < nations.length; i++) {
        final p = tables.centers[i];
        expect(tables.indexAt(p.x, p.y), i, reason: nations[i].name);
      }
    });
  });

  group('the world overview', () {
    Future<void> open(WidgetTester tester, GameState s, {required bool fog}) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final explored = ExploredArea()
        ..see(s, s.currentPlayerId)
        ..showWorld(s);
      final data = WorldOverviewData.of(s, fog ? Perception.of(s, s.currentPlayerId) : s, explored, factions: viewOf(s));
      await tester.pumpWidget(MaterialApp(home: WorldOverview(data: data)));
      await tester.pump(const Duration(milliseconds: 400));
    }

    test('lays the land of the game over its picture: all of it without fog of war, what has been explored with it', () {
      final s = europe(fog: true);
      final me = s.currentPlayerId;
      final turkey = s.scenario!.factionOf.entries.firstWhere((e) => e.value == 'TUR').key;
      final far = s.buildings.firstWhere((b) => b.ownerID == turkey && b.type == BuildingType.cityCenter).position;
      final own = s.buildings.firstWhere((b) => b.ownerID == me && b.type == BuildingType.cityCenter).position;

      final seen = ExploredArea()..see(s, me);
      // (the game itself as the known one: only the mask of what has been explored keeps the land of the others off the picture)
      final fogged = WorldOverviewData.of(s, s, seen, factions: viewOf(s));
      expect(fogged.land, isNotNull);
      expect(fogged.land!.view.ownerAt(own.x, own.y), me, reason: 'the own land is known');
      expect(fogged.land!.view.ownerAt(far.x, far.y), isNull, reason: 'the land of a country the player has not seen is not on the picture');

      // Without fog of war the whole world is shown.
      final open = europe();
      final all = ExploredArea()
        ..see(open, me)
        ..showWorld(open);
      final shown = WorldOverviewData.of(open, open, all, factions: viewOf(open));
      final turkeyOpen = open.scenario!.factionOf.entries.firstWhere((e) => e.value == 'TUR').key;
      final farOpen = open.buildings.firstWhere((b) => b.ownerID == turkeyOpen && b.type == BuildingType.cityCenter).position;
      expect(shown.land!.view.ownerAt(farOpen.x, farOpen.y), turkeyOpen, reason: 'the whole world is shown');
    });

    int named() => find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('world-faction-')).evaluate().length;

    Future<void> zoomTo(WidgetTester tester, double scale) async {
      final viewer = tester.widget<InteractiveViewer>(find.byKey(const ValueKey('world-viewer')));
      // Zoomed in on the middle of the screen.
      final size = tester.view.physicalSize / tester.view.devicePixelRatio;
      viewer.transformationController!.value = Matrix4.identity()
        ..translateByDouble(size.width / 2 * (1 - scale), size.height / 2 * (1 - scale), 0, 1)
        ..scaleByDouble(scale, scale, 1, 1);
      await tester.pump();
    }

    testWidgets('names the countries, the own one first in gold, the more the more is zoomed in', (tester) async {
      await open(tester, started, fog: false);
      // The own country and the large ones are named; where two names would meet, the smaller goes.
      final own = tester.widget<Text>(find.byKey(const ValueKey('world-faction-DEU')));
      expect(own.data, startsWith('Germany'));
      expect(own.data, contains('cities'), reason: 'the own country always says how many');
      expect(own.style!.color, FactionView.ownBorder);
      for (final id in ['FRA', 'ESP', 'TUR', 'SWE']) {
        expect(find.byKey(ValueKey('world-faction-$id')), findsOneWidget, reason: id);
      }
      final far = named();
      expect(far, lessThan(nations.length), reason: 'not every name fits at this zoom');
      // Names of the others are a line, without the number of their cities, until zoomed in.
      expect(tester.widget<Text>(find.byKey(const ValueKey('world-faction-TUR'))).data, 'Turkey');

      await zoomTo(tester, 3);
      expect(named(), greaterThan(far), reason: 'zoomed in there is room for more names');
      expect(tester.widget<Text>(find.byKey(const ValueKey('world-faction-TUR'))).data, contains('cities'));
    });

    testWidgets('with fog of war names only the countries whose land was explored', (tester) async {
      await open(tester, europe(fog: true), fog: true);
      expect(find.byKey(const ValueKey('world-faction-DEU')), findsOneWidget);
      expect(find.byKey(const ValueKey('world-faction-TUR')), findsNothing, reason: 'far away, never seen');
      expect(find.byKey(const ValueKey('world-faction-PRT')), findsNothing);
    });

    testWidgets('is as before in a game without a scenario: no names of countries', (tester) async {
      GameRng.seed(5);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: const GameSetup(levels: ['easy']));
      await open(tester, c.read(gameStateProvider), fog: false);
      expect(find.byKey(const ValueKey('world-faction-DEU')), findsNothing);
    });
  });

  group('the mini map', () {
    final key = GlobalKey();

    Widget host(TileMap map, ExploredArea explored, {WorldLand? land}) => MaterialApp(
          home: Scaffold(
            body: Center(
              child: RepaintBoundary(
                key: key,
                child: MiniMap3D(
                  map: map,
                  explored: explored,
                  myBuildings: const [],
                  myUnits: const [],
                  enemyBuildings: const [],
                  view: MiniMapView.iso(IsoCamera.atTile(0, 0, zoom: 1, viewport: const Size(400, 800))),
                  size: const Size(368, 224),
                  onJump: (_) {},
                  land: land,
                ),
              ),
            ),
          ),
        );

    /// How many different colours (coarsely, 5 bits a channel) the picture has.
    Future<int> colours(WidgetTester tester) async {
      final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final bytes = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        return data!.buffer.asUint8List();
      });
      final seen = <int>{};
      for (var i = 0; i < bytes!.length; i += 4) {
        seen.add(((bytes[i] >> 3) << 10) | ((bytes[i + 1] >> 3) << 5) | (bytes[i + 2] >> 3));
      }
      return seen.length;
    }

    testWidgets('tints the land with the factions: more colours than the same box without them', (tester) async {
      final s = europe();
      final explored = ExploredArea()
        ..see(s, s.currentPlayerId)
        ..showWorld(s);
      final land = WorldLand.of(TerritoryView.of(s, s.currentPlayerId)!, factions: viewOf(s), colors: OwnerColors.of(const []));
      await tester.pumpWidget(host(s.map, explored, land: land));
      // A picture of this size is made in the background: its slices, then the image from its pixels.
      dynamic painter() => tester
          .widgetList<CustomPaint>(find.descendant(of: find.byType(MiniMap3D), matching: find.byType(CustomPaint)))
          .map((c) => c.painter)
          .nonNulls
          .single;
      for (var i = 0; i < 600 && painter().image == null; i++) {
        await tester.pump(const Duration(milliseconds: 10));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1)));
      }
      final tinted = await colours(tester);

      // The same box over a map that has no countries.
      await tester.pumpWidget(host(TileMap(seed: 5), explored));
      // (the next picture is made in the background: the land changes with the game; the old one shows until it is there)
      var plain = await colours(tester);
      for (var i = 0; i < 600 && plain >= tinted; i++) {
        await tester.pump(const Duration(milliseconds: 10)); // (the timers of the slices run in the zone of the test)
        if (i % 10 == 9) plain = await colours(tester);
      }
      expect(tinted, greaterThan(plain + 10), reason: '$tinted colours against $plain');
    });
  });
}
