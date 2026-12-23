import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/hud/world_overview.dart';
import 'package:flutter_city_frontend/ui3d/widgets/mini_map_3d.dart';
import 'package:flutter_city_frontend/widgets/explored_area.dart' show ExploredArea;
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

/// Without fog of war the display shows the whole world (ExploredArea.showWorld), with fog of war
/// only what was explored. The display only: what counts as explored for the automatic orders of
/// the player is as it was.
void main() {
  Building city(int x, int y, String owner) => Building.create(BuildingType.cityCenter, Position(x: x, y: y), ownerID: owner);

  final mineA = city(10, 10, 'player');
  final mineB = city(10, 40, 'player');
  final rival = city(70, 10, 'ai_player');

  // One test map for all (it is built tile by tile, and a bigger one than 100 x 100 costs gigabytes).
  final map100 = testMap(size: 100);

  GameState game({bool fog = false}) => world(map100, const [], buildings: [mineA, mineB, rival]).copyWith(fogOfWar: fog);

  /// A player who has seen around the first city only.
  ExploredArea exploredAround(GameState s) => ExploredArea()..see(s.copyWith(buildings: [mineA]), 'player');

  test('AGI I shows remote terrain without changing the saved fog option', () {
    final s = game(fog: true).copyWith(researchVictory: false, research: {
      'player': const PlayerResearch(completed: {'agi_1'}),
    });
    final e = exploredAround(s)..showWorld(s);
    expect(e.showAll, isTrue);
    expect(e.shows(rival.position), isTrue);
    e.showWorld(s.copyWith(research: {}));
    expect(e.showAll, isFalse);
    expect(e.shows(rival.position), isFalse);
  });

  group('the explored area', () {
    test('with fog of war shows what was explored and nothing else', () {
      final s = game(fog: true);
      final e = exploredAround(s)..showWorld(s);
      expect(e.showAll, isFalse);
      expect(e.box, isNull);
      expect(e.shows(const Position(x: 12, y: 10)), isTrue);
      expect(e.shows(const Position(x: 70, y: 10)), isFalse);
      expect(e.frameMinX, e.minX);
      expect(e.frameMaxY, e.maxY);
    });

    test('without fog of war shows everything, in a box round all buildings', () {
      final s = game();
      final e = exploredAround(s)..showWorld(s);
      expect(e.showAll, isTrue);
      expect(e.shows(const Position(x: 70, y: 10)), isTrue);
      expect(e.shows(const Position(x: -500, y: 900)), isTrue);
      final b = e.box!;
      // The outermost buildings (10..70, 10..40) and the margin, on the grid of 8.
      expect(b.minX, lessThanOrEqualTo(10 - ExploredArea.boxMargin));
      expect(b.maxX, greaterThanOrEqualTo(70 + ExploredArea.boxMargin));
      expect(b.minY, lessThanOrEqualTo(10 - ExploredArea.boxMargin));
      expect(b.maxY, greaterThanOrEqualTo(40 + ExploredArea.boxMargin));
      for (final v in [b.minX, b.maxX, b.minY, b.maxY]) {
        expect(v % ExploredArea.boxGrid, 0, reason: 'on the grid');
      }
      expect(e.frameMinX, b.minX);
      expect(e.frameMaxY, b.maxY);
      expect(e.shownTiles.length, (b.maxX - b.minX + 1) * (b.maxY - b.minY + 1));
    });

    test('keeps what counts as explored for the automatic orders', () {
      final s = game();
      final e = exploredAround(s);
      final before = (e.count, e.minX, e.maxX, e.minY, e.maxY, e.contains(const Position(x: 70, y: 10)), e.toJson().length);
      e.showWorld(s);
      expect((e.count, e.minX, e.maxX, e.minY, e.maxY, e.contains(const Position(x: 70, y: 10)), e.toJson().length), before);
      expect(e.contains(const Position(x: 70, y: 10)), isFalse, reason: 'a far tile was not explored, though the display shows it');
    });

    test('the box hardly changes when a building comes up inside it', () {
      final s = game();
      final e = exploredAround(s)..showWorld(s);
      final first = e.box;
      e.showWorld(s.copyWith(buildings: [...s.buildings, city(30, 20, 'player')]));
      expect(e.box, first);
    });

    test('switches back when the game has fog of war', () {
      final e = exploredAround(game())..showWorld(game());
      expect(e.showAll, isTrue);
      e.showWorld(game(fog: true));
      expect(e.showAll, isFalse);
      expect(e.box, isNull);
    });

    test('in the scenario of Europe shows the whole map', () {
      final s = GameState.empty().copyWith(map: TileMap(seed: 1, scenario: TileMap.europeScenario), fogOfWar: false);
      final e = ExploredArea()..showWorld(s);
      final r = EuropeRaster.instance;
      expect(e.box, (minX: r.originX, minY: r.originY, maxX: r.originX + r.width - 1, maxY: r.originY + r.height - 1));
      expect(e.shows(Position(x: europeNations.first.capital.x, y: europeNations.first.capital.y)), isTrue);
      expect(e.shownTiles.length, r.width * r.height);
    });

    test('in the scenario of Europe with fog of war shows what was explored', () {
      final s = GameState.empty().copyWith(map: TileMap(seed: 1, scenario: TileMap.europeScenario), fogOfWar: true);
      final e = ExploredArea()..showWorld(s);
      expect(e.showAll, isFalse);
    });
  });

  group('the world overview', () {
    test('without fog of war shows every rival city and frames the whole world', () {
      final s = game();
      final e = exploredAround(s)..showWorld(s);
      final d = WorldOverviewData.of(s, s, e);
      expect(d.rivals.single.id, rival.id);
      expect(d.links, isNotEmpty);
      expect(d.bounds.contains(const Offset(70, 10)), isTrue);
      expect(d.bounds.contains(const Offset(10, 40)), isTrue);
    });

    test('with fog of war shows only the rival cities that were seen', () {
      final s = game(fog: true);
      final e = exploredAround(s)..showWorld(s);
      // With fog of war the game screen hands over the game as the player knows it.
      expect(WorldOverviewData.of(s, Perception.of(s, 'player'), e).rivals, isEmpty);
    });

    test('with very many rival cities only the nearest ones get lines and names', () {
      // A game without fog of war shows every rival city: 40 of them.
      // On a grid with 10 tiles between them.
      final rivals = [for (var i = 0; i < 40; i++) city(20 + (i % 7) * 10, 10 + (i ~/ 7) * 10, 'ai_player')];
      final s = world(map100, const [], buildings: [mineA, mineB, ...rivals]).copyWith(fogOfWar: false);
      final e = exploredAround(s)..showWorld(s);
      final d = WorldOverviewData.of(s, s, e);
      expect(d.rivals.length, 40);
      expect(d.isCrowded, isTrue);
      expect(d.drawnLinks.length, WorldOverviewData.crowded);
      expect(d.namedRivals.length, WorldOverviewData.crowded);
      // The nearest ones, whichever order they come in.
      final nearest = d.links.take(WorldOverviewData.crowded).map((l) => l.to.id).toSet();
      expect(d.namedRivals, nearest);
      // A few rival cities keep all their lines and names, as before.
      final few = WorldOverviewData.of(game(), game(), exploredAround(game())..showWorld(game()));
      expect(few.isCrowded, isFalse);
      expect(few.drawnLinks.length, few.links.length);
    });

    test('without the world shown (an area that was never asked) only the explored land counts, as before', () {
      final s = game();
      expect(WorldOverviewData.of(s, s, exploredAround(s)).rivals, isEmpty);
    });
  });

  group('the mini map', () {
    final map = TileMap(seed: 3);
    final key = GlobalKey();

    Widget host(ExploredArea explored, List<Building> theirs) => MaterialApp(
          home: Scaffold(
            body: Center(
              child: RepaintBoundary(
                key: key,
                child: MiniMap3D(
                  map: map,
                  explored: explored,
                  myBuildings: [mineA],
                  myUnits: const [],
                  enemyBuildings: theirs,
                  view: MiniMapView.iso(IsoCamera.atTile(10, 10, zoom: 1, viewport: const Size(400, 800))),
                  onJump: (_) {},
                ),
              ),
            ),
          ),
        );

    /// How many pixels look like the red dot of a rival building (0xE5574B).
    Future<int> redPixels(WidgetTester tester) async {
      final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final bytes = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        return data!.buffer.asUint8List();
      });
      var n = 0;
      for (var i = 0; i < bytes!.length; i += 4) {
        if (bytes[i] > 190 && bytes[i + 1] < 130 && bytes[i + 2] < 120 && bytes[i + 3] > 200) n++;
      }
      return n;
    }

    testWidgets('draws a rival building far from anything explored only without fog of war', (tester) async {
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.resetDevicePixelRatio);
      final far = [city(70, 10, 'ai_player')];

      await tester.pumpWidget(host(exploredAround(game()), far));
      expect(await redPixels(tester), 0, reason: 'unexplored: not drawn');

      final s = game();
      final shown = exploredAround(s)..showWorld(s);
      await tester.pumpWidget(host(shown, far));
      expect(await redPixels(tester), greaterThan(0), reason: 'the whole world is shown');

      final fogged = game(fog: true);
      final hidden = exploredAround(fogged)..showWorld(fogged);
      await tester.pumpWidget(host(hidden, far));
      expect(await redPixels(tester), 0, reason: 'fog of war: as before');
    });
  });
}
