import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/hud/nation_view.dart';
import 'package:flutter_city_frontend/ui3d/hud/world_overview.dart';
import 'package:flutter_city_frontend/ui3d/widgets/mini_map_3d.dart';
import 'package:flutter_city_frontend/widgets/mini_map.dart' show ExploredArea;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

/// The countries of the Europe scenario on the maps: colours, borders, names with the number of their
/// cities, the player's own country in gold, and nothing of it in any other game.
void main() {
  /// A started Europe scenario (the human plays Germany).
  GameState europe({bool fog = false, String nation = 'DEU'}) {
    GameRng.seed(5);
    final c = ProviderContainer();
    c.read(gameStarterProvider).startNow(europe2020, GameSetup(scenario: 'europe', nation: nation, levels: const ['easy'], fogOfWar: fog));
    final state = c.read(gameStateProvider);
    c.dispose();
    return state;
  }

  final started = europe();
  int index(String id) => europeNations.indexWhere((n) => n.id == id);

  group('the countries', () {
    test('are nothing in a game that is not the Europe scenario', () {
      expect(NationView.of(GameState.empty()), isNull);
      expect(NationView.of(GameState.empty().copyWith(map: TileMap(seed: 3, style: WorldStyle.classic))), isNull);
    });

    test('know their players, the player\'s own country and how many cities each holds', () {
      final v = NationView.of(started)!;
      expect(v.own, index('DEU'));
      expect(v.players.every((p) => p != null), isTrue);
      expect(v.players[index('DEU')], ScenarioStart.humanId);
      for (var i = 0; i < europeNations.length; i++) {
        final held = started.buildings.where((b) => b.ownerID == v.players[i] && b.type == BuildingType.cityCenter).length;
        expect(v.cities[i], held, reason: europeNations[i].name);
        expect(v.cities[i], greaterThanOrEqualTo(6));
        expect(v.out[i], isFalse);
      }
    });

    test('say their name and, without fog of war, how many cities they hold', () {
      final v = NationView.of(started)!;
      final n = v.cities[index('FRA')];
      expect(v.labelFor(index('FRA')), 'France\n$n cities');
      expect(v.labelFor(index('DEU')), startsWith('Germany\n'));
    });

    test('with fog of war say the number only for the player\'s own country', () {
      final v = NationView.of(europe(fog: true))!;
      expect(v.labelFor(index('FRA')), 'France');
      expect(v.labelFor(index('DEU')), startsWith('Germany\n'));
    });

    test('follow the player: the own country is the one the player plays', () {
      expect(NationView.of(europe(nation: 'FRA'))!.own, index('FRA'));
      expect(NationView.of(europe(nation: 'ISL'))!.own, index('ISL'));
    });

    test('say when a country is out', () {
      final out = started.copyWith(buildings: started.buildings.where((b) => b.ownerID != 'ai_player_1').toList(), units: started.units.where((u) => u.ownerID != 'ai_player_1').toList(), turn: 5);
      final v = NationView.of(out)!;
      final i = v.players.indexOf('ai_player_1');
      expect(v.out[i], isTrue);
      expect(v.labelFor(i), endsWith('out'));
    });
  });

  group('the colours', () {
    test('differ from country to country, and none is blue like the sea', () {
      final colours = {for (var i = 0; i < europeNations.length; i++) NationView.colorOf(i).toARGB32()};
      expect(colours.length, europeNations.length);
      for (var i = 0; i < europeNations.length; i++) {
        final hue = HSLColor.fromColor(NationView.colorOf(i)).hue;
        expect(hue < 180 || hue > 255, isTrue, reason: '${europeNations[i].name}: hue $hue');
      }
    });

    test('lay a country over the terrain, gold for the own country, darker on a border', () {
      const grass = Color(0xFF3E6B3F);
      final plain = NationView.tint(grass, 3);
      expect(plain, isNot(grass));
      expect(plain, isNot(NationView.tint(grass, 4)));
      final own = NationView.tint(grass, 3, own: true);
      expect(own.r, greaterThan(own.b), reason: 'gold: more red than blue');
      expect(own, isNot(plain));
      expect(NationView.border(plain).computeLuminance(), lessThan(plain.computeLuminance()));
      expect(NationView.border(own, own: true), NationView.ownBorder);
    });

    test('have a place for the name inside the country', () {
      for (var i = 0; i < europeNations.length; i++) {
        final p = NationView.centerOf(i);
        expect(EuropeRaster.instance.nationIndexAt(p.x, p.y), i, reason: europeNations[i].name);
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
      final data = WorldOverviewData.of(s, fog ? Perception.of(s, s.currentPlayerId) : s, explored);
      await tester.pumpWidget(MaterialApp(home: WorldOverview(data: data)));
      await tester.pump(const Duration(milliseconds: 400));
    }

    int named() => find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('world-nation-')).evaluate().length;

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
      final own = tester.widget<Text>(find.byKey(const ValueKey('world-nation-DEU')));
      expect(own.data, startsWith('Germany'));
      expect(own.data, contains('cities'), reason: 'the own country always says how many');
      expect(own.style!.color, NationView.ownBorder);
      for (final id in ['FRA', 'ESP', 'TUR', 'SWE']) {
        expect(find.byKey(ValueKey('world-nation-$id')), findsOneWidget, reason: id);
      }
      final far = named();
      expect(far, lessThan(europeNations.length), reason: 'not every name fits at this zoom');
      // Names of the others are a line, without the number of their cities, until zoomed in.
      expect(tester.widget<Text>(find.byKey(const ValueKey('world-nation-TUR'))).data, 'Turkey');

      await zoomTo(tester, 3);
      expect(named(), greaterThan(far), reason: 'zoomed in there is room for more names');
      expect(tester.widget<Text>(find.byKey(const ValueKey('world-nation-TUR'))).data, contains('cities'));
    });

    testWidgets('with fog of war names only the countries whose land was explored', (tester) async {
      await open(tester, europe(fog: true), fog: true);
      expect(find.byKey(const ValueKey('world-nation-DEU')), findsOneWidget);
      expect(find.byKey(const ValueKey('world-nation-TUR')), findsNothing, reason: 'far away, never seen');
      expect(find.byKey(const ValueKey('world-nation-PRT')), findsNothing);
    });

    testWidgets('is as before in a game that is not the Europe scenario: no names of countries', (tester) async {
      GameRng.seed(5);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: const GameSetup(levels: ['easy']));
      await open(tester, c.read(gameStateProvider), fog: false);
      expect(find.byKey(const ValueKey('world-nation-DEU')), findsNothing);
    });
  });

  group('the mini map', () {
    final key = GlobalKey();

    Widget host(TileMap map, ExploredArea explored) => MaterialApp(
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
                  camera: IsoCamera.atTile(0, 0, zoom: 1, viewport: const Size(400, 800)),
                  size: const Size(368, 224),
                  onJump: (_) {},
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

    testWidgets('draws the countries of the Europe scenario in their colours', (tester) async {
      final s = europe();
      final explored = ExploredArea()
        ..see(s, s.currentPlayerId)
        ..showWorld(s);
      await tester.pumpWidget(host(s.map, explored));
      final tinted = await colours(tester);

      // The same box over a map that has no countries.
      await tester.pumpWidget(host(TileMap(seed: 5), explored));
      final plain = await colours(tester);
      expect(tinted, greaterThan(plain + 10), reason: '$tinted colours against $plain');
    });
  });
}
